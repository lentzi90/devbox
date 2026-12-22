FROM mcr.microsoft.com/devcontainers/base:ubuntu

# --- Layer order: least to most frequently changing -------------------------
# All apt packages go in ONE early layer so the big TeX payload is only rebuilt
# when this list or the (digest-pinned) base image changes, never because a
# fast-moving tool (goose, kiro, ...) was bumped further down.
# Lean pandoc + LaTeX/beamer toolchain: deliberately omits texlive-fonts-extra,
# fonts-noto, luatex, science and mermaid/Chrome; add packages as needed.
RUN apt-get update \
    && apt-get install -y --no-install-recommends \
       pandoc make librsvg2-bin lmodern \
       texlive-latex-base texlive-latex-recommended texlive-fonts-recommended \
       texlive-latex-extra texlive-xetex \
       python3-venv bzip2 curl ca-certificates \
    && rm -rf /var/lib/apt/lists/*

# OpenStack CLI in a dedicated venv, exposed on PATH via a symlink so that it
# works in non-login, non-interactive shells too (e.g. `msb exec`).
# renovate: datasource=pypi depName=python-openstackclient
ARG OPENSTACKCLIENT_VERSION=7.4.0
RUN python3 -m venv /opt/openstack-venv \
    && /opt/openstack-venv/bin/pip install --no-cache-dir "python-openstackclient==${OPENSTACKCLIENT_VERSION}" \
    && ln -s /opt/openstack-venv/bin/openstack /usr/local/bin/openstack

# Rename the base image's `vscode` user to `dev` (keeps uid/gid 1000, which matches
# a typical host user so bind-mounted files have sensible ownership). Features
# below install per-user bits (docker group, etc.) for containerUser/remoteUser,
# which devcontainer.json sets to `dev`.
RUN groupmod -n dev vscode \
    && usermod -l dev -d /home/dev -m vscode \
    && rm -f /etc/sudoers.d/vscode \
    && echo 'dev ALL=(ALL) NOPASSWD:ALL' > /etc/sudoers.d/dev \
    && chmod 0440 /etc/sudoers.d/dev

# Pre-create ~/.local/{share,state} owned by dev. The sandbox mounts a volume at
# ~/.local/share, and without this the mount creates ~/.local as root, so tools
# (e.g. goose logging to ~/.local/state) can't create their directories.
RUN install -d -o dev -g dev /home/dev/.local /home/dev/.local/share /home/dev/.local/state

# Same for ~/.cache: the go-cache volume is mounted at ~/.cache/go, so without
# this ~/.cache is created as root and tools that write there (e.g. the Zed
# remote server fail. Also pre-create ~/.config, where agent-config is mounted.
RUN install -d -o dev -g dev /home/dev/.cache /home/dev/.cache/go /home/dev/.config

# Goose (native binary), pinned. Config is left to the sandbox (env/secrets).
# renovate: datasource=github-releases depName=aaif-goose/goose
ARG GOOSE_VERSION=v1.44.0
RUN curl -fsSL "https://github.com/aaif-goose/goose/releases/download/${GOOSE_VERSION}/download_cli.sh" \
       | GOOSE_BIN_DIR=/usr/local/bin GOOSE_VERSION="${GOOSE_VERSION}" CONFIGURE=false bash

# Kiro CLI (native binary, installed globally).
# renovate: datasource=custom.kiro depName=kiro-cli
ARG KIRO_VERSION=3.10.2
RUN curl -fsSL https://cli.kiro.dev/install -o /tmp/kiro-install.sh \
    && Q_INSTALL_GLOBAL=1 bash /tmp/kiro-install.sh --version "${KIRO_VERSION}" --no-modify-path --force \
    && rm -f /tmp/kiro-install.sh

# Git defaults. System-wide so they apply regardless of $HOME (the sandbox
# workspace is bind-mounted and owned by a different uid than in the image).
# No signing key is configured on purpose: signing happens on the host.
# GitHub SSH remotes are fetched over unauthenticated HTTPS (no SSH keys in the
# sandbox); pushInsteadOf keeps the push URL as SSH. Private repos won't fetch.
RUN git config --system user.name "Lennart Jern" \
    && git config --system user.email "lennart.jern@est.tech" \
    && git config --system safe.directory '*' \
    && git config --system --add url.https://github.com/.insteadOf git@github.com: \
    && git config --system --add url.https://github.com/.insteadOf ssh://git@github.com/ \
    && git config --system url.git@github.com:.pushInsteadOf git@github.com:

# Shell conveniences for interactive shells.
RUN printf '%s\n' \
      'source /usr/share/bash-completion/completions/git' \
      'alias k=kubectl' \
      'if command -v kubectl >/dev/null 2>&1; then source <(kubectl completion bash); complete -F __start_kubectl k; fi' \
      >> /etc/bash.bashrc

# microsandbox does not run the docker-in-docker feature's entrypoint, so ship a
# small helper that starts dockerd and waits for it. Run it as a sandbox script
# or from a shell. Docker's data root (/var/lib/docker) should be mounted from an
# ext4 disk (owned/named disk volume or a flat root disk), not the overlay root.
COPY start-dockerd.sh /usr/local/bin/start-dockerd
RUN chmod 0755 /usr/local/bin/start-dockerd
