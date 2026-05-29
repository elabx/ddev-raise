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
| `web-build/.env.raise` | User-editable config: which `raise-cli` version/channel to install. Read at build time. |
| `commands/web/rai` | Adds the `ddev rai` command, forwarding args to `rai` in the container. |
| `install.yaml` | Add-on manifest: copies the files above into the project's `.ddev/` and prints next steps. |

## Configuration (channel / version)

Which `raise-cli` build is baked in is controlled by a single config file,
**`.ddev/web-build/.env.raise`** — no Dockerfile editing required.

The default is **RaiSE 3.1 (alpha channel)** — `raise-cli==3.1.*` from the RaiSE
GitLab PyPI registry, because `3.1.x` is alpha-only (PyPI stable is still `3.0.x`).

Change it with the native `ddev dotenv set` command (recommended), then rebuild:

```bash
# Pin an exact version:
ddev dotenv set .ddev/web-build/.env.raise --raise-spec="raise-cli==3.1.0a2"
ddev restart

# Back to latest stable (PyPI):
ddev dotenv set .ddev/web-build/.env.raise \
  --raise-spec="raise-cli" --raise-prerelease="disallow" --raise-extra-index=""
ddev restart
```

Or just edit `.ddev/web-build/.env.raise` by hand and `ddev restart`. Keys:

| Key | Meaning |
|-----|---------|
| `RAISE_SPEC` | `uv` package spec: `raise-cli`, `raise-cli==3.1.*`, `raise-cli==3.1.0a2`, … |
| `RAISE_PRERELEASE` | `allow` (include alphas — needed for 3.1) or `disallow` (stable only) |
| `RAISE_EXTRA_INDEX` | Extra index URL (the RaiSE GitLab registry for alphas; empty = PyPI only) |
| `RAISE_PYTHON` | Python version `uv` builds the tool env with (default `3.13`) |

### How the config reaches the build

DDEV doesn't pass arbitrary `--build-arg`s to `web-build` Dockerfiles, and
`yaml_read_files` only runs at `ddev add-on get` time — not at the `ddev restart`
when the image actually builds. The `.ddev/web-build/` directory *is* the Docker
build context, though, so `Dockerfile.raise` `COPY`s `.env.raise` and sources it at
build time. When `.env.raise` changes, the `COPY` layer cache busts and `rai` is
reinstalled to match; otherwise the build is cached.

> `.env.raise` carries **no** `#ddev-generated` marker, so your edits survive
> re-running `ddev add-on get`. `Dockerfile.raise` *is* marked, so it stays in
> sync with the add-on on upgrade.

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
