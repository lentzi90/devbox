IMAGE ?= ghcr.io/lentzi90/devbox
TAG ?= local
# Name the image gets inside microsandbox's local store.
MSB_TAG ?= devbox:local

DEVCONTAINER ?= devcontainer

.PHONY: build
build: ## Build the OCI image from .devcontainer/ (needs docker + the devcontainer CLI)
	$(DEVCONTAINER) build --workspace-folder . --image-name $(IMAGE):$(TAG)

.PHONY: test
test: ## Smoke test the built image
	IMAGE=$(IMAGE) TAG=$(TAG) sh test/smoke.sh

.PHONY: load
load: ## Import the built image into microsandbox
	docker save $(IMAGE):$(TAG) | msb load --tag $(MSB_TAG)

.PHONY: lock
lock: ## Refresh .devcontainer/devcontainer-lock.json (pins feature digests)
	$(DEVCONTAINER) upgrade --workspace-folder .

# --- Sandbox -----------------------------------------------------------------
# GH_TOKEN: taken from the environment, else from the keyring (see
# dotfiles/functions/sbx.sh; store once with `secret-tool store --label='devbox
# GH_TOKEN' service devbox username gh-token`).
ifndef GH_TOKEN
GH_TOKEN := $(shell secret-tool lookup service devbox username gh-token 2>/dev/null)
endif
export GH_TOKEN
# GITHUB_COPILOT_TOKEN: the OAuth token goose stored in the keyring (`goose configure`).
ifndef GITHUB_COPILOT_TOKEN
GITHUB_COPILOT_TOKEN := $(shell secret-tool lookup service goose username secrets 2>/dev/null | jq -r '.GITHUB_COPILOT_TOKEN // empty' 2>/dev/null)
endif
export GITHUB_COPILOT_TOKEN
NAME ?= box
SANDBOX_IMAGE ?= ghcr.io/lentzi90/devbox:latest
PULL ?= always
NET_CONF ?=

AGENT_VOLUMES ?= agent-home agent-config go-cache

.PHONY: volumes
volumes: ## Create the named volumes the Sandboxfile expects, if missing
	@for v in $(AGENT_VOLUMES); do \
		msb volume ls | grep -q "^$$v " || msb volume create $$v; \
	done

.PHONY: sandbox
sandbox: volumes ## Create the sandbox (GH_TOKEN from env or keyring). Local image: SANDBOX_IMAGE=devbox:local PULL=never
	@test -n "$$GH_TOKEN" || { echo "GH_TOKEN not set and not in keyring (service devbox username gh-token)" >&2; exit 1; }
	@test -n "$$GITHUB_COPILOT_TOKEN" || { echo "GITHUB_COPILOT_TOKEN not set and not in keyring: run 'goose configure' (GitHub Copilot) on the host" >&2; exit 1; }
	msb create $(SANDBOX_IMAGE) --file Sandboxfile --name $(NAME) --pull $(PULL) \
		$(if $(NET_CONF),--net-conf $(NET_CONF)) \
		--mount-dir $(abspath ..):/workspace \
		--mount-dir $(abspath .):/workspace/devbox:ro \
		--mount-named docker-data:/var/lib/docker:kind=disk,size=40G

.PHONY: dockerd
dockerd: ## Start dockerd inside the sandbox
	msb exec $(NAME) -- start-dockerd

.PHONY: dotfiles
dotfiles: ## Apply the dotfiles "sandbox" persona inside the sandbox, if /workspace/dotfiles exists
	msb exec $(NAME) -- sh -c '[ -d /workspace/dotfiles ] && (cd /workspace/dotfiles && PERSONA=sandbox ./setup.sh) || echo "no /workspace/dotfiles mounted, skipping"'

.PHONY: goose
goose: dockerd dotfiles ## Open a goose session in /workspace
	msb exec -t $(NAME) -- sh -c 'cd /workspace && exec goose session'

.PHONY: shell
shell: dockerd dotfiles ## Open a bash shell in /workspace
	msb exec -t $(NAME) -- sh -c 'cd /workspace && exec bash -l'

.PHONY: sandbox-rm
sandbox-rm: ## Remove the sandbox (keeps the named volumes)
	msb rm -f $(NAME)

.PHONY: all
all: build test load ## build + test + load into microsandbox

.PHONY: help
help:
	@grep -E '^[a-z-]+:.*##' $(MAKEFILE_LIST) | sed 's/:.*## /\t/'
