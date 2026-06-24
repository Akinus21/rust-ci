FROM rust:1.85-slim

# 1. Install Docker-in-Docker support dependencies and Node.js for workflows
RUN apt-get update && apt-get install -y --no-install-recommends \
    nodejs \
    npm \
    curl \
    ca-certificates \
    git \
    jq \
    zip \
    && rm -rf /var/lib/apt/lists/*

# 2. Extract the official runner supervisor binary directly into your path
COPY --from=codeberg.org/forgejo/runner:6.0.1 /usr/local/bin/forgejo-runner /usr/local/bin/forgejo-runner

# 3. Verify all tools are loaded correctly during image compilation
RUN node --version && npm --version && cargo --version && forgejo-runner --version
