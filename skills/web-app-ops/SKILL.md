---
name: web-app-ops
description: "Use when deploying or fixing a web app on a VPS."
version: 1.0.0
author: Hermes Agent
license: MIT
platforms: [linux, macos]
metadata:
  hermes:
    tags: [web, deploy, nginx, tls, docker, compose, database, healthcheck, rollback]
    category: devops
    related_skills: [vps-host-ops, ops-incident-memory, docker-management]
---

# Web App Ops Skill (application layer)

Operations bundle for **web apps installed on a VPS**: reverse proxy & TLS,
containers/compose, deploy, rollback, health checks, and database. Different from
`vps-host-ops`, which manages the machine itself; here the focus is the application and its traffic.

## When to Use

- The app cannot be reached (502/504/connection refused/timeout).
- You want to deploy a new version, or must roll back to a previous version.
- The TLS certificate is about to expire or HTTPS is erroring.
- Restart a container, change env, or run a migration.
- Set up an automated health check (a bot that monitors its own endpoint).

Do not use it for:
- Host full/out of disk, a failing systemd service, high load → `vps-host-ops`.
- First-time server hardening (firewall, sshd) → `vps-hardened-ops`.
- Recording incident lessons → `ops-incident-memory`.

## Prerequisites

- The host is reachable and healthy (`vps-host-ops` → `hostcheck.sh` OK).
- Know the stack: nginx/Caddy as the proxy? Docker Compose? systemd? MySQL/Postgres?
  If not, check first: `docker ps`, `systemctl list-units --type=service --state=running`,
  `ss -tulpn`.
- A production `.env` exists on the host with `chmod 600`; its values are never written in
  chat, logs, or commits.
- A health check URL that can be accessed without auth.

## How to Run

```
bash scripts/appcheck.sh https://domain/health https://domain/     # report
bash scripts/appcheck.sh --alert https://domain/health             # silent = healthy
```

As a zero-token monitor (zero models, zero API):

```
hermes cron create "every 5m" --no-agent --script appcheck.sh \
  --deliver telegram --name app-health
```

## Quick Reference

```
docker compose ps                        # service status
docker compose logs --tail=80 <svc>      # container logs
docker compose up -d --no-deps <svc>     # restart one service only
curl -I https://domain                   # headers + status
curl -s -o /dev/null -w '%{http_code} %{time_total}\n' https://domain
nginx -t && systemctl reload nginx        # test the config before reload
tail -50 /var/log/nginx/error.log         # upstream errors
```

## Procedure

### A. Diagnosing "site cannot be opened"

1. Classify the symptom first with `appcheck.sh`: unreachable, 5xx, or slow.
2. Map the layers in order, do not skip any:
   DNS → TCP/port → TLS → proxy (nginx) → application → database
3. Each layer has its own evidence:
   - `dig +short domain` (DNS)
   - `ss -tulpn | grep :443` (listening port)
   - `curl -Iv https://domain` (TLS handshake)
   - `/var/log/nginx/error.log` (proxy → upstream)
   - `docker compose ps` / `journalctl -u <app>` (application)
   - `mysqladmin ping` / DB logs (database)
4. Check `ops-incident-memory` before guessing: `incident.py find "<symptom>"`.
5. Reference by layer: `references/nginx-reverse-proxy.md`,
   `references/docker-compose-deploy.md`, `references/database.md`.

### B. Deploy a new version

1. Prerequisites: a healthy host, a backup/snapshot exists, the new image/tag is already built.
2. Follow `references/docker-compose-deploy.md`: pull image → migration (a separate
   step that can be cancelled) → start → health check → only then switch traffic.
3. **Criterion:** `appcheck.sh` green on the production URL **before** declaring done.
4. If it fails: roll back to the previous tag (not delete the volume).

### C. Rollback

1. `docker compose up -d --no-deps <svc>` with `TAG=<old-version>`.
2. Migrations are **not** automatically reversed; decide deliberately, and record it.
3. Verify with `appcheck.sh`, then record the incident and its cause.

## Pitfalls

- A 502 almost always means the proxy is alive but the upstream is dead, not that nginx
  has a bad config. Check the container/app first.
- 504 = slow/hung upstream, usually a DB lock or exhausted workers; do not raise
  `proxy_read_timeout` as the first solution.
- Never run `docker compose down -v` to "clean up": that deletes volumes
  and data. It requires explicit approval.
- Migrations that run automatically at container start make rollback hard. Run them
  separately and make them repeatable (idempotent).
- `systemctl reload nginx` is only safe after `nginx -t` passes.
- Certbot can create a redirect loop when the Cloudflare proxy is active; test `curl -I` end to
  end, not just from inside the server.
- A health check that returns 200 even when the DB is dead is a fake health check; use
  an endpoint that actually touches the dependency.
- Keeping `.env` in the repo/git = credential leak. Values on the host only, `chmod 600`.

## Verification

- `appcheck.sh <url>` shows a 2xx/3xx status with a reasonable response time.
- `appcheck.sh --alert <url>` produces empty stdout when healthy.
- `docker compose ps` shows every service `Up` (and `healthy` if a healthcheck exists).
- `nginx -t` OK and `curl -I` returns headers from the app, not the default page.
- Rollback is proven possible: the old tag still exists and starts cleanly.