# hrmano/agent-devcontainer
#
# Dev container image for the coding agent (Claude Code) that builds the
# hrmano_product monorepo: apps/app (Elixir/Phoenix/Ash), apps/salary (Rust
# gRPC engine), apps/public (Eleventy), protos/ and infra/ (Terraform).
#
# Inspired by github.com/julie-ng/julieio-agent-devcontainer.
#
# Notes:
#   - FROM Microsoft's devcontainer image for devcontainer-spec compat
#     (non-root `vscode` user, sudo, features). Debian 13 (trixie), the same
#     Debian as apps/app's builder and runtime images.
#   - Erlang/OTP and Elixir are copied from the hexpm/elixir image that
#     apps/app/Dockerfile builds with, not compiled from source by mise/asdf
#     (that takes ~15 min and needs a full build toolchain). Same Debian, so
#     the binaries run as-is. Keep the versions in step with
#     apps/app/.tool-versions.
#   - Rust comes from rustup: apps/salary/rust-toolchain.toml selects the
#     toolchain, and the pinned one is preinstalled below.
#   - Everything else the repo pins in mise.toml (protoc, terraform,
#     Backlog.md) comes from mise. Common versions are preinstalled; the rest
#     is installed by `hrmano-post-create` on first start.
#   - Postgres and the salary engine run as containers next to the agent via
#     the docker-in-docker feature (see product/devcontainer.json), the same
#     way CI runs them.
#   - No cloud CLIs (scw, op): the agent gets no Scaleway or 1Password access.
#     Terraform is here for fmt/validate; plan/apply stay on the host.

# ---- Pinned versions -------------------------------------------------------
# Bump manually; they don't auto-track latest.
ARG BASE_IMAGE_TAG=debian13
# Mirror apps/app/.tool-versions and apps/app/Dockerfile.
ARG ELIXIR_VERSION=1.19.4
ARG OTP_VERSION=27.3.4.6
ARG HEXPM_DEBIAN_TAG=trixie-20260223-slim
# protobuf hex package in apps/app/mix.lock (protoc-gen-elixir for protos_gen.sh).
ARG PROTOBUF_EX_VERSION=0.17.1
# Mirror apps/salary/rust-toolchain.toml.
ARG RUST_TOOLCHAIN=1.100.0
# Mirror apps/salary/mise.toml and infra/mise.toml.
ARG PROTOC_VERSION=36.2
ARG TERRAFORM_VERSION=1.14.6
# Tooling.
ARG MISE_VERSION=v2026.12.16
ARG NODE_VERSION=24
ARG YQ_VERSION=v4.55.1
ARG PLAYWRIGHT_MCP_VERSION=0.0.88

# Erlang + Elixir source: the image apps/app is built with.
FROM docker.io/hexpm/elixir:${ELIXIR_VERSION}-erlang-${OTP_VERSION}-debian-${HEXPM_DEBIAN_TAG} AS beam

FROM mcr.microsoft.com/devcontainers/base:${BASE_IMAGE_TAG}

ARG PROTOBUF_EX_VERSION
ARG RUST_TOOLCHAIN
ARG PROTOC_VERSION
ARG TERRAFORM_VERSION
ARG MISE_VERSION
ARG NODE_VERSION
ARG YQ_VERSION
ARG PLAYWRIGHT_MCP_VERSION
ARG TARGETARCH

