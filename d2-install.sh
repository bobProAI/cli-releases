#!/bin/sh
# Installs d2 on a Mac with Apple silicon or on Linux x64. Paste this into a
# terminal:
#
#   curl -fsSL https://raw.githubusercontent.com/bobProAI/cli-releases/main/d2-install.sh | sh
#
# It reads the newest version from d2-latest.txt, downloads that release of d2
# for this machine from bobProAI/cli-releases, checks its sha256, and installs
# it as $HOME/.local/bin/d2. Then it signs in with d2 login when a person sits
# at a terminal. Optional variables:
#
#   D2_VERSION       installs this version, such as 0.1.0, instead of the newest
#   D2_RAW_BASE      replaces https://raw.githubusercontent.com/bobProAI/cli-releases/main
#   D2_RELEASE_BASE  replaces https://github.com/bobProAI/cli-releases/releases/download
#   D2_NO_LOGIN      skips the sign-in when it holds any value
#   D2_TTY           replaces /dev/tty, the terminal of the sign-in
#
# The two base variables and D2_TTY let a test point the script at a local
# server and at a file in place of the terminal. All work sits in functions,
# and the last line calls main. So a download of this script that stops early
# runs nothing.
set -eu

say() {
  printf 'd2 install: %s\n' "$1"
}

fail() {
  printf 'd2 install: %s\n' "$1" >&2
  exit 1
}

# Removes a partial download when the script stops early.
cleanup() {
  if [ -n "${download:-}" ]; then
    rm -f "$download"
  fi
}

# Sets asset to the release binary for this machine. Two platforms have one.
# Every other machine stops here, before any download.
check_platform() {
  os=$(uname -s)
  arch=$(uname -m)
  if [ "$os" = Darwin ] && [ "$arch" = arm64 ]; then
    asset=d2-darwin-arm64
    return
  fi
  if [ "$os" = Linux ] && [ "$arch" = x86_64 ]; then
    asset=d2-linux-x64
    return
  fi
  supported="d2 runs on macOS on Apple silicon (Darwin arm64) and on Linux x64 (Linux x86_64)"
  if [ "$os" = Darwin ] && [ "$arch" = x86_64 ]; then
    fail "$supported, and this terminal reports an Intel Mac (Darwin x86_64). If this Mac has Apple silicon, the terminal runs under Rosetta. Open a terminal without Rosetta and run the install command again."
  fi
  fail "$supported, and this machine reports $os $arch. Run the install command on one of those two platforms."
}

# Sets sha256_tool to the tool that checks the download. macOS ships shasum.
# Linux has sha256sum from coreutils, and some images have only shasum.
check_sha256_tool() {
  if [ "$os" = Linux ] && command -v sha256sum >/dev/null 2>&1; then
    sha256_tool=sha256sum
  elif command -v shasum >/dev/null 2>&1; then
    sha256_tool=shasum
  elif [ "$os" = Linux ]; then
    fail "found neither sha256sum nor shasum, so the download cannot be checked. Install coreutils, which holds sha256sum, and run the install command again."
  else
    fail "found no shasum, so the download cannot be checked. macOS ships it in /usr/bin. Put /usr/bin on the PATH and run the install command again."
  fi
}

read_version() {
  if [ -n "${D2_VERSION:-}" ]; then
    version=$D2_VERSION
    bad_version="D2_VERSION is \"$version\", which is not a version such as 0.1.0. Set D2_VERSION to a version such as 0.1.0, or unset it to install the newest version."
  else
    latest_url="$raw_base/d2-latest.txt"
    version=$(curl -fsSL --connect-timeout 15 --max-time 60 "$latest_url") ||
      fail "could not read the newest version from $latest_url. Check the internet connection and run the install command again."
    bad_version="$latest_url gave \"$version\", which is not a version such as 0.1.0. Check the internet connection and run the install command again."
  fi
  if ! D2_CHECK=$version awk 'BEGIN {
    v = ENVIRON["D2_CHECK"]
    exit !(length(v) <= 64 && v ~ /^(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)(-(0|[1-9][0-9]*|[0-9]*[A-Za-z][0-9A-Za-z]*)(\.(0|[1-9][0-9]*|[0-9]*[A-Za-z][0-9A-Za-z]*))*)?$/)
  }'; then
    fail "$bad_version"
  fi
}

