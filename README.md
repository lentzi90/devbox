# devbox

OCI image for running coding agents and development work inside
[microsandbox](https://github.com/superradcompany/microsandbox) microVMs.

## Quick start

Needs `msb` and a `GH_TOKEN` (fine-grained PAT, Copilot Requests only). It is
read from the environment, or else from the keyring; store it once with:

```sh
secret-tool store --label='devbox GH_TOKEN' service devbox username gh-token
```

```sh
make sandbox   # create the sandbox (pulls ghcr.io/lentzi90/devbox:latest)
make goose     # start dockerd, apply dotfiles (if present), open a goose session in /workspace
```

`make sandbox` uses `Sandboxfile`, which mounts the whole workspace (this repo's
parent directory) read-write at `/workspace`.

```sh
make sandbox-rm   # tear down the sandbox (named volumes are kept)
```

Local image instead of the published one: `make build load`, then
`make sandbox SANDBOX_IMAGE=devbox:local PULL=never`.

Stricter egress policy: `make sandbox NET_CONF=net-strict.yaml`.

## Contents

Go, Docker (docker-ce, compose, buildx), kind, kubectl, helm, tilt, clusterctl,
yamlfmt, gh, Copilot CLI, goose and the OpenStack CLI, on top of
`mcr.microsoft.com/devcontainers/base:ubuntu`. The user is `dev` (uid 1000,
passwordless sudo, member of `docker`).

Git identity is set system-wide. No SSH or GPG material is included, and none
should be mounted into the sandbox. Sign and push from the host.

GitHub SSH remotes (`git@github.com:`, `ssh://git@github.com/`) are rewritten to
unauthenticated HTTPS for fetch/pull via the system gitconfig, so public repos
work without keys. Push URLs stay SSH (`pushInsteadOf`). Private repos can't be
fetched in the sandbox; pull them on the host.

If `dotfiles/` (https://github.com/lentzi90/dotfiles) is checked out as a
sibling project, `make goose` applies its `sandbox` persona
(`PERSONA=sandbox ./setup.sh`), linking in agent skills and a couple of shell
completions. Skipped if `dotfiles/` isn't present.

dockerd is not started automatically (`make goose` does this via
`make dockerd`); run `start-dockerd` directly if you need it without `goose`.
Docker needs a real ext4 filesystem for `/var/lib/docker`, which
`Sandboxfile`/`make sandbox` provides as a named disk volume — don't leave it
on the sandbox's overlay root.

## Build

Requires docker and the [devcontainer CLI](https://github.com/devcontainers/cli).

```sh
make build   # devcontainer build -> ghcr.io/lentzi90/devbox:local
make test    # smoke test (test/smoke.sh)
make load    # docker save | msb load --tag devbox:local
```

`make lock` writes `.devcontainer/devcontainer-lock.json`, pinning feature
digests. Commit it once generated.

CI (`.github/workflows/build.yaml`) builds and smoke-tests on every PR and pushes
`ghcr.io/lentzi90/devbox:{latest,<sha>}` from `main`, plus a weekly rebuild.
The image is amd64 only for now.

## Agent credentials

Real secrets never enter the VM: msb swaps placeholders for the real values on
the host, only for the allowed hosts.

| Agent | Secret | Host source |
|-------|--------|-------------|
| goose (GitHub Copilot) | `GITHUB_COPILOT_TOKEN` | keyring, written by `goose configure` |
| Copilot CLI / gh | `GH_TOKEN` | keyring `service devbox username gh-token` |

State lives on the persistent volumes: goose logs/history under
`XDG_STATE_HOME=~/.local/share/state`, Copilot under `COPILOT_HOME=~/.config/copilot`.

Go's build/module cache (`GOCACHE`/`GOMODCACHE`/`GOPATH`) lives on its own
`go-cache` volume under `~/.cache/go`, not the sandbox's small overlay
rootfs -- a single `go build`/`go vet` on a dependency-heavy module (e.g.
Cluster API or k8s.io/*) can otherwise exhaust the rootfs's few free GB. This
also means the cache persists across `make sandbox-rm` + `make sandbox`.
