# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## What this is

A **DDEV add-on** (not an application) that installs the RaiSE CLI (`rai`) into a **per-project
host virtualenv** (`.venv/` at the project root), exposed as plain `rai` and as `ddev rai …`.
There is no application code to build — the deliverables are a few declarative/config files that
DDEV copies into a consuming project's `.ddev/`, plus an install action that runs the upstream
installer on the host. The whole repo is the add-on package.

> Note: this add-on previously baked `rai` into the DDEV web *container* image (a `web-build`
> Dockerfile). It was pivoted to a **host `.venv`** install. If you find references to image
> baking / `web-build/` / `commands/web/rai`, they are stale.

## Commands

```bash
bats tests          # full test suite — requires ddev + bats-core + docker + network
bats tests/test.bats --filter "install from directory"   # run a single test by name
```

No build/lint step. Tests spin up a throwaway DDEV project in a tempdir, install the add-on from
the working tree (`ddev add-on get <repo-root>` — which runs the host installer), and assert
`.venv/bin/rai`, the binary directly, and `ddev rai --version` all work. No `ddev restart` is
needed (nothing is built into an image). CI (`.github/workflows/tests.yml`) runs the same `bats tests`.

The `install from release` test is opt-in: it only runs when `RAISE_RELEASE_REPO` is set (e.g.
`elabx/ddev-raise`), because it needs a published GitHub release. It is intentionally NOT gated on
`GITHUB_REPOSITORY` so CI doesn't try to install a release that doesn't exist yet.

## Architecture — how the pieces fit

The add-on does its real work at **`ddev add-on get` time on the host**, not at image-build time:

- **`install.yaml`** — the manifest. `project_files` lists what gets copied into the consumer's
  `.ddev/`. A `post_install_actions` step runs the upstream installer on the host:
  `curl -LsSf https://docs.raiseframework.ai/install.sh | bash -s -- --project-dir <approot> $RAISE_INSTALL_ARGS`.
  `removal_actions` delete the config and print cleanup notes.
- **`raise-install.env`** → copied to `.ddev/raise-install.env`. User-editable config; its only key
  `RAISE_INSTALL_ARGS` is sourced by the install action and passed verbatim to `install.sh`
  (default `--alpha`).
- **`commands/host/rai`** → copied to `.ddev/commands/host/rai`. A DDEV **host** command (runs on
  the host, not in the container) that execs `$DDEV_APPROOT/.venv/bin/rai "$@"`. Uses
  `## HostBinaryExists: .venv/bin/rai` so DDEV gives a friendly error if rai isn't installed yet.

### What the upstream installer does (and why it matters here)

The installer (read it with `curl -LsSf https://docs.raiseframework.ai/install.sh`) does three
things this add-on depends on:

1. Creates `.venv/` at the project root via `uv venv` and installs `raise-cli` into it
   (`.venv/bin/rai`). It does **not** put rai on a global PATH.
2. **Injects `.venv/bin` into agent settings** — writes `env.PATH` in `.claude/settings.json`
   and `.cursor/settings.json`. This is the load-bearing mechanism: it's how plain `rai` works in
   Claude Code / Cursor **without direnv** and with nothing installed system-wide. Do not break
   this assumption.
3. `--alpha` ⇒ `--prerelease=allow` + `--index-url <GitLab alpha registry> --extra-index-url pypi
   --index-strategy unsafe-best-match`. The 3.1 line is alpha-only (PyPI stable is 3.0.x), so
   `--alpha` is the default in `raise-install.env`.

### The direnv decision (don't reintroduce it)

The design goal is "type `rai`, not `ddev rai`" **without a system dependency on direnv**. That is
achieved by (1) the agent-settings `env.PATH` injection above for AI-driven use, and (2) the
`ddev rai` host command as a zero-PATH-setup fallback for raw terminals. direnv would only automate
bare `rai` in an interactive shell, at the cost of install + shell hook + per-dir `direnv allow` —
explicitly rejected. If asked to "make `rai` work in my terminal," prefer `source .venv/bin/activate`
or `ddev rai`, not a direnv/`.envrc` dependency.

## The `#ddev-generated` marker convention

Governs what DDEV overwrites/removes on re-install/upgrade:

- Files **with** `#ddev-generated` (`commands/host/rai`) are managed by DDEV and refreshed on
  upgrade — don't expect local edits to survive.
- `raise-install.env` deliberately has **no** marker so a user's `RAISE_INSTALL_ARGS` survives
  re-running `ddev add-on get`. Because it's unmarked, `install.yaml`'s `removal_actions` delete it
  explicitly (DDEV won't auto-remove unmarked files).

Keep the marker (or its deliberate absence) intact when editing — it's load-bearing.

## Re-applying config

There is no image cache to bust. To change the installed version/channel, edit
`RAISE_INSTALL_ARGS` in `.ddev/raise-install.env` and re-run `ddev add-on get elabx/ddev-raise`
(or run `install.sh` directly with the new args). The installer upgrades the existing `.venv` in place.