install_binary() {
  bin_dir="$HOME/.local/bin"
  target="$bin_dir/d2"
  release_url="$release_base/d2-v$version"
  mkdir -p "$bin_dir" ||
    fail "could not create $bin_dir. Check that you own $HOME/.local, then run the install command again."
  if [ ! -w "$bin_dir" ]; then
    fail "cannot write to $bin_dir. Check that you own it, then run the install command again."
  fi

  # The download sits next to the target, so the mv below is a rename. A run
  # that stops before it leaves any earlier d2 in place and working.
  download="$bin_dir/.d2-download-$$"
  say "downloading d2 $version ($asset) from $release_url"
  # A person at a terminal sees the progress bar of curl on stderr. Elsewhere,
  # such as in CI, curl -s shows no meter, which would only fill a log.
  if [ -t 2 ]; then
    curl -fSL --progress-bar --connect-timeout 15 --speed-limit 1024 --speed-time 30 --max-time 3600 -o "$download" "$release_url/$asset"
  else
    curl -fsSL --connect-timeout 15 --speed-limit 1024 --speed-time 30 --max-time 3600 -o "$download" "$release_url/$asset"
  fi ||
    fail "could not download $release_url/$asset. Check the internet connection and that the release d2-v$version at https://github.com/bobProAI/cli-releases/releases has the file $asset, then run the install command again."
  sums=$(curl -fsSL --connect-timeout 15 --max-time 60 "$release_url/SHA256SUMS") ||
    fail "could not download $release_url/SHA256SUMS. Check the internet connection and run the install command again."
  expected=$(printf '%s\n' "$sums" | awk -v name="$asset" '$2 == name { print $1; exit }')
  if [ -z "$expected" ]; then
    fail "SHA256SUMS of d2 $version has no line for $asset, so nothing was installed. Tell the d2 maintainers."
  fi
  if [ "$sha256_tool" = sha256sum ]; then
    actual=$(sha256sum "$download" | awk '{ print $1 }')
  else
    actual=$(shasum -a 256 "$download" | awk '{ print $1 }')
  fi
  if [ "$actual" != "$expected" ]; then
    fail "checksum mismatch: the downloaded $asset does not match its sha256 in SHA256SUMS, so nothing was installed. Any earlier d2 still works. Run the install command again. If it fails again, tell the d2 maintainers."
  fi
  chmod 755 "$download"
  mv -f "$download" "$target"
  download=""
}

update_path() {
  case ":${PATH:-}:" in
    *":$bin_dir:"*) return ;;
  esac
  # $HOME and $PATH stay as text here. The shell expands them when it reads
  # the line.
  line='export PATH="$HOME/.local/bin:$PATH"'
  # Linux has no one startup file that every shell reads, and a CI job reads
  # none. So on Linux the script changes no file and says what to add.
  if [ "$os" = Linux ]; then
    say "$bin_dir is not on the PATH. Run d2 as $target, or add this line to the startup file of your shell, such as $HOME/.bashrc, and open a new terminal: $line"
    return
  fi
  profile="$HOME/.zprofile"
  if [ -f "$profile" ] && grep -qxF "$line" "$profile"; then
    say "$profile already puts $bin_dir on the PATH. Open a new terminal to use d2."
    return
  fi
  # A profile whose last line has no newline gets one first.
  newline=""
  if [ -s "$profile" ] && [ -n "$(tail -c 1 "$profile")" ]; then
    newline="
"
  fi
  printf '%s%s\n' "$newline" "$line" >>"$profile" ||
    fail "could not write $profile. Add this line to it, then open a new terminal: $line"
  say "added $bin_dir to the PATH in $profile. Open a new terminal to use d2."
}

print_version() {
  if ! installed=$("$target" --version); then
    if [ "$os" = Linux ]; then
      fail "$target is in place but did not run. d2 for Linux needs glibc, so it does not run on Alpine or another system with musl. On any other system, send the output above to the d2 maintainers."
    fi
    fail "$target is in place but did not run. Send the output above to the d2 maintainers."
  fi
  if [ "$installed" != "d2 $version" ]; then
    fail "$target --version printed \"$installed\", expected \"d2 $version\"."
  fi
  say "installed $installed at $target"
}

# Signs in with d2 login when a person sits at a terminal. A sign-in that fails
# or that the person skips never fails the install, and the script then says
# how to sign in later.
sign_in() {
  # The last lines name d2, and the shell of the person can start before
  # $bin_dir is on its PATH, such as on macOS before a new terminal.
  hint=""
  case ":${PATH:-}:" in
    *":$bin_dir:"*) ;;
    *) hint=" Until your shell finds d2, run it as $target." ;;
  esac
  later="To sign in later, run d2 login in a terminal.$hint"
  if [ -n "${D2_NO_LOGIN:-}" ]; then
    say "D2_NO_LOGIN is set, so the script did not sign in. $later"
    return
  fi
  # When sh reads this script from a pipe, standard input is the pipe. So the
  # script opens the terminal of its session, which a CI job and every other
  # run without a terminal lack.
  tty=${D2_TTY:-/dev/tty}
  if ! ( : <"$tty" >>"$tty" ) 2>/dev/null; then
    say "found no terminal, so the script did not sign in. $later"
    return
  fi
  say "signing in. Approve the sign-in on GitHub, or press Ctrl-C to skip it.$hint"
  # A shell resets a trapped signal to its default action in each program that
  # it starts. So Ctrl-C ends d2 login, and the script goes on.
  trap : INT
  login_status=0
  "$target" login <"$tty" 2>>"$tty" || login_status=$?
  trap 'exit 1' INT
  if [ "$login_status" -eq 0 ]; then
    return
  fi
  if [ "$login_status" -eq 2 ]; then
    say "d2 login stopped at the usage error above. Fix it, or run the install command again without D2_VERSION to install the newest d2. Then run d2 login in a terminal.$hint"
    return
  fi
  say "the sign-in did not finish. $later"
}

main() {
  check_platform
  check_sha256_tool
  if [ -z "${HOME:-}" ]; then
    fail "HOME is not set. Open a new terminal and run the install command again."
  fi
  raw_base=${D2_RAW_BASE:-https://raw.githubusercontent.com/bobProAI/cli-releases/main}
  release_base=${D2_RELEASE_BASE:-https://github.com/bobProAI/cli-releases/releases/download}
  raw_base=${raw_base%/}
  release_base=${release_base%/}
  download=""
  trap cleanup EXIT
  trap 'exit 1' HUP INT TERM
  read_version
  install_binary
  update_path
  print_version
  sign_in
}

main "$@"
