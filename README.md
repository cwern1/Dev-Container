# Isolated Antigravity Web Dev Container

A minimal, auditable setup for developing web apps with **Antigravity CLI (`agy`)** inside per-project Linux micro-VMs on Apple Silicon — keeping your macOS host completely partitioned and untouched.

## Why This Exists

When an AI coding agent builds and tests web apps, it needs freedom to install packages, run dev servers, spin up headless browsers, and execute shell commands. Doing that directly on your laptop mixes project dependencies with your OS and exposes your personal files, credentials, and SSH keys.

This setup solves that with three files:

- Every project gets its **own isolated Linux micro-VM** via Apple's native `container` CLI (`Virtualization.framework`).
- **Zero host folders are mounted** into the container — code lives on named container volumes and moves in/out explicitly via Git or `./devbox export`.
- You keep using your **normal macOS browser** to watch and test running web apps over loopback-only (`127.0.0.1`) port forwarding.
- Antigravity CLI, Python + `uv`, Playwright + Chromium, Node.js LTS, and Cloudflare tooling come pre-installed so agents can start building right away.

## How It Works

```text
┌────────────────────────────────── macOS Host ──────────────────────────────────┐
│                                                                                │
│   Terminal (./devbox agy myapp)          Browser (http://localhost:8000)       │
│              │                                         │                       │
│              │  exec (no host env/SSH)                 │  127.0.0.1 only       │
└──────────────┼─────────────────────────────────────────┼───────────────────────┘
               │   Apple Virtualization.framework VM     │  (8000, 5173, 8787)
               │   Zero host bind mounts / No sockets    │
┌──────────────▼─────────────────────────────────────────▼───────────────────────┐
│  Container: agy-<project>  (user: dev, UID 1000, no sudo)                      │
│                                                                                │
│   • Antigravity CLI (agy) + 25 Cloudflare skills + starter GEMINI.md           │
│   • Python 3 (latest) + uv + Playwright / Chromium (/opt/ms-playwright)        │
│   • Node.js LTS + Cloudflare cf 1.0, wrangler, pywrangler + workerd libs       │
│                                                                                │
│   ┌───────────────────────────────┐    ┌───────────────────────────────────┐   │
│   │  /workspace                   │    │  /home/dev/.gemini                │   │
│   │  Volume: agy-ws-<project>     │    │  Shared volume: agy-auth          │   │
│   │  (isolated per project)       │    │  (agy + cf/wrangler auth & skills)│   │
│   └───────────────────────────────┘    └───────────────────────────────────┘   │
└────────────────────────────────────────────────────────────────────────────────┘
```

Because `agy-auth` is shared across containers while `agy-ws-<project>` is unique to each project, you only sign in once — and each app still gets its own clean VM and filesystem.

## What's Included in the Container

