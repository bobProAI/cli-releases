# cli-releases

Signed releases of the `ctx` command line tool (macOS on Apple silicon and Linux x64). No source code lives in this repository.

## Install

Run one command to install `ctx` (verified by SHA-256 checksum), add `~/.local/bin` to `~/.zprofile` on macOS (or print the `PATH` line to add on Linux), install the `ctx` agent skill for any detected local harness (`Claude Code`, `Codex`, `OMP`, `Pi`, `Agents`), and start GitHub device sign-in:

```sh
curl -fsSL https://raw.githubusercontent.com/bobProAI/cli-releases/main/ctx-install.sh | sh
```

When sign-in completes, `ctx` lists the projects your GitHub login can access and the first command to try. If your login has no projects yet, ask a `ctx` admin to add you.

## Update

Update `ctx` to the newest signed release and refresh local agent skills:

```sh
ctx update
```

Refresh local agent skills only (offline):

```sh
ctx update --skills
```

## Quickstart

Inside a mapped git repository, `ctx` detects the project from `git remote origin`. Otherwise pass `--project <slug>` or set `CTX_PROJECT`.

```sh
ctx brief                               # Project summary, logHead, pending records, and due commitments
ctx brief --all                         # Overview across all your projects
ctx brief --refresh --wait              # Queue a brief refresh and wait for it to finish
ctx changes --since <logHead>           # Entries changed since a log head
ctx ask "latest client decisions"       # Search checked entries and stored records
ctx path src/app.ts                     # Entries, PR staleness, doc drift, and merged-PR touches for a file
ctx who                                 # Checked person entries and entry owners
ctx show <id>                           # Show an entry (E4), weekly insight (I1), or stored record
ctx note "Client confirmed launch date" # Queue a session note
ctx --help                              # Full workflow, ID formats, exit codes, and command options
```

Add `--json` to any read or write command for structured JSON output. Run `ctx <command> --help` for per-command options and examples.

## Release assets

Each `ctx-v<version>` release publishes six files:

- `ctx-darwin-arm64` and `ctx-darwin-arm64.sig` (macOS on Apple silicon + Ed25519 signature)
- `ctx-linux-x64` and `ctx-linux-x64.sig` (Linux x64 + Ed25519 signature)
- `SHA256SUMS`
- `install.sh`
