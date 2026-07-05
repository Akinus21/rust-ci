FROM rust:1.85-slim

# Install all dependencies needed for GTK4/Webkit browser projects (Iron)
# plus the standard CI toolchain
RUN apt-get update && apt-get install -y --no-install-recommends \
    nodejs npm curl ca-certificates git jq zip python3 \
    # GTK4 and Webkit6 dependencies
    cmake ninja-build \
    libgtk-4-dev \
    libadwaita-1-dev \
    libwebkitgtk-6.0-dev \
    libcairo2-dev \
    libpango1.0-dev \
    libgdk-pixbuf-2.0-dev \
    libsoup-3.0-dev \
    libjavascriptcoregtk-6.0-dev \
    libgbm-dev \
    libwayland-dev \
    libxkbcommon-dev \
    libssl-dev \
    libayatana-appindicator3-dev \
    libayatana-indicator3-dev \
    # Cross-compilation toolchains (for bottles job)
    gcc-aarch64-linux-gnu \
    libc6-dev-arm64-cross \
    # Podman + Buildah + rootless runtime deps
    podman \
    buildah \
    crun \
    fuse-overlayfs \
    uidmap \
    slirp4netns \
    && rm -rf /var/lib/apt/lists/*

# Install OpenCode via npm
RUN npm install -g opencode-ai

# OCX (opencode extension manager) + workspace plugin
RUN curl -fsSL https://ocx.kdco.dev/install.sh | sh
ENV PATH="/root/.local/bin:${PATH}"
RUN ocx init && \
    ocx registry add --name kdco https://registry.kdco.dev && \
    ocx add kdco/workspace

# Forgejo runner binary
COPY --from=code.forgejo.org/forgejo/runner:6.2.2 /bin/forgejo-runner /usr/local/bin/forgejo-runner

# OpenCode config pointing to your Ollama instance
RUN mkdir -p /root/.config/opencode
COPY opencode-config/opencode.json /root/.config/opencode/opencode.json

# ══════════════════════════════════════════════════════════════
# Container build tooling config — makes podman/buildah actually
# work inside a plain, non-systemd, nested container.
# ══════════════════════════════════════════════════════════════

# subuid/subgid delegation for rootless builds run as root
RUN printf 'root:100000:65536\n' > /etc/subuid && \
    printf 'root:100000:65536\n' > /etc/subgid

RUN mkdir -p /etc/containers

# Signature policy — required or every pull/build fails outright.
# Permissive by design: this is an internal CI build box, not a
# public-facing image consumer.
RUN printf '{"default":[{"type":"insecureAcceptAnything"}]}\n' \
    > /etc/containers/policy.json

# Registries — unqualified-search-registries is mandatory, or short
# image refs (e.g. "rust:1.85-slim" style FROM lines) fail to resolve.
RUN printf '%s\n' \
    'unqualified-search-registries = ["docker.io"]' \
    > /etc/containers/registries.conf && \
    printf '\n[registries.insecure]\nregistries = ["forge.akinus21.com"]\n' \
    >> /etc/containers/registries.conf

# Storage — overlay via fuse-overlayfs is dramatically faster than vfs
# and still safe/unprivileged, as long as the runner grants /dev/fuse
# (see note below — this is the one piece outside this Dockerfile).
# runroot/graphroot are set explicitly because podman's auto-detection
# doesn't work reliably inside a Buildah/BuildKit RUN sandbox.
RUN mkdir -p /var/lib/containers/storage/tmp && \
    printf '[storage]\ndriver = "overlay"\nrunroot = "/var/lib/containers/storage/tmp"\ngraphroot = "/var/lib/containers/storage"\n\n[storage.options]\nmount_program = "/usr/bin/fuse-overlayfs"\n' \
    > /etc/containers/storage.conf

# cgroups — no systemd/dbus exists in this container, so the default
# systemd cgroup manager silently hangs or errors. Force cgroupfs +
# crun, and log to file instead of the (nonexistent) journal.
RUN printf '[engine]\ncgroup_manager = "cgroupfs"\nevents_logger = "file"\nruntime = "crun"\n' \
    > /etc/containers/containers.conf

WORKDIR /data

RUN node --version && npm --version && cargo --version && \
    opencode --version && forgejo-runner --version && \
    ocx --version && podman --version && buildah --version
