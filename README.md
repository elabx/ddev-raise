# ddev-raise

A [DDEV](https://ddev.com) add-on that bakes the **[RaiSE](https://raiseframework.ai) CLI (`rai`)** into your project's web container, so you can run it as `ddev rai …`.

It mirrors the upstream installer at <https://docs.raiseframework.ai/install.sh> (which uses [`uv`](https://docs.astral.sh/uv/) + the `raise-cli` package), but installs into the **image** instead of a host `.venv`. That means:

- `rai` survives `ddev restart` / `ddev rebuild` — it's a layer in the web image, not a file in the synced project folder.
- The install is never shadowed by the host mount at `/var/www/html`, and it doesn't pollute your host `PATH` or other projects.
- RaiSE state still lives in your project (`.raise/`, `.claude/`, …), because `ddev rai` runs in the project root.

## Requirements

- DDEV `>= v1.23.5`
- Docker (as used by DDEV)

## Install

```bash
ddev add-on get elabx/ddev-raise   # once published to GitHub
# then build it into the web image:
ddev restart
```

Or from a local clone (useful for development):

```bash
ddev add-on get /path/to/ddev-raise
ddev restart
```

## Usage

```bash
ddev rai --version
ddev rai init --agent claude        # initialise RaiSE in the project
ddev rai session start --project . --context
ddev rai --help
```

`ddev rai` is a thin wrapper (`.ddev/commands/web/rai`) that forwards all arguments
to the `rai` binary inside the web container. It runs from the project root, so
`rai` operates on your mounted project files.

## How it works

| File | Role |
|------|------|
| `web-build/Dockerfile.raise` | Installs `uv`, then `uv tool install raise-cli` into image-internal paths (`/opt/raise`, `/usr/local/bin/rai`). Runs at image-build time. |
| `commands/web/rai` | Adds the `ddev rai` command, forwarding args to `rai` in the container. |
| `install.yaml` | Add-on manifest: copies the two files above into the project's `.ddev/` and prints next steps. |

## Configuration (channel / version)

The default is **RaiSE 3.1 (alpha channel)** — `raise-cli==3.1.*` resolved from the
RaiSE GitLab PyPI registry, because `3.1.x` is alpha-only (PyPI stable is still
`3.0.x`). DDEV doesn't pass arbitrary `--build-arg`s to web-build Dockerfiles, so to
change the channel or pin a version, edit the `ARG` defaults at the top of
`.ddev/web-build/Dockerfile.raise` and run `ddev restart`:

```dockerfile
# Back to latest stable (PyPI):
ARG RAISE_SPEC=raise-cli
ARG RAISE_PRERELEASE=disallow
ARG RAISE_EXTRA_INDEX=

# Pin an exact version (works on either channel):
ARG RAISE_SPEC=raise-cli==X.Y.Z
```

> Note: `.ddev/web-build/Dockerfile.raise` carries the `#ddev-generated` marker, so
> re-running `ddev add-on get` will overwrite your edits. To keep customisations,
> remove that marker line or manage the channel in your own fork of this add-on.

## Upgrading rai

`rai` is baked into the image, so to pick up a newer `raise-cli`:

```bash
ddev restart        # re-resolves "latest" from the configured channel
# or force a clean rebuild:
ddev debug rebuild
```

(`ddev rai upgrade` syncs RaiSE *skills/framework files* in the project — it does
not change the installed `raise-cli` package version.)

## Removing

```bash
ddev add-on remove raise
ddev restart        # rebuilds the web image without rai
```

## Why image-baked instead of a project `.venv`?

The upstream `install.sh` creates a `.venv` in the project directory and edits the
host's `.claude`/`.cursor` settings to put `.venv/bin` on PATH. That's ideal when
`rai` runs on the **host**. Inside DDEV, a host-built `.venv` (macOS/arm64) won't
run in the Linux container, and syncing a venv's thousands of files through the
mount is slow. Baking `raise-cli` into the web image with the same `uv` tooling
gives a clean, rebuild-safe `ddev rai`.

If you'd rather run `rai` on the host, use the upstream installer directly instead
of this add-on:

```bash
curl -fsSL https://docs.raiseframework.ai/install.sh | bash
```

## Development / tests

```bash
bats tests          # requires ddev + bats-core + docker
```

The test suite spins up a throwaway DDEV project, installs the add-on from the
working tree, restarts, and asserts that `ddev rai --version` works.

## License

MIT — see [LICENSE](LICENSE).
