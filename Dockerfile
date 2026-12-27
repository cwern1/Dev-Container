FROM python:3-slim

# Copy uv and uvx binaries from the official image
COPY --from=ghcr.io/astral-sh/uv:latest /uv /uvx /usr/local/bin/

# Copy Node.js LTS cleanly without overwriting Python in /usr/local
COPY --from=node:lts-slim /usr/local/bin/node /usr/local/bin/node
COPY --from=node:lts-slim /usr/local/lib/node_modules /usr/local/lib/node_modules
RUN ln -sf /usr/local/lib/node_modules/npm/bin/npm-cli.js /usr/local/bin/npm \
    && ln -sf /usr/local/lib/node_modules/npm/bin/npx-cli.js /usr/local/bin/npx

# Install minimal CLI tools (including libsecret-1-0 and workerd runtime libs)
RUN apt-get update && apt-get install -y --no-install-recommends \
        git \
        curl \
        ca-certificates \
        ripgrep \
        jq \
        nano \
        less \
        procps \
        libsecret-1-0 \
        libc++1 \
        libunwind8 \
    && rm -rf /var/lib/apt/lists/*

# Install GitHub CLI (gh) from the official apt repository
RUN mkdir -p -m 755 /etc/apt/keyrings \
    && curl -fsSL https://cli.github.com/packages/githubcli-archive-keyring.gpg -o /etc/apt/keyrings/githubcli-archive-keyring.gpg \
    && chmod go+r /etc/apt/keyrings/githubcli-archive-keyring.gpg \
    && echo "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/githubcli-archive-keyring.gpg] https://cli.github.com/packages stable main" \
        > /etc/apt/sources.list.d/github-cli.list \
    && apt-get update \
    && apt-get install -y --no-install-recommends gh \
    && rm -rf /var/lib/apt/lists/* \
    && gh --version

# Install Cloudflare official CLIs (cf 1.0 and wrangler)
RUN npm install --global cf@latest wrangler@latest \
    && npm cache clean --force

# Bake Cloudflare's official agent skills (auto-linked into ~/.gemini/config/skills by devbox)
RUN git clone --depth 1 https://github.com/cloudflare/skills.git /opt/cloudflare-skills \
    && rm -rf /opt/cloudflare-skills/.git \
    && chmod -R a+rX /opt/cloudflare-skills

# Pre-install Playwright + Chromium into a shared location readable by all users
ENV PLAYWRIGHT_BROWSERS_PATH=/opt/ms-playwright
RUN pip install --no-cache-dir playwright \
    && playwright install --with-deps chromium \
    && chmod -R a+rX /opt/ms-playwright \
    && rm -rf /var/lib/apt/lists/*

# Create unprivileged user 'dev' (UID/GID 1000) with no sudo access
RUN groupadd --gid 1000 dev \
    && useradd --uid 1000 --gid 1000 --create-home --home-dir /home/dev --shell /bin/bash dev \
    && mkdir -p /workspace /home/dev/.gemini/config-xdg/git \
    && chown -R dev:dev /workspace /home/dev

USER dev

ENV HOME=/home/dev
ENV PATH="/home/dev/.local/bin:${PATH}"
ENV HOST="0.0.0.0"
ENV WRANGLER_SEND_METRICS=false
ENV XDG_CONFIG_HOME=/home/dev/.gemini/config-xdg
ENV GIT_CONFIG_GLOBAL=/home/dev/.gemini/config-xdg/git/config

# Harden npm for 'dev': block dependency lifecycle scripts by default (override per-package with `npm rebuild <pkg>`)
RUN printf 'ignore-scripts=true\n' > /home/dev/.npmrc

# Install Antigravity CLI as 'dev' so it can self-update inside /home/dev/.local/bin
RUN curl -fsSL https://antigravity.google/cli/install.sh | bash \
    && test -x /home/dev/.local/bin/agy

# Install Cloudflare Python Workers CLI (pywrangler) via uv using Python 3.12
RUN uv tool install --python 3.12 workers-py \
    && test -x /home/dev/.local/bin/pywrangler

WORKDIR /workspace
CMD ["sleep", "infinity"]