# ---- OS packages -----------------------------------------------------------
# - build-essential/autoconf/pkg-config: NIF deps (bcrypt_elixir, ...) and
#   Rust crates with C code.
# - libssl/libncurses/zlib: runtime libs for the copied Erlang.
# - inotify-tools: Phoenix live reload (file_system) on Linux.
# - postgresql-client: psql against the compose db (postgres 17).
# - chromium + fonts: ChromicPDF payslips and @playwright/mcp screenshots.
# - jq/less/vim/unzip/xz/gnupg/openssh-client: general sandbox hygiene.
RUN apt-get update && apt-get install -y --no-install-recommends \
        build-essential \
        autoconf \
        pkg-config \
        libssl-dev \
        libncurses-dev \
        zlib1g-dev \
        inotify-tools \
        postgresql-client \
        chromium \
        fonts-liberation \
        fonts-noto-color-emoji \
        jq \
        unzip \
        xz-utils \
        less \
        vim \
        gnupg \
        ca-certificates \
        openssh-client \
    && rm -rf /var/lib/apt/lists/*

# yq (Go binary, mikefarah/yq) — apt's yq is an unrelated Python wrapper.
RUN curl -fsSL -o /usr/local/bin/yq \
        "https://github.com/mikefarah/yq/releases/download/${YQ_VERSION}/yq_linux_${TARGETARCH}" && \
    chmod +x /usr/local/bin/yq

# GitHub CLI — official apt repo, so it stays updatable through apt.
RUN mkdir -p -m 755 /etc/apt/keyrings && \
    curl -fsSL https://cli.github.com/packages/githubcli-archive-keyring.gpg \
        -o /etc/apt/keyrings/githubcli-archive-keyring.gpg && \
    chmod go+r /etc/apt/keyrings/githubcli-archive-keyring.gpg && \
    echo "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/githubcli-archive-keyring.gpg] https://cli.github.com/packages stable main" \
        > /etc/apt/sources.list.d/github-cli.list && \
    apt-get update && apt-get install -y --no-install-recommends gh && \
    rm -rf /var/lib/apt/lists/*

# ---- Erlang/OTP + Elixir ---------------------------------------------------
COPY --from=beam /usr/local/lib/erlang /usr/local/lib/erlang
COPY --from=beam /usr/local/lib/elixir /usr/local/lib/elixir
RUN for b in ct_run dialyzer epmd erl erlc escript run_erl to_erl typer; do \
        ln -sf "../lib/erlang/bin/$b" "/usr/local/bin/$b"; \
    done && \
    for b in elixir elixirc iex mix; do \
        ln -sf "../lib/elixir/bin/$b" "/usr/local/bin/$b"; \
    done

# ---- Shared tool homes, owned by vscode ------------------------------------
# rustup/cargo and mise live outside $HOME so a dotfiles repo can't drop them,
# and are owned by vscode so `rustup toolchain install`, `cargo install` and
# `mise install` work without sudo.
# mise shims on PATH make repo-pinned tools (mise.toml) resolve per directory
# in non-interactive shells too (postCreateCommand, agents).
# MISE_DISABLE_TOOLS: apps/app/.tool-versions also lists erlang/elixir (from
# the image here) and host-only tools; without this `mise install` there would
# compile Erlang from source.
ENV LANG=C.UTF-8 \
    LC_ALL=C.UTF-8 \
    RUSTUP_HOME=/usr/local/rustup \
    CARGO_HOME=/usr/local/cargo \
    MISE_DATA_DIR=/usr/local/share/mise \
    MISE_CACHE_DIR=/home/vscode/.cache/mise \
    MISE_DISABLE_TOOLS=erlang,elixir,packer,age,sops,github-cli,jq \
    MISE_YES=1 \
    CHROME_BIN=/usr/bin/chromium \
    PLAYWRIGHT_SKIP_BROWSER_DOWNLOAD=1
ENV PATH=/home/vscode/.local/bin:/home/vscode/.mix/escripts:${CARGO_HOME}/bin:${MISE_DATA_DIR}/shims:${PATH}

RUN install -d -o vscode -g vscode "${RUSTUP_HOME}" "${CARGO_HOME}" "${MISE_DATA_DIR}"

# mise — single static binary from the GitHub release, checksum-verified.
RUN set -eu; \
    case "${TARGETARCH}" in \
        amd64) mise_arch=x64 ;; \
        arm64) mise_arch=arm64 ;; \
        *) echo "Unsupported mise architecture: ${TARGETARCH}" >&2; exit 1 ;; \
    esac; \
    mise_file="mise-${MISE_VERSION}-linux-${mise_arch}"; \
    tmp_dir="$(mktemp -d)"; trap 'rm -rf "${tmp_dir}"' EXIT; cd "${tmp_dir}"; \
    curl -fsSLO "https://github.com/jdx/mise/releases/download/${MISE_VERSION}/${mise_file}"; \
    curl -fsSL -o SHASUMS256.txt "https://github.com/jdx/mise/releases/download/${MISE_VERSION}/SHASUMS256.txt"; \
    grep " ./${mise_file}\$" SHASUMS256.txt | sha256sum --check; \
    install -m 0755 "${mise_file}" /usr/local/bin/mise

# Debian's /etc/profile resets PATH in bash login shells (`bash -l`), which
# drops the tool dirs set by ENV above: put them back.
# Activate mise in interactive shells too (system-wide rc files, so dotfiles
# replacing ~/.zshrc don't drop it).
RUN printf '%s\n' \
        'for d in "${MISE_DATA_DIR}/shims" "${CARGO_HOME}/bin" "$HOME/.mix/escripts" "$HOME/.local/bin"; do' \
        '  case ":$PATH:" in *":$d:"*) ;; *) PATH="$d:$PATH" ;; esac' \
        'done' \
        'export PATH' \
        > /etc/profile.d/hrmano-path.sh && \
    echo 'eval "$(mise activate zsh)"' >> /etc/zsh/zshrc && \
    echo 'eval "$(mise activate bash)"' >> /etc/bash.bashrc

# Helper scripts (post-create setup, local services).
COPY --chmod=0755 scripts/hrmano-post-create scripts/hrmano-services scripts/hrmano-agent-git /usr/local/bin/

USER vscode

# ---- Rust ------------------------------------------------------------------
RUN curl -fsSL https://sh.rustup.rs | \
        sh -s -- -y --no-modify-path --profile minimal \
            --default-toolchain "${RUST_TOOLCHAIN}" -c rustfmt -c clippy && \
    rustup --version && cargo --version

# ---- mise tools ------------------------------------------------------------
# Global: Node for apps/public and npx-based MCP servers.
# Preinstalled (not activated): the repo's pinned protoc and terraform, so the
# first `mise install` in the repo is a no-op for them.
# Optional build secret `github_token` raises the GitHub API rate limit:
#   docker buildx build --secret id=github_token,env=GITHUB_TOKEN ...
RUN --mount=type=secret,id=github_token,uid=1000,required=false \
    if [ -s /run/secrets/github_token ]; then export GITHUB_TOKEN="$(cat /run/secrets/github_token)"; fi; \
    mise use -g "node@${NODE_VERSION}" && \
    mise install "protoc@${PROTOC_VERSION}" "terraform@${TERRAFORM_VERSION}" && \
    rm -rf /home/vscode/.cache/mise

# @playwright/mcp — lets the agent drive a browser to check and screenshot
# the Phoenix app and the public site. Playwright has no env var for a custom
# browser path, so MCP server args must include:
#   --executable-path /usr/bin/chromium --browser chromium
RUN npm install -g "@playwright/mcp@${PLAYWRIGHT_MCP_VERSION}" && mise reshim

# ---- Elixir tooling --------------------------------------------------------
# Hex + rebar, and protoc-gen-elixir for apps/app/protos_gen.sh.
RUN mix local.hex --force && \
    mix local.rebar --force && \
    mix escript.install hex protobuf "${PROTOBUF_EX_VERSION}" --force

# ---- Claude Code -----------------------------------------------------------
# Native installer: ~/.local/bin/claude, self-updating.
RUN curl -fsSL https://claude.ai/install.sh | bash

USER root

# zsh — already installed in the base image but not vscode's default shell.
RUN chsh -s /usr/bin/zsh vscode

# Dirs that devcontainer.json mounts volumes or files over, owned by vscode.
# Otherwise Docker creates them as root and the agent can't write to them.
RUN install -d -o vscode -g vscode \
        /home/vscode/.claude \
        /home/vscode/.cache \
        /home/vscode/.config \
        /home/vscode/.hex \
        /home/vscode/.config/gh \
        "${CARGO_HOME}/registry" && \
    install -d -m 0700 -o vscode -g vscode /home/vscode/.agent-keys

# ---- Sanity check at build time --------------------------------------------
# Chromium gets two checks: --headless --screenshot proves it renders, and the
# playwright-core launch proves @playwright/mcp's code path (explicit
# executablePath) works too. `chromium --version` alone would catch neither.
USER vscode
RUN set -eux; \
    erl -noshell -eval 'io:format("OTP ~s~n", [erlang:system_info(otp_release)]), halt().'; \
    erl -noshell -eval 'crypto:start(), ssl:start(), halt().'; \
    elixir --version; \
    mix hex.info; \
    protoc-gen-elixir --version; \
    rustc --version; cargo clippy --version; cargo fmt --version; \
    mise --version; \
    mise exec "protoc@${PROTOC_VERSION}" -- protoc --version; \
    mise exec "terraform@${TERRAFORM_VERSION}" -- terraform version; \
    node --version; npm --version; \
    jq --version; yq --version; gh --version; psql --version; \
    claude --version; \
    echo '<h1>ok</h1>' > /tmp/t.html; \
    chromium --headless --no-sandbox --disable-gpu \
        --screenshot=/tmp/t.png --window-size=200,100 file:///tmp/t.html; \
    test -s /tmp/t.png; \
    node -e "require('$(npm root -g)/@playwright/mcp/node_modules/playwright-core').chromium.launch({headless:true,executablePath:'/usr/bin/chromium',args:['--no-sandbox']}).then(b=>b.close())"; \
    rm -f /tmp/t.html /tmp/t.png

USER root

# The workspace is a bind mount from macOS, owned by a different uid than
# vscode: without this git refuses it ("dubious ownership").
RUN git config --system --add safe.directory '*'

# Fallback only — devcontainer.json's workspaceFolder overrides this.
WORKDIR /workspace
