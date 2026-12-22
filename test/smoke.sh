#!/bin/sh
# Smoke test: verify the tools are present in the built image.
# Usage: test/smoke.sh [image]
set -eu

IMAGE="${1:-${IMAGE:-ghcr.io/lentzi90/devbox}:${TAG:-local}}"

# Runs in a non-login, non-interactive shell on purpose: that is how `msb exec`
# and agents invoke commands, so PATH must be correct without profile files.
docker run --rm --user dev --entrypoint sh "$IMAGE" -ec '
  set -x
  test "$(id -un)" = dev
  test "$(id -u)" = 1000
  sudo -n true
  id -nG | grep -qw docker
  test "$HOME" = /home/dev
  go version
  docker --version
  docker compose version
  docker buildx version
  kind version
  kubectl version --client
  helm version --short
  tilt version
  clusterctl version -o short
  yamlfmt -version
  gh --version
  copilot --version
  goose --version
  kiro-cli --version
  openstack --version
  pandoc --version
  xelatex --version
  kpsewhich beamer.cls
  test -x /usr/local/bin/start-dockerd
  test "$(git config --system user.email)" = "lennart.jern@est.tech"
  test "$(git ls-remote --get-url git@github.com:o/r.git)" = "https://github.com/o/r.git"
'
echo "smoke test passed for $IMAGE"
