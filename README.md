# hrmano agent dev container

A [Dev Container](https://containers.dev/) image for the coding agent (Claude Code) that builds [hrmano_product](https://github.com/AlexandreRoba/hrmano_product). The agent works in this container instead of on the Mac, so it can't reach your other projects or the host's credentials (Scaleway, 1Password, SSH keys).

Inspired by [julie-ng/julieio-agent-devcontainer](https://github.com/julie-ng/julieio-agent-devcontainer).

## Make commands

Run them from this folder. `make` on its own runs `make help`.

### Daily use

| Command | What it does |
|---|---|
| `make up` | Starts the dev container for hrmano_product. The first time, it pulls the image if needed, creates the container and runs `hrmano-post-create`, which takes a few minutes. After that it just starts the existing container. It ends with a JSON line showing `"outcome":"success"`. |
| `make claude` | Starts Claude Code inside the running container, in the product folder. Run `make up` first. |
| `make enter` | Opens a zsh shell inside the running container, in the product folder. Use it to run `hrmano-services`, `mix`, `cargo` and so on yourself. Run `make up` first. |
| `make down` | Stops and removes the container. The volumes stay (deps, `_build`, `target`, `node_modules`, caches), so the next `make up` is quick. Nothing in hrmano_product is touched. |

### Image

| Command | What it does |
|---|---|
| `make pull` | Downloads the image published to Docker Hub. The running container doesn't change until it's recreated (see `make update`). Fails if `DOCKERHUB_USER` is empty. |
| `make update` | `make pull`, then `make down` and `make up`: recreates the container from the latest published image. Run it after a new image is published (after a push, or the weekly rebuild). |
| `make build` | Builds the image on this machine for its own architecture, under the same name and tag as the published one. The next container created uses it. `GITHUB_TOKEN=$(gh auth token) make build` avoids GitHub API rate limits during the build. |
| `make shell` | Opens a throwaway shell in the image, with no product folder and no mounts. It's removed on exit. Use it to look inside the image. |
| `make help` | Shows the image and product folder in use, and lists the commands. |

`make up` reuses an existing container even if a newer image is available. To switch images, recreate the container with `make update` (published image) or `make down up` (local build).

### Variables

Set them on the command line, for example `make update TAG=sha-abc1234`, or change the defaults at the top of the `Makefile`.

| Variable | Default | Meaning |
|---|---|---|
| `DOCKERHUB_USER` | `alexandreroba` | Docker Hub account the image is published to. Empty means the local image `hrmano/agent-devcontainer` is used and there's nothing to pull. |
| `TAG` | `latest` | Image tag, for example `1.2.3` or `sha-abc1234` to go back to an earlier build. |
| `PRODUCT` | `../hrmano_product` | The repo the container works on. |
| `CONFIG` | `product/devcontainer.json` | The devcontainer config. |
| `PLATFORM` | this machine's (`linux/arm64` on Apple silicon) | Platform for `make build` and `make pull`. |
| `DEVCONTAINER` | `npx -y @devcontainers/cli@0.93.0` | Dev Containers CLI command. Set it to `devcontainer` if it's installed. |
| `GITHUB_TOKEN` | unset | `make build` only: token for GitHub downloads during the build. |

### Common workflows

```bash
# First time
make up && make claude

# A new image was published
make update

# Try a Dockerfile change before pushing it
make build && make down up
# ...then, once it's pushed and published
make update
```

## What's in the image

The base image is `mcr.microsoft.com/devcontainers/base:debian13`. It's Debian 13 (trixie), the same Debian as `apps/app`'s builder and runtime images, with the non-root `vscode` user and sudo.

| For | Tool | Where the version comes from |
|---|---|---|
| `apps/app` | Erlang/OTP 27.3.4.6, Elixir 1.19.4 | copied from `hexpm/elixir` (the image `apps/app/Dockerfile` builds with). Keep in step with `apps/app/.tool-versions` |
| | Hex, rebar, `protoc-gen-elixir` 0.17.1 | `protobuf` in `apps/app/mix.lock`, for `protos_gen.sh` |
| | `inotify-tools`, `build-essential` | Phoenix live reload, NIFs (bcrypt) |
| | `chromium` | ChromicPDF payslips |
| `apps/salary` | Rust 1.100.0 + rustfmt + clippy (rustup) | `apps/salary/rust-toolchain.toml` |
| | `protoc` 36.2 (mise) | `apps/salary/mise.toml` |
| `apps/public` | Node 24 (mise, global) | |
| `infra` | `terraform` 1.14.6 (mise) | `infra/mise.toml` (for fmt/validate; plan/apply stay on the host) |
| repo | `backlog` (Backlog.md), installed by post-create | root `mise.toml` |
| agent | Claude Code (native installer, self-updating) | |
| | `@playwright/mcp` 0.0.88 + Chromium | browser for checking and screenshotting the UI |
| general | `mise`, `gh`, `jq`, `yq`, `psql` 17, `git`, `zsh` | |

Two helper scripts are in `/usr/local/bin`:

- `hrmano-post-create`: one-time workspace setup (see below). It's safe to run again.
- `hrmano-services up|down|status|logs [db|salary]` starts what `apps/app` needs on the same ports as on the host and in CI:
  - Postgres 17 on `localhost:5432`, from `apps/app/compose.yaml`, through docker-in-docker.
  - The salary engine on `localhost:50051`, built with cargo and run in the background.

Not included on purpose: `scw` and `op`. The agent gets no cloud or 1Password access, and terraform plan/apply stay on the host.

## Publish

[`.github/workflows/publish.yml`](.github/workflows/publish.yml) builds the image and pushes it to Docker Hub as `<DOCKERHUB_USERNAME>/hrmano-agent-devcontainer`. Like Julie Ng's workflow, it uses Docker's reusable [github-builder](https://github.com/docker/github-builder). That workflow builds on a native runner, signs the attestations and pushes the image.

- **Platform:** `linux/arm64` only, built on a native arm64 runner (`ubuntu-26.04-arm`), because only Apple silicon runs this image. Add `linux/amd64` to `platforms` if that changes.
- **When it runs:**
  - on pushes to `main` that change the image (`Dockerfile`, `scripts/`, the workflow);
  - on `v*` tags;
  - every Monday, to pick up base-image security fixes;
  - manually, from the Actions tab.
- **Tags:**
  - `latest` for each build of `main`;
  - `sha-<short>` for every build;
  - `1.2.3` and `1.2` for a `v1.2.3` git tag.
- **Cache:** layers are cached in the GitHub Actions cache, so a build that doesn't touch the Dockerfile is quick.

**One-time setup**, in the GitHub repo under Settings → Secrets and variables → Actions:

| Kind | Name | Value |
|---|---|---|
| Variable | `DOCKERHUB_USERNAME` | your Docker Hub account |
| Secret | `DOCKERHUB_TOKEN` | a Docker Hub access token with **Read & Write** (Account settings → Personal access tokens) |

The Makefile's `DOCKERHUB_USER` must name the same account (it's `alexandreroba`).

## Build checks

The image build fails if a tool doesn't run. It checks Erlang crypto/ssl, Elixir, Rust, protoc, terraform, Node and Claude Code, takes a headless Chromium screenshot and launches Playwright with the system Chromium. Chromium prints `dbus` errors during the build. They're harmless.

## Use it in hrmano_product

The config lives here, in [`product/devcontainer.json`](product/devcontainer.json), not in hrmano_product. How you run your agent isn't part of the product, and the product repo stays free of personal setup. It's not in `.devcontainer/`, so opening this repo in an editor doesn't offer to reopen *it* in the container.

The Makefile drives the [Dev Containers CLI](https://github.com/devcontainers/cli) (through `npx`, so nothing to install). It expects hrmano_product next to this folder; set `PRODUCT=/path/to/hrmano_product` otherwise.

Start it with `make up`, then `make claude` or `make enter` (see [Make commands](#make-commands)).

On first `make up`, `postCreateCommand` runs `hrmano-post-create`. It:

- installs the repo's mise tools;
- runs `mix deps.get`, `cargo fetch` and `npm ci`.

Then, inside the container:

```bash
hrmano-services up
cd apps/app && mix setup && mix phx.server   # http://localhost:4000
```

**Using an editor instead of the Makefile.** VS Code's Dev Containers extension only looks for a config inside the folder you open. To use this config from VS Code, attach to the running container (**Dev Containers: Attach to Running Container**) after `make up`. You can also point the `dev.containers.repositoryConfigurationPaths` setting at a folder that holds this config under the repo's git remote path.

### What the devcontainer.json does

- **Same path as the host.** The repo is mounted at its own host path (`${localWorkspaceFolder}`), so Claude Code finds the project's memories (`~/.claude/projects/-Users-aroba-Developer-hrmano-hrmano-product` for yours).
- **`~/.claude` from the host** brings your settings, plugins (superpowers) and memories. `CLAUDE_CONFIG_DIR` points there, so the container's login (`.credentials.json`) and config (`.claude.json`) survive rebuilds. They live in the host's `~/.claude`, which the Mac's Claude Code doesn't read (it uses the Keychain and `~/.claude.json`). You log in once inside the container.
- **Build artifacts live in named volumes:** `apps/app/_build`, `apps/app/deps`, `apps/salary/target` and `apps/public/node_modules`. Linux NIFs, `sharp` and cargo builds never mix with the macOS ones in your checkout, so builds on the Mac and in the container don't break each other.
- **Docker-in-docker** (`"moby": false`, which Debian 13 requires) runs Postgres and lets the agent build the app and salary images.
- **Hex and cargo download caches** are kept in volumes across rebuilds.

### Tested

On Apple silicon, with `make up PRODUCT=<a clone of hrmano_product>`:

- `apps/salary`: `cargo test --workspace --locked` gave 416 passed.
- `apps/app`: `mix compile --warnings-as-errors` passed, and `mix test` gave 1194 tests, 0 failures, against Postgres and the engine started by `hrmano-services`.
- `apps/public`: `npm run build` passed.

## Things to know

- **Host hooks.** Hooks in your host `~/.claude/settings.json` that call macOS tools (rex, for example) will fail inside the container. Claude Code continues anyway.
- **GitHub access.** For the agent to push or open PRs, run `gh auth login` inside the container, ideally with a fine-grained token limited to hrmano_product, then `gh auth setup-git`. The project's `.claude/settings.json` already asks before `git push`.
- **Playwright MCP.** Add it with the system Chromium (Playwright's own has no linux-arm64 build):

  ```bash
  claude mcp add playwright -- playwright-mcp --headless --executable-path /usr/bin/chromium --browser chromium --no-sandbox
  ```

- **Salary engine image on arm64.** `hrmano-services` runs the engine with cargo. `apps/salary/Dockerfile` downloads an x86_64 `protoc`, so `docker build` of that image fails on arm64 unless you pass `--platform linux/amd64`.
- **Bumping versions.** The pinned versions are `ARG`s at the top of the `Dockerfile`. When the product bumps Elixir/OTP, Rust, protoc or terraform, bump them here too and rebuild. Anything not baked in is installed by `mise install` on first use, so a mismatch is slower but doesn't break.
