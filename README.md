# ddev-raise

A [DDEV](https://ddev.com) add-on that installs the **[RaiSE](https://raiseframework.ai) CLI (`rai`)**
into a **per-project host virtualenv** (`.venv/`), so you can run it as plain `rai`
(and as `ddev rai …`) — **no direnv required**.

It runs the upstream installer at <https://docs.raiseframework.ai/install.sh> (which uses
[`uv`](https://docs.astral.sh/uv/) + the `raise-cli` package) at `ddev add-on get` time,
defaulting to the **alpha channel** (`--alpha`). The installer:

- creates `.venv/` at the project root and installs `raise-cli` into it (`.venv/bin/rai`);
- injects `.venv/bin` into your **agent settings** (`.claude/settings.json`, `.cursor/settings.json`
  `env.PATH`), so **Claude Code / Cursor run plain `rai` with zero setup** — this is what replaces
  direnv (see [How `rai` is on PATH](#how-rai-is-on-path-without-direnv));
- keeps each project on its own RaiSE version — no global install, no `pipx`.

## Requirements

- DDEV `>= v1.23.5`
- Docker (as used by DDEV)
- Network access at install time (the installer fetches `uv` + `raise-cli`)

## Install

```bash
ddev add-on get elabx/ddev-raise   # once published to GitHub
```

Or from a local clone (useful for development):

```bash
ddev add-on get /path/to/ddev-raise
```

No `ddev restart` needed — the install happens on the host during `add-on get`, not in an image
build. (`rai` is installed on the host, not in the web container.)

## Usage

```bash
rai --version                      # plain rai — works in Claude Code / Cursor
rai init --agent claude            # initialise RaiSE in the project
rai session start --project . --context

ddev rai --version                 # identical, from any shell (no PATH setup needed)
```

`ddev rai` is a DDEV **host** command (`.ddev/commands/host/rai`) that execs
`$DDEV_APPROOT/.venv/bin/rai`. It's a zero-setup fallback for shells where the venv isn't on
PATH; it always targets *this* project's venv.

## How `rai` is on PATH (without direnv)

The goal is to type `rai`, not `ddev rai` — but without depending on `direnv` being installed on
the machine. We don't need it, because the venv is surfaced two ways, both committed/local to the
project and needing **nothing installed system-wide**:

1. **Agent settings `env.PATH`** — the installer writes `.venv/bin` into
   `.claude/settings.json` (and `.cursor/settings.json`) under `env.PATH`. Claude Code and Cursor
   apply that to the shells they spawn, so plain `rai` Just Works inside the agent. This is the
   primary path and the one that matters for AI-driven workflows.
2. **`ddev rai`** — the host command above, for a raw terminal, with no PATH changes at all.

For your *own* interactive terminal, if you want bare `rai` there too, activate the venv
(`source .venv/bin/activate`) — or just use `ddev rai`. `direnv` would only automate that one case,
at the cost of a system dependency + shell hook + per-directory `direnv allow`, so this add-on
deliberately doesn't use it.

## Configuration (channel / version)

Which `raise-cli` build is installed is controlled by the args passed to the installer, in
**`.ddev/raise-install.env`**:

```sh
# .ddev/raise-install.env
RAISE_INSTALL_ARGS="--alpha"        # default — 3.1 line is alpha-only
```

`RAISE_INSTALL_ARGS` is forwarded verbatim to `install.sh`. Useful values:

| Value | Meaning |
|-------|---------|
| `--alpha` | Latest alpha from the RaiSE GitLab registry (default; required for the 3.1 line) |
| `--pre` | Latest pre-release from PyPI |
| `--version 3.1.0a2` | Pin an exact version |
| *(empty)* | Latest stable from PyPI |

After editing, re-apply with `ddev add-on get elabx/ddev-raise` (or run the installer directly).

> `raise-install.env` carries **no** `#ddev-generated` marker, so your edits survive re-running
> `ddev add-on get`. The `ddev rai` host command *is* marked, so it stays in sync with the add-on
> on upgrade.

## Upgrading rai

Re-run the installer to pull a newer `raise-cli` from the configured channel:

```bash
ddev add-on get elabx/ddev-raise          # re-runs install.sh with RAISE_INSTALL_ARGS
# or run it directly:
curl -LsSf https://docs.raiseframework.ai/install.sh | bash -s -- --alpha
```

(`rai upgrade` syncs RaiSE *skills/framework files* in the project — it does not change the
installed `raise-cli` package version.)

## Removing

```bash
ddev add-on remove raise   # removes the ddev rai command + config
rm -rf .venv               # remove the installed rai (and drop .venv/bin from
                           # .claude/settings.json env.PATH if you added nothing else there)
```

## Why a host `.venv` (not baked into the web image)?

`rai` is an authoring/agent tool you drive from where your agent runs — typically the **host**,
alongside your `.claude`/`.cursor` configs. A host `.venv` is exactly what the upstream installer
targets, it lets the agent see `rai` via settings `env.PATH`, and it avoids the macOS/arm64 ↔ Linux
mismatch and slow venv-over-mount sync you'd hit baking it into the container. This add-on just
wraps that host install behind `ddev add-on get` and adds a `ddev rai` convenience command.

## Development / tests

```bash
bats tests          # requires ddev + bats-core + docker + network
```

The test suite spins up a throwaway DDEV project, installs the add-on from the working tree (which
runs the host installer), and asserts that `.venv/bin/rai`, plain invocation, and `ddev rai` all
work.

## License

MIT — see [LICENSE](LICENSE).
