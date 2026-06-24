FROM rust:1.85-slim

# Docker-in-Docker support (base has docker CLI + socket)
# Node.js for actions/checkout@v4 (JS action runner)
RUN apt-get update && apt-get install -y --no-install-recommends \
    nodejs \
    npm \
    curl \
    ca-certificates \
    git \
    jq \
    zip \
    && rm -rf /var/lib/apt/lists/*

# Verify
RUN node --version && npm --version && cargo --version