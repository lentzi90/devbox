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

.PHONY: all
all: build test load ## build + test + load into microsandbox

.PHONY: help
help:
	@grep -E '^[a-z-]+:.*##' $(MAKEFILE_LIST) | sed 's/:.*## /\t/'
