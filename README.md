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

### Features (one dev container each)

| Command | What it does |
|---|---|
| `make feature NAME=x` | Creates a git worktree of hrmano_product at `../hrmano_features/x` on branch `feature/x` (from `origin/main`, or the existing branch), pulls the latest image, and writes the worktree's `.devcontainer/devcontainer.json`. Open the folder in Zed and accept "Reopen in Dev Container". Same as the `/devcontainer-create-json x` skill. |
| `make features` | Lists the feature worktrees, their branch and the state of their container. |
| `make feature-rm NAME=x` | Removes the feature's container, its volumes (including its Postgres data) and the worktree. The branch is kept. It refuses if the worktree has uncommitted changes or commits that aren't pushed; `FORCE=1` overrides. |
| `make install` | Installs the `/devcontainer-create-json`, `/devcontainer-list` and `/devcontainer-remove` skills in `~/.claude/skills`, and links `hrmano-feature` into `~/.local/bin`, both pointing at this checkout. Run it again after a skill changes. |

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
| `FEATURES` | `../hrmano_features` | Where feature worktrees go. |
| `NAME` | unset | Feature name for `make feature` and `make feature-rm`: lowercase letters, digits and dashes. |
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

## One dev container per feature (Zed)

Each feature gets its own worktree, branch and container. Several features can run at once without sharing builds, Postgres or the salary engine.

None of it needs this folder once it's installed. Claude started from any folder (hrmano_product, Zed's agent panel...) has the skills, and the `hrmano-feature` command works from any terminal on the Mac:

| Skill | Command | What it does |
|---|---|---|
| `/devcontainer-create-json x` | `hrmano-feature create x` | worktree `../hrmano_features/x` on `feature/x` with its `devcontainer.json`; the skill also opens it in Zed |
| `/devcontainer-list` | `hrmano-feature list` | feature worktrees, their branch and container state |
| `/devcontainer-remove x` | `hrmano-feature rm x` | removes the container, volumes and worktree, keeps the branch; refuses with unpushed or uncommitted work (`FORCE=1 hrmano-feature rm x` overrides; the skill never does) |

0. Once: `make install` (from this folder), and in Zed's settings (`~/.config/zed/settings.json`):
   ```json
   "file_scan_inclusions": [".env*", ".devcontainer/**"],
   ```
   Zed skips folders that git ignores, and `.devcontainer/` is git-excluded, so without this Zed finds no dev container config ("Found 0 configurations" in its log). `.env*` is Zed's default and must stay in the list.
