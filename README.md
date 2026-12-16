<h1 align="center">hermes-vps-agent</h1>

<p align="center">
  <strong>An operations agent for a single Linux VPS: host triage, web app deploys, and incident memory</strong>
</p>

<p align="center">
  A Hermes profile distribution that watches the machine, manages the web apps running
  on it, and remembers past incidents so the same problem is never diagnosed twice.
  Installs with one command, updates with one command, and never carries anyone's
  memory, sessions, or credentials.
</p>

<p align="center">
  <img src="https://img.shields.io/badge/License-MIT-2E7D32?style=flat-square" alt="MIT License" />
  <img src="https://img.shields.io/badge/Skills-6-1565C0?style=flat-square" alt="6 skills" />
  <img src="https://img.shields.io/badge/Platform-Linux%20VPS-455A64?style=flat-square" alt="Linux VPS" />
  <img src="https://img.shields.io/badge/Watchdogs-Zero%20Token-6A1B9A?style=flat-square" alt="Zero token watchdogs" />
  <img src="https://img.shields.io/badge/Format-Hermes%20Profile-C62828?style=flat-square" alt="Hermes profile distribution" />
</p>

<p align="center">
  <a href="#installation"><strong>Install</strong></a>
  &nbsp;&middot;&nbsp;
  <a href="#whats-inside"><strong>Skills</strong></a>
  &nbsp;&middot;&nbsp;
  <a href="#zero-token-watchdogs"><strong>Watchdogs</strong></a>
  &nbsp;&middot;&nbsp;
  <a href="#operating-rules"><strong>Rules</strong></a>
  &nbsp;&middot;&nbsp;
  <a href="#license"><strong>License</strong></a>
</p>

## Table of Contents

- [What's Inside](#whats-inside)
- [Installation](#installation)
- [Zero Token Watchdogs](#zero-token-watchdogs)
- [Operating Rules](#operating-rules)
- [Repository Layout](#repository-layout)
- [Requirements](#requirements)
- [License](#license)

## What's Inside

Two bundles plus four point skills. The bundles are the entry points; the point
skills are used by both.

### Bundle A: `vps-host-ops` (host and infrastructure layer)

One entry point for machine operations: triage SOP plus a read-only health check.

| File | Purpose |
|---|---|
| `scripts/hostcheck.sh` | Host snapshot. `--alert` prints only threshold violations, which is what the zero-token cron uses |
| `references/systemd-and-logs.md` | Failed services, crash loops, user units and linger |
| `references/disk-memory-triage.md` | Full disk or inodes, OOM kills, high load, iowait |

### Bundle B: `web-app-ops` (application layer)

One entry point for the web applications running on the VPS.

| File | Purpose |
|---|---|
| `scripts/appcheck.sh` | Black-box health check: HTTP status, latency, certificate expiry. `--alert` stays silent while healthy |
| `references/nginx-reverse-proxy.md` | 502/504/413 map, effective config, TLS and certbot |
| `references/docker-compose-deploy.md` | Reversible deploy and rollback, container diagnosis |
| `references/database.md` | Backup and restore verification, migrations, database diagnosis |

### Point skills (used by both bundles)

| Skill | Purpose |
|---|---|
| `vps-hardened-ops` | Safety SOP: host identity, sudo boundaries, approval for destructive commands |
| `remote-ssh-ops` | SSH preflight, prevents a command from landing on the wrong host |
| `ops-incident-memory` | Record and search incidents; `recur` detects repeating problems |
| `fleet-backup` | Encrypted snapshots with safe and secrets archives kept separate |

Official skills are **not** vendored here. Install them from the hub:
`official/devops/docker-management` and `official/devops/watchers`.

## Installation

```bash
# 1. Hermes (user level, no sudo)
curl -fsSL https://hermes-agent.nousresearch.com/install.sh | bash

# 2. This package
hermes profile install github.com/ardhycrjr24/hermes-vps-agent --alias ops

# 3. Companion official skills
hermes skills install official/devops/docker-management
hermes skills install official/devops/watchers

# 4. Credentials (values stay on the VPS, chmod 600)
cp .env.EXAMPLE .env && $EDITOR .env
```

## Zero Token Watchdogs

A watchdog is a script plus a `--no-agent` cron entry: no model, no API key, no
token cost. The script decides whether there is anything to report. Empty stdout
means no notification.

```bash
# host (disk, RAM, load, services, containers, TLS)
hermes cron create "every 10m" --no-agent \
  --script ~/.hermes/profiles/hermes-vps-agent/skills/vps-host-ops/scripts/hostcheck.sh \
  --deliver telegram --name vps-host-alert

# applications (HTTP status, latency, certificate)
hermes cron create "every 5m" --no-agent \
  --script ~/.hermes/profiles/hermes-vps-agent/skills/web-app-ops/scripts/appcheck.sh \
  --deliver telegram --name app-health
```

Cron scripts must live in `~/.hermes/scripts/` (copy or symlink from the skill).
Test them manually first: while the host is healthy the output must be empty.

## Operating Rules

1. **Ask before acting.** Restart, delete, firewall, migration, restore, and
   `compose down -v` all require operator approval. Smart approval is not a
   substitute for consent.
2. **Verify, do not trust banners.** After every change, run the check script
   again and show its output.
3. **Secrets never enter the repo, chat, or logs.** They live in `.env` on the host.
4. **Every incident gets recorded** through `ops-incident-memory`. A symptom that
   repeats is proposed as a permanent fix.

## Repository Layout

```
distribution.yaml      manifest: name, version, required env
SOUL.md                agent personality: direct, security first
.env.EXAMPLE           credential template, values empty
skills/
  vps-host-ops/        host bundle, script, references
  web-app-ops/         application bundle, script, references
  vps-hardened-ops/    safety SOP used by the host bundle
  remote-ssh-ops/      SSH preflight
  ops-incident-memory/ incident records and recall script
  fleet-backup/        encrypted snapshots
```

## Requirements

| Requirement | Notes |
|---|---|
| Hermes Agent | `>=0.21.0`, installed at user level on the VPS |
| OS | Linux with systemd |
| Access | SSH to the target host, sudo for service and firewall changes |
| Secrets | `TELEGRAM_BOT_TOKEN` required, `OPENROUTER_API_KEY` only for model-driven turns |

## License

MIT License. See [LICENSE](https://github.com/ardhycrjr24/hermes-vps-agent/blob/main/LICENSE). Copyright © 2026 by [@ardhycrjr24](https://github.com/ardhycrjr24) / Anak Terubuk Dev

Built for a personal VPS fleet. Review the safety SOP in `skills/vps-hardened-ops/SKILL.md` before pointing it at a production host.