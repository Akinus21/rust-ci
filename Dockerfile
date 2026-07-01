FROM rust:1.85-slim

# ── Base toolchain ───────────────────────────────────────────
RUN apt-get update && apt-get install -y --no-install-recommends \
    nodejs npm curl ca-certificates git jq zip python3 \
    # podman + runtime deps
    podman fuse-overlayfs uidmap slirp4netns \
    && rm -rf /var/lib/apt/lists/*

# ── Podman: configure for rootless use inside the container ──
# storage.conf: use vfs driver (most compatible in unprivileged envs)
RUN mkdir -p /etc/containers && \
    printf '[storage]\ndriver = "vfs"\n' > /etc/containers/storage.conf

# ── OpenCode via npm ─────────────────────────────────────────
RUN npm install -g opencode-ai

# ── OCX (opencode extension manager) ────────────────────────
RUN curl -fsSL https://ocx.kdco.dev/install.sh | sh
ENV PATH="/root/.local/bin:${PATH}"

# ── OCX: init + add kdco registry + install workspace plugin ─
RUN ocx init && \
    ocx registry add kdco https://registry.kdco.dev && \
    ocx add kdco/workspace

# ── Forgejo runner binary ────────────────────────────────────
COPY --from=code.forgejo.org/forgejo/runner:6.2.2 /bin/forgejo-runner /usr/local/bin/forgejo-runner

# ── OpenCode config pointing to your Ollama instance ────────
RUN mkdir -p /root/.config/opencode
COPY opencode-config/config.json /root/.config/opencode/config.json

WORKDIR /data

# ── Smoke test ───────────────────────────────────────────────
RUN node --version && npm --version && cargo --version && \
    opencode --version && forgejo-runner --version && \
    podman --version && ocx --version