#!/bin/bash
# Start dockerd in the background (idempotent) and wait until it answers.
set -eu

TIMEOUT="${START_DOCKERD_TIMEOUT:-60}"
LOG="${START_DOCKERD_LOG:-/tmp/dockerd.log}"

if [ "$(id -u)" -eq 0 ]; then
  SUDO=""
else
  SUDO="sudo"
fi

if $SUDO docker info >/dev/null 2>&1; then
  exit 0
fi

# nohup + setsid so dockerd survives the exec session that started it.
$SUDO sh -c "nohup setsid dockerd >'$LOG' 2>&1 &"

i=0
until $SUDO docker info >/dev/null 2>&1; do
  i=$((i + 1))
  if [ "$i" -ge "$TIMEOUT" ]; then
    echo "dockerd did not become ready within ${TIMEOUT}s; log follows:" >&2
    cat "$LOG" >&2 || true
    exit 1
  fi
  sleep 1
done
