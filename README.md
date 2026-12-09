# devbox

OCI image for running coding agents and development work inside
[microsandbox](https://github.com/superradcompany/microsandbox) microVMs.

The image is described by a regular devcontainer definition in `.devcontainer/`
(a Dockerfile plus devcontainer features, including the ones from
[lentzi90/features](https://github.com/lentzi90/features)). `devcontainer build`
turns it into a plain OCI image, so everything the sandbox needs is baked in at
build time. Nothing relies on devcontainer runtime behaviour, which microsandbox
does not implement (`postCreateCommand`, `capAdd`, `mounts`, feature
entrypoints, `containerEnv` from metadata, ...).

## Contents

Go, Docker (docker-ce, compose, buildx), kind, kubectl, helm, tilt, clusterctl,
yamlfmt, gh, Copilot CLI and the OpenStack CLI, on top of
`mcr.microsoft.com/devcontainers/base:ubuntu`. The user is `dev` (uid 1000,
passwordless sudo, member of `docker`). Image metadata is ignored by microsandbox,
so always create the sandbox with `--user dev`.

Git identity is set system-wide. No SSH or GPG material is included, and none
should be mounted into the sandbox. Sign and push from the host.

## Skills and shell conveniences from dotfiles

If `dotfiles/` (https://github.com/lentzi90/dotfiles) is checked out as a
sibling project, `make goose` runs `PERSONA=sandbox ./setup.sh` from it
before starting the session. This links in agent skills
(`~/.agents/skills/`) and a couple of shell completions. If `dotfiles/`
isn't present, this step is skipped and nothing else changes.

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

## Docker inside the sandbox

dockerd is not started automatically. Run `start-dockerd` (shipped in the image)
from a sandbox script or shell. Docker needs a real ext4 filesystem for
`/var/lib/docker`; do not leave it on the sandbox's overlay root. Either use a
flat root disk or mount a disk volume, for example:

```sh
msb create devbox:local --pull never --user dev --name box --memory 8G --cpus 4 \
  --mount-named docker-data:/var/lib/docker:kind=disk,size=40G
msb exec box -- start-dockerd
msb exec box -- docker run --rm hello-world
```

