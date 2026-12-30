# hrmano agent dev container — run it for hrmano_product, or build it locally.
#
# The image is built and pushed by .github/workflows/publish.yml. Set
# DOCKERHUB_USER to the Docker Hub account it publishes to, here or on the
# command line, and `make up` uses that image. Unset, everything uses a
# locally built image (`make build`).
DOCKERHUB_USER ?= alexandreroba
IMAGE    ?= $(if $(DOCKERHUB_USER),docker.io/$(DOCKERHUB_USER)/hrmano-agent-devcontainer,hrmano/agent-devcontainer)
TAG      ?= latest
PLATFORM ?= linux/$(shell uname -m | sed -e 's/x86_64/amd64/' -e 's/aarch64/arm64/')

# The repo the agent works on, and the devcontainer config used for it.
PRODUCT  ?= $(abspath $(CURDIR)/../hrmano_product)
CONFIG   ?= $(CURDIR)/product/devcontainer.json

# The agent's git identity, mounted read-only into the container.
AGENT_GITCONFIG ?= $(CURDIR)/product/agent.gitconfig

# Feature worktrees (make feature NAME=...), one dev container each.
FEATURES ?= $(abspath $(CURDIR)/../hrmano_features)
export HRMANO_PRODUCT  := $(PRODUCT)
export HRMANO_FEATURES := $(FEATURES)
FEATURE_CMD = $(CURDIR)/scripts/host/hrmano-feature
SKILLS_DIR ?= $(HOME)/.claude/skills
BIN_DIR    ?= $(HOME)/.local/bin
SKILLS      = devcontainer-create-json devcontainer-list devcontainer-remove

# Read by product/devcontainer.json (${localEnv:...}).
export HRMANO_AGENT_IMAGE := $(IMAGE):$(TAG)
export HRMANO_AGENT_GITCONFIG := $(AGENT_GITCONFIG)

# Dev Containers CLI; set DEVCONTAINER=devcontainer to use an installed one.
DEVCONTAINER ?= npx -y @devcontainers/cli@0.93.0
DC_ARGS       = --workspace-folder "$(PRODUCT)" --config "$(CONFIG)"

# GITHUB_TOKEN (optional) raises the GitHub API rate limit for mise downloads.
comma  := ,
SECRET := $(if $(GITHUB_TOKEN),--secret id=github_token$(comma)env=GITHUB_TOKEN,)

.PHONY: help pull update up enter claude down build shell feature features feature-rm install install-skill

help:
	@echo "image:   $(HRMANO_AGENT_IMAGE)"
	@echo "product: $(PRODUCT)"
	@echo
	@echo "make up       start the dev container (pulls the image the first time)"
	@echo "make claude   Claude Code in the container"
	@echo "make enter    zsh in the container"
	@echo "make update   pull the latest image and recreate the container"
	@echo "make down     remove the container (volumes are kept)"
	@echo "make pull     pull the image only"
	@echo "make build    build the image locally instead (same name and tag)"
	@echo "make shell    throwaway shell in the image"
	@echo
	@echo "make feature NAME=x      worktree ../hrmano_features/x (branch feature/x) + its devcontainer.json"
	@echo "make features            feature worktrees and their containers"
	@echo "make feature-rm NAME=x   remove a feature's container, volumes and worktree (keeps the branch)"
	@echo "make install             install the /devcontainer-* skills and hrmano-feature in ~/.local/bin"

## Pull the published image.
pull:
	@test -n "$(DOCKERHUB_USER)" || { echo "DOCKERHUB_USER is not set: nothing to pull (use make build)" >&2; exit 1; }
	docker pull --platform $(PLATFORM) $(HRMANO_AGENT_IMAGE)

## Start the dev container for $(PRODUCT): creates it on first run, then reuses it.
## The image is pulled if it isn't local yet; `make update` gets a newer one.
up:
	@test -d "$(PRODUCT)" || { echo "PRODUCT not found: $(PRODUCT)" >&2; exit 1; }
	@test -f "$(AGENT_GITCONFIG)" || { echo "AGENT_GITCONFIG not found: $(AGENT_GITCONFIG)" >&2; exit 1; }
	$(DEVCONTAINER) up $(DC_ARGS)

## Pull the latest image, then recreate the container from it.
update: pull down up

## Open zsh in the running dev container, in the product folder.
enter:
	$(DEVCONTAINER) exec $(DC_ARGS) zsh

## Start Claude Code in the running dev container.
claude:
	$(DEVCONTAINER) exec $(DC_ARGS) claude

## Stop and remove the dev container (volumes, and so builds and deps, are kept).
down:
	@ids=$$(docker ps -aq --filter "label=devcontainer.local_folder=$(PRODUCT)"); \
	if [ -n "$$ids" ]; then docker rm -f $$ids; else echo "no dev container for $(PRODUCT)"; fi

## Build for this machine's architecture and load into the local Docker,
## under the same name and tag `make up` uses (until the next `make pull`).
build:
	docker buildx build --platform $(PLATFORM) $(SECRET) -t $(HRMANO_AGENT_IMAGE) --load .

## Open a throwaway shell in the image (no workspace, no mounts).
shell:
	docker run --rm -it $(HRMANO_AGENT_IMAGE) zsh

## Create a feature worktree with its own devcontainer.json (open it in Zed).
feature:
	@test -n "$(NAME)" || { echo "usage: make feature NAME=<feature-name>" >&2; exit 1; }
	@$(FEATURE_CMD) create "$(NAME)"

## List feature worktrees and the state of their containers.
features:
	@$(FEATURE_CMD) list

## Remove a feature's container, volumes and worktree. FORCE=1 skips the
## uncommitted/unpushed checks.
feature-rm:
	@test -n "$(NAME)" || { echo "usage: make feature-rm NAME=<feature-name>" >&2; exit 1; }
	@$(FEATURE_CMD) rm "$(NAME)"

## Install the /devcontainer-create-json, /devcontainer-list and
## /devcontainer-remove skills for Claude Code on this Mac, pointing at this
## checkout, and link hrmano-feature into $(BIN_DIR).
install:
	@for s in $(SKILLS); do \
	  mkdir -p "$(SKILLS_DIR)/$$s"; \
	  sed 's|@HRMANO_DEVCONTAINER@|$(CURDIR)|g' "skills/$$s/SKILL.md" > "$(SKILLS_DIR)/$$s/SKILL.md"; \
	  echo "installed $(SKILLS_DIR)/$$s/SKILL.md"; \
	done
	@mkdir -p "$(BIN_DIR)"
	@ln -sfn "$(FEATURE_CMD)" "$(BIN_DIR)/hrmano-feature"
	@echo "linked $(BIN_DIR)/hrmano-feature -> $(FEATURE_CMD)"

## Old name of `make install`.
install-skill: install