1. In Claude Code on the Mac (a terminal or Zed's agent panel), run `/devcontainer-create-json payslip-export`. You can also run `hrmano-feature create payslip-export` in any terminal.
2. The skill opens `../hrmano_features/payslip-export` in Zed. Accept "Reopen in Dev Container", or use the command palette: "Project: Open Remote" → "Connect Dev Container". The first start runs `hrmano-post-create`, which takes a few minutes.
3. In Zed's terminal, which now runs inside the container, start `claude`. Review its work as it goes: the files, Zed's git panel and its signed commits as `aroba-agent`. When done, it pushes `feature/payslip-export` and you review the pull request.
4. After the merge, run `make feature-rm NAME=payslip-export`.

Tested on 30 December 2026 with Zed 1.33.0: Zed built the container from the generated config, the setup script ran, and in Zed's terminal the user is `vscode` (uid 1000) with Docker working and signed commits as `aroba-agent`.

The generated `devcontainer.json` follows `product/devcontainer.json`, with plain paths instead of `${localEnv:…}`, because Zed doesn't run through the Makefile. It differs in these ways:
- the container is named `hrmano-<feature>`;
- the build volumes are `hrmano-f-<feature>-*`, and only the agent identity and download caches are shared;
- the main repo's `.git` is mounted at the same path, because a worktree's `.git` file points into it;
- there are no `forwardPorts`, because every feature uses the same ports;
- `updateRemoteUserUID` is `false`. Otherwise Zed changes `vscode` to your Mac uid (501), and `vscode` can no longer write to the tools in the image, which belong to uid 1000. The dev container CLI only does that on Linux hosts.

`.devcontainer/` is excluded in hrmano_product's `.git/info/exclude`, so it's never committed.

Things to know:
- Each container runs its own Docker (Postgres) and compiles Elixir and Rust. Three or four at once need a fair amount of memory in Docker's settings.
- A worktree has its own path, so Claude Code keeps separate project memories for it under `~/.claude/projects/`. They're not the ones from `../hrmano_product`.
- The agent can write to the main repo's `.git`. Before, it could write to the whole product folder, so this gives it no new access.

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

Three helper scripts are in `/usr/local/bin`:

- `hrmano-post-create`: one-time workspace setup (see below). It's safe to run again.
- `hrmano-agent-git setup|status|register`: the agent's signing key and git identity (see [Agent git identity](#agent-git-identity)).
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
- **`~/.claude` from the host** brings your settings, plugins (superpowers) and memories. `CLAUDE_CONFIG_DIR` points there, so the container's login (`.credentials.json`) and config (`.claude.json`) survive rebuilds. They live in the host's `~/.claude`, which the Mac's Claude Code doesn't read (it uses the Keychain and `~/.claude.json`). You log in once inside the container (see [Things to know](#things-to-know)).
- **Build artifacts live in named volumes:** `apps/app/_build`, `apps/app/deps`, `apps/salary/target` and `apps/public/node_modules`. Linux NIFs, `sharp` and cargo builds never mix with the macOS ones in your checkout, so builds on the Mac and in the container don't break each other.
- **Docker-in-docker** (`"moby": false`, which Debian 13 requires) runs Postgres and lets the agent build the app and salary images.
- **Hex and cargo download caches** are kept in volumes across rebuilds.
- **The agent's git identity** is mounted read-only, and its signing key and `gh` login are kept in volumes (see [Agent git identity](#agent-git-identity)).

### Tested

On Apple silicon, with `make up PRODUCT=<a clone of hrmano_product>`:

- `apps/salary`: `cargo test --workspace --locked` gave 416 passed.
- `apps/app`: `mix compile --warnings-as-errors` passed, and `mix test` gave 1194 tests, 0 failures, against Postgres and the engine started by `hrmano-services`.
- `apps/public`: `npm run build` passed.

## Agent git identity

Commits made in the container are authored by the agent's own GitHub account and signed with the agent's own SSH key, so on GitHub they show as **Verified** and clearly come from the agent, not from you. Your commits on the Mac are unchanged.

How it's set up:

- **Identity:** [`product/agent.gitconfig`](product/agent.gitconfig) sets the agent's name, noreply email, SSH commit signing and HTTPS access to GitHub. It's mounted read-only at `/etc/hrmano/agent.gitconfig`, and `GIT_CONFIG_GLOBAL` points git at it. The agent can't change its identity (`git config --global` fails), and a `~/.gitconfig` an editor copies in from the Mac is ignored.
- **Signing key:** generated inside the container by `hrmano-agent-git setup` (post-create runs it), kept in the `hrmano-agent-keys` volume so it survives `make update`. It never exists on the Mac.
- **GitHub access:** git uses `gh` as its credential helper, and `git@github.com:` remotes are rewritten to HTTPS, so pushes use the agent's `gh` login. That login is kept in the `hrmano-agent-gh` volume.

**One-time setup:**

1. From your account, invite the agent account as a collaborator with **Write** access to hrmano_product (repo Settings → Collaborators), and accept the invitation as the agent.
2. In `product/agent.gitconfig`, set `name` to the agent's login, and `email` to its noreply address, `<id>+<login>@users.noreply.github.com`. Get the id with `gh api users/<login> --jq .id`.
3. `make up`. Post-create creates the signing key and shows the identity.
4. In the container (`make enter`), log in to GitHub **as the agent**. Type the command on one line:

   ```bash
   gh auth login --hostname github.com --git-protocol https --web
   ```

   The container has no browser, so `gh` fails to open one ("Failed opening a web browser…"). That's expected; leave it waiting. On the Mac, in a private browser window signed in as the agent (not as yourself), open https://github.com/login/device, enter the code `gh` printed and authorize. The container then shows `✓ Logged in as <agent>`.

5. Register the signing key on the agent's account, as a **Signing Key**:
   - **By hand (recommended):** `cat ~/.agent-keys/id_ed25519.pub` in the container, then on https://github.com/settings/ssh/new (as the agent) choose key type **Signing Key** and paste it. The agent's token then needs no permission over its own keys.
   - **Or from the container:** `gh auth refresh --hostname github.com --scopes admin:ssh_signing_key`, then `hrmano-agent-git register`.

6. Check with `hrmano-agent-git status`. It shows the author, the key fingerprint, the GitHub login and whether the key is registered.

To replace the key, delete it from the agent's GitHub account (Settings → SSH and GPG keys) and remove the `hrmano-agent-keys` volume. The next `make up` creates a new key; register it again.

## Things to know

- **Claude Code login.** Log in from the container's shell, not from inside Claude Code:

  ```bash
  make enter
  claude auth login     # open the printed URL on the Mac, paste the code back
  claude auth status    # "loggedIn": true
  ```

  The container has no browser, so open the printed URL in your browser on the Mac, signed in to your Claude account. Then paste the code the page shows at the `Paste code here` prompt. The login is saved in `~/.claude/.credentials.json` and survives `make update`. If Claude Code keeps asking you to log in, check `claude auth status` and run `claude auth login` again. It's also needed when the login expires (`loginExpiresAt` in the status).
- **Host hooks.** Hooks in your host `~/.claude/settings.json` that call macOS tools (rex, for example) will fail inside the container. Claude Code continues anyway.
- **GitHub access.** The agent pushes and opens PRs as its own account (see [Agent git identity](#agent-git-identity)). The project's `.claude/settings.json` still asks before `git push`.
- **Playwright MCP.** Add it with the system Chromium (Playwright's own has no linux-arm64 build):

  ```bash
  claude mcp add playwright -- playwright-mcp --headless --executable-path /usr/bin/chromium --browser chromium --no-sandbox
  ```

- **Salary engine image on arm64.** `hrmano-services` runs the engine with cargo. `apps/salary/Dockerfile` downloads an x86_64 `protoc`, so `docker build` of that image fails on arm64 unless you pass `--platform linux/amd64`.
- **Bumping versions.** The pinned versions are `ARG`s at the top of the `Dockerfile`. When the product bumps Elixir/OTP, Rust, protoc or terraform, bump them here too and rebuild. Anything not baked in is installed by `mise install` on first use, so a mismatch is slower but doesn't break.