| Area | Included |
| --- | --- |
| **Agent** | Antigravity CLI (`agy`), 25 official [`cloudflare/skills`](https://github.com/cloudflare/skills) auto-linked into `~/.gemini/config/skills/`, starter `~/.gemini/config/GEMINI.md` |
| **Python & Browser Testing** | Latest Python 3 (`python:3-slim`), `uv` / `uvx`, Playwright + Chromium (shared in `/opt/ms-playwright` so `uv` envs reuse it without re-downloading) |
| **Cloudflare & JS** | Node.js LTS (`node`, `npm`, `npx`), Cloudflare `cf` 1.0 CLI, `wrangler`, `pywrangler` (`workers-py` via `uv` on Python 3.12), `workerd` ARM64 runtime libs (`libc++1`, `libunwind8`) |
| **Core CLI Tools** | `git`, `curl`, `ca-certificates`, `ripgrep`, `jq`, `nano`, `less`, `procps`, `libsecret-1-0` |

Defaults baked into the image: `HOST=0.0.0.0`, `WRANGLER_SEND_METRICS=false`, `PLAYWRIGHT_BROWSERS_PATH=/opt/ms-playwright`, `XDG_CONFIG_HOME=/home/dev/.gemini/config-xdg`.

## Quickstart

### Prerequisites

- macOS on Apple Silicon with Apple's `container` CLI installed (`container --version`)
- Container system services running:
  ```bash
  container system start
  ```

### First Project

```bash
# 1. Build the base image once (or after editing Dockerfile)
./devbox build

# 2. Create and start an isolated container for your app
#    Default loopback forwards: 8000, 5173, 8787
./devbox up myapp

# 3. Sign in to Antigravity CLI once (saved in the shared agy-auth volume)
#    Open the printed URL on your Mac and paste the auth code back
./devbox login myapp

# 4. (Optional) Sign in to Cloudflare cf CLI once (also saved in agy-auth)
./devbox cf-login myapp

# 5. Launch Antigravity CLI inside /workspace
./devbox agy myapp
```

### Starting Another Project

The image and `agy-auth` sign-in are already in place, so spinning up a second completely isolated app is one command:

```bash
./devbox up second-app -p 3000 -p 8080:8000
./devbox agy second-app
```

## Day-to-Day Workflows

### Previewing Web Apps in Your Mac Browser

Ports are forwarded strictly on macOS loopback (`127.0.0.1`). Once a server is running inside the container, open it on your Mac at `http://localhost:8000`, `http://localhost:5173`, or `http://localhost:8787`.

Bind dev servers to **`0.0.0.0`** (not `127.0.0.1`) inside the container so forwarded requests from macOS can reach them:

```bash
# FastAPI / uvicorn
uv run uvicorn main:app --host 0.0.0.0 --port 8000

# Simple static server
python3 -m http.server 8000 --bind 0.0.0.0

# Cloudflare Workers local dev
cf dev --host 0.0.0.0
# or Wrangler / Python Workers
wrangler dev --ip 0.0.0.0 --port 8787
```

The starter `~/.gemini/config/GEMINI.md` also reminds agents inside the container to do this automatically.

### Building with Cloudflare

Agents inside the container are ready to build, preview, and deploy Cloudflare apps immediately:

- **Tools ready out of the box:** `cf` 1.0 (recommended default), `wrangler`, and `pywrangler` for Python Workers.
- **Agent skills pre-loaded:** `./devbox up` symlinks all 25 official Cloudflare skills from `/opt/cloudflare-skills/skills/` into `~/.gemini/config/skills/` without overwriting any non-symlink skill directories you add yourself.
- **Two auth options:**
  - Interactive sign-in (persisted in `agy-auth` via `XDG_CONFIG_HOME=/home/dev/.gemini/config-xdg`): `./devbox cf-login myapp`
  - Unattended token auth: export `CLOUDFLARE_API_TOKEN` inside the container shell.
- **Optional Cloudflare MCP server:** After signing in via `./devbox login myapp`, you can add the official partner plugin inside the container:
  ```bash
  ./devbox shell myapp
  agy plugin install cloudflare@antigravity-plugins-partners
  ```
- **No telemetry hangs:** `WRANGLER_SEND_METRICS=false` stops Wrangler from prompting in headless/agent sessions.

### Agent Browser Testing with Playwright

Playwright and Chromium dependencies live in `/opt/ms-playwright`, readable by `dev`. Any `uv` project can reuse the pre-installed browser without downloading another copy of Chromium:

```bash
uv add playwright
uv run python -c "from playwright.sync_api import sync_playwright; print('ok')"
```

### Moving Code In and Out

Because no host directory is mounted into the container, transfers are always explicit:

- **Recommended:** Use a Git remote configured inside the container (`git clone`, `git push`, `git pull`).
- **One-off export to macOS:**
  ```bash
  ./devbox export myapp ./myapp-copy
  ```

## Command Reference

| Command | Description |
| --- | --- |
| `./devbox build` | Build the `agy-dev:latest` image from `Dockerfile` |
| `./devbox up <project> [-p <port> ...] [--cpus N] [--memory SIZE]` | Create or start the container for `<project>` (defaults: `4` CPUs, `4G` RAM, ports `8000`, `5173`, `8787`) |
| `./devbox login <project>` | Sign in to Antigravity CLI (`agy login --no-browser`) |
| `./devbox cf-login <project>` | Sign in to Cloudflare `cf` CLI (`cf auth login --no-browser`) |
| `./devbox agy <project> [args...]` | Launch Antigravity CLI inside `/workspace` |
| `./devbox shell <project>` | Open an interactive `bash` shell inside `/workspace` |
| `./devbox stop <project>` | Stop the container (preserves both volumes) |
| `./devbox rm <project> [--delete-volume]` | Remove the container; pass `--delete-volume` to also delete `agy-ws-<project>` (`agy-auth` is never deleted) |
| `./devbox ls` | List `agy-*` containers and volumes |
| `./devbox export <project> <local-dest>` | Explicitly copy `/workspace` out to your Mac via `container cp` |
| `./devbox help` | Show CLI usage summary |

### Custom Port & Resource Examples

```bash
# Map host port 3000 -> container port 3000, and host 8080 -> container 8000
./devbox up myapp -p 3000 -p 8080:8000

# Give a heavier app more resources
./devbox up myapp --cpus 6 --memory 8G
```

All `-p` specs are automatically prefixed with `127.0.0.1:` (rejecting non-loopback host bindings).

## Security & Isolation Model

What an agent running inside `agy-<project>` **can** do:
- Read/write freely inside `/workspace` (`agy-ws-<project>`) and install packages inside the container.
- Use shared container auth (`agy-auth`) to talk to Antigravity and (if you ran `cf-login`) Cloudflare.
- Start web servers and run headless Chromium tests inside the container's Linux micro-VM.

What it **cannot** do:
- **Access or modify your macOS filesystem** — zero host bind mounts are ever attached.
- **Steal host credentials or sockets** — no `--ssh`, no `--publish-socket`, and no host environment variable passthrough.
- **Escape via root or extra privileges** — runs as unprivileged `dev` (UID/GID `1000`) with no `sudo`, no `--cap-add`, and no `--virtualization`.
- **Expose dev servers to your LAN** — every published port is strictly bound to `127.0.0.1` on the Mac.

One-time volume ownership setup runs inside a short-lived `chown 1000:1000 /mnt` container when a volume is first created, so the dev container itself never starts as root.

## Repository Layout

- [`Dockerfile`](Dockerfile) — defines the `agy-dev:latest` Linux ARM64 image (Python, `uv`, Playwright, Node.js LTS, Cloudflare CLIs/skills, `agy`, non-root `dev` user).
- [`devbox`](devbox) — thin bash wrapper around Apple's `container` CLI enforcing isolation defaults, volume creation, skill linking, and loopback port forwarding.
- [`README.md`](README.md) — this guide.
