# Isolated Antigravity Dev Container

Per-project Linux micro-VMs on Apple Silicon (via Apple's `container` CLI) for running **Antigravity CLI (`agy`)** with zero host filesystem mounts and loopback-only port forwarding.

## Why This Exists

AI coding agents need freedom to install packages, run shell commands, spin up dev servers, and drive headless browsers—but running them directly on your Mac exposes your personal files, credentials, SSH keys, and host environment.

This repo provides a minimal, auditable two-file setup (`Dockerfile` + `devbox`) that runs **Antigravity CLI (`agy`)** inside per-project Linux micro-VMs on Apple Silicon:

- **Hard isolation:** Each project gets its own VM and named volume with zero host filesystem mounts, no SSH/socket/env passthrough, and no `sudo`.
- **Ready to build:** Python/`uv`, Playwright + Chromium, hardened Node.js (`ignore-scripts=true`), Cloudflare tooling + skills, and GitHub CLI come pre-installed.
- **Low friction:** Sign in once (persisted in `agy-auth`), preview apps in your normal Mac browser over `127.0.0.1`, and move code explicitly via Git or `./devbox export`.

## Quickstart

Requires macOS on Apple Silicon with Apple's `container` CLI running (`container system start`).

```bash
# 1. Build the image once (or after editing Dockerfile)
./devbox build

# 2. Start an isolated container (default loopback ports: 8000, 5173, 8787)
./devbox up myapp

# 3. Sign in once (saved in the shared agy-auth volume)
./devbox login myapp
./devbox cf-login myapp   # optional: Cloudflare cf CLI auth
./devbox gh-login myapp   # optional: GitHub CLI auth

# 4. Launch Antigravity CLI inside /workspace
./devbox agy myapp
```

For another project, auth is already shared — just run `./devbox up other-app` and `./devbox agy other-app`.

## Commands

| Command | Description |
| --- | --- |
| `./devbox build [--no-cache]` | Build `agy-dev:latest` from `Dockerfile` (`--no-cache` for fresh security patches) |
| `./devbox up <project> [-p <port> ...] [--cpus N] [--memory SIZE]` | Create or start container (defaults: `4` CPUs, `4G` RAM, ports `8000`, `5173`, `8787`) |
| `./devbox login <project>` | Sign in to Antigravity CLI (`--no-browser`) |
| `./devbox cf-login <project>` | Sign in to Cloudflare `cf` CLI (`--no-browser`) |
| `./devbox gh-login <project>` | Sign in to GitHub CLI (`gh auth login`) |
| `./devbox agy <project> [args...]` | Launch Antigravity CLI in `/workspace` |
| `./devbox shell <project>` | Open a `bash` shell in `/workspace` |
| `./devbox stop <project>` | Stop the container (keeps volumes) |
| `./devbox rm <project> [--delete-volume]` | Remove container (`--delete-volume` removes `agy-ws-<project>`, never `agy-auth`) |
| `./devbox ls` | List `agy-*` containers and volumes |
| `./devbox export <project> <local-dest>` | Copy `/workspace` out to your Mac |

Custom port example: `./devbox up myapp -p 3000 -p 8080:8000 --cpus 6 --memory 8G` (all `-p` specs bind to `127.0.0.1` only).

## What's Inside

- **Agent:** `agy`, 25 [`cloudflare/skills`](https://github.com/cloudflare/skills) auto-linked into `~/.gemini/config/skills/`, starter `~/.gemini/config/GEMINI.md`.
- **Runtimes & Tools:** Python 3 (`python:3-slim`), `uv`/`uvx`, Playwright + Chromium (`/opt/ms-playwright`), Node.js LTS, Cloudflare `cf` 1.0, `wrangler`, `pywrangler`, GitHub CLI (`gh`), plus `git`, `curl`, `ripgrep`, `jq`, `nano`.
- **Storage:** `/workspace` uses a per-project volume (`agy-ws-<project>`); `/home/dev/.gemini` uses a shared auth volume (`agy-auth`).

## Usage Notes

- **Previewing web apps:** Bind dev servers to `0.0.0.0` (e.g. `uvicorn main:app --host 0.0.0.0 --port 8000`, `cf dev --host 0.0.0.0`, `wrangler dev --ip 0.0.0.0 --port 8787`) and open `http://localhost:<port>` on your Mac.
- **Cloudflare auth & MCP:** Use `./devbox cf-login <project>` or export `CLOUDFLARE_API_TOKEN`. Optional MCP plugin: `agy plugin install cloudflare@antigravity-plugins-partners` inside `./devbox shell <project>`.
- **Playwright:** `PLAYWRIGHT_BROWSERS_PATH=/opt/ms-playwright` is pre-set so `uv` environments reuse Chromium without re-downloading.
- **npm hardening:** `ignore-scripts=true` is set in `~/.npmrc` to block supply-chain install scripts by default; run `npm rebuild <pkg>` for trusted native packages if needed.
- **Moving code:** Use Git inside the container (sign in with `./devbox gh-login <project>` or export `GH_TOKEN`) or `./devbox export <project> <local-dest>`.
- **Isolation:** Runs as unprivileged `dev` (UID `1000`, no `sudo`) inside an Apple `Virtualization.framework` VM with zero host mounts, no SSH/socket/env passthrough, and `127.0.0.1`-only ports.
