# tmuxsvc

A lightweight service manager that uses tmux sessions as containers for long-running processes.

## Overview

tmuxsvc provides a simple, declarative way to manage services using tmux sessions. Each service runs in its own tmux session with automatic restart, health checking, and lifecycle management.

## Installation

```bash
./install.sh --prefix /usr/local
```

This installs binaries to `/usr/local/bin` and creates systemd/launchd service files for the watchdog.

## Configuration

Services are defined as `.env` files in `$SVC_CONFIG_DIR` (default: `~/.config/svc/services.d`).

### Service Definition Schema

Each service file (`<name>.env`) supports these variables:

**Required:**
- `CMD` — Command to execute (e.g., `CMD="node server.js"`)

**Optional:**
- `HEALTH` — Health check configuration (default: session-based)
  - `port:<number>` — TCP port check (e.g., `HEALTH="port:8080"`)
  - `http://...` or `https://...` — HTTP endpoint check (e.g., `HEALTH="http://localhost:8080/health"`)
  - `proc:<pattern>` — Process pattern match (e.g., `HEALTH="proc:node server.js"`)
- `PRIORITY` — Startup order (lower = earlier, default: 50)
- `DIR` — Working directory (default: `$HOME`)
- `LOG` — Log file path (default: `$SVC_LOG_DIR/<name>.log`)
- `HEALTH_TIMEOUT` — Health check timeout in seconds (default: 3)
- `HEALTH_INITIAL_DELAY` — Delay before first health check (default: 0)
- `HEALTH_RETRIES` — Number of health check retries (default: 30)
- `RESTART_BACKOFF` — Seconds to wait before restart (default: 2)
- `MAX_FAST_CRASHES` — Consecutive fast crashes before giving up (default: 5)

### Environment Variables

**Global paths:**
- `SVC_CONFIG_DIR` — Service definitions directory (default: `~/.config/svc/services.d`)
- `SVC_LOG_DIR` — Log directory (default: `~/.local/var/log/svc`)
- `SVC_RUN_DIR` — Runtime state directory (default: `~/.local/var/run/svc`)
- `SVC_GLOBAL_ENV` — Global environment file sourced before each service (default: `~/.config/svc/env`)

**Runtime:**
- `SVC_TMUX_SOCKET` — tmux socket name for isolation (default: empty, uses default tmux server)

### Example Service Definition

```bash
# ~/.config/svc/services.d/webapp.env
CMD="node server.js"
HEALTH="http://localhost:3000/health"
PRIORITY=10
DIR="/opt/webapp"
HEALTH_RETRIES=20
```

## Usage

```bash
# Start a service
svc start webapp

# Stop a service
svc stop webapp

# Restart a service
svc restart webapp

# Check status
svc status webapp
svc status all

# View logs
svc logs webapp

# Attach to tmux session
svc attach webapp

# List all services (sorted by PRIORITY)
svc list

# Health check
svc health webapp

# Render systemd/launchd plists
svc render

# Validate configuration
svc doctor
```

## Architecture

- **svc** — Main CLI for orchestration and queries
- **svc-run** — Supervisor that runs inside tmux sessions (handles restart logic)
- **svc-watchdog** — Periodic health checker (runs via systemd/launchd)
- **svc-background** — Detaches operations from current process tree

Services are registered purely by directory listing — no hardcoded service names anywhere.

## Migration

To migrate from the old schema:

```bash
./migrate.sh ~/.config/local-services/services.d /tmp/migrated
```

This converts old-style definitions to the new schema. The migration is read-only on the input directory.

## Testing

```bash
# Unit tests
bats test/unit

# Integration tests
bats test/integration

# End-to-end tests
bats test/e2e
```

All tests use isolated tmux sockets and temporary directories — no contact with live environment.

## License

MIT
