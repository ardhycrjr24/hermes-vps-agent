---
name: vps-host-ops
description: "Use when operating or triaging a Linux host/VPS."
version: 1.0.0
author: the operator, Hermes Agent
license: MIT
platforms: [linux, macos]
metadata:
  hermes:
    tags: [vps, host, systemd, disk, monitoring, triage, hardening]
    category: devops
    related_skills: [vps-hardened-ops, remote-ssh-ops, ops-incident-memory, fleet-backup]
---

# VPS Host Ops Skill (host/infrastructure layer)

A bundle of **host**-level operations: machine health, systemd services, disk/memory,
firewall, SSH access, and backups. It does not manage the web application itself, that is
`web-app-ops`. Every step here is read-only first; actions that change state
need explicit approval.

## When to Use

- Check host condition: load, RAM, disk, inodes, dead containers, failed services.
- A systemd service will not start or is in a restart loop.
- Disk full / inodes exhausted / OOM killer active.
- You want an automatic watchdog that sends alerts to Telegram with no token cost.
- Before deploying an application: make sure the host is healthy and has disk space.

Do not use it for:
- nginx, TLS, or application container configuration, see `web-app-ops`.
- First-time hardening (UFW, sshd, sudo policy), see `vps-hardened-ops` (full SOP
  plus approval rules).
- Storing incident findings, see `ops-incident-memory`.

## Prerequisites

- Verified key-only SSH access: `ssh -o BatchMode=yes <user>@<host> true`
  returns exit 0 without a prompt. If it fails, follow `remote-ssh-ops` (preflight)
  first, do not guess the host.
- `bash` + `curl` + `openssl` on the host. Docker optional (if there are containers).
- No sudo needed for `hostcheck.sh`. Actions that need sudo must go through
  the operator's approval.

## How to Run

```
bash scripts/hostcheck.sh            # full report (used during diagnosis)
bash scripts/hostcheck.sh --alert    # only threshold violations; silence = healthy
```

Thresholds can be overridden via env when called from cron:

```
DISK_WARN=90 MEM_WARN=85 LOAD_WARN=4 bash scripts/hostcheck.sh --alert
```

Install it as a zero-token watchdog on the host:

```
hermes cron create "every 10m" --no-agent --script hostcheck.sh \
  --deliver telegram --name vps-host-alert
```

## Quick Reference

```
ssh <user>@<host> 'hostname; uptime; df -h; free -h'     # manual snapshot
systemctl --failed --no-legend                            # failed units
systemctl status <unit> --no-pager -l                     # detailed status
journalctl -u <unit> -n 80 --no-pager                     # unit logs
systemctl restart <unit>                                  # NEEDS APPROVAL
ss -tulpn                                                 # listening ports
docker ps -a --format '{{.Names}}\t{{.Status}}'           # containers
```

## Procedure

### A. Host triage (fixed order)

1. `bash scripts/hostcheck.sh`, one command, every basic signal.
2. **Criterion:** every problem that appears on a `STATUS` line has one causal
   hypothesis before any action.
3. Check `ops-incident-memory`: `python3 ../ops-incident-memory/scripts/incident.py find "<symptom>"`.
   If it happened before, read the old fix first.
4. Only then go into the matching reference:
   - failed service / restart loop → `references/systemd-and-logs.md`
   - disk/inode full, OOM, high load → `references/disk-memory-triage.md`
   - host unreachable / SSH problems → the `remote-ssh-ops` skill
5. When done: record the incident (`ops-incident-memory`), then verify again
   with `hostcheck.sh`.

### B. Actions that change state

1. State the exact command to the operator and wait for approval (restart, stop, UFW
   enable, delete files, prune docker, edit unit).
2. Run **one command per step**, verify the prompt/hostname each time.
3. **Criterion:** after the action, run `hostcheck.sh` again and show the
   change, not a claim that "it is normal now".

### C. Watchdog

1. Test manually first: `bash scripts/hostcheck.sh --alert` in a healthy state must
   produce empty stdout.
2. Install the `--no-agent` cron (zero tokens, no model). The script is the message.
3. Verify: `hermes cron list` shows the active job with deliver `telegram`,
   and one test alert actually lands (trigger it with a low threshold).

## Pitfalls

- `/dev`, `tmpfs`, `overlay` are often 100% used and are **not** a problem; the script already
  filters them out. Do not patch alerts for pseudo filesystems.
- High load on a small VPS can mean slow disk I/O (not CPU); check `iostat`/
  `%iowait` before concluding the application is at fault.
- `systemctl restart` on a service that is writing data can trigger corruption;
  check first whether a transaction or migration is running.
- Exhausted inodes (not disk) show up as "the disk still has room but files cannot be written";
  use `df -Pi`. On BSD/macOS inode numbers are not comparable, the script marks them n/a.
- `df -x` is not portable (BSD does not have it); the script filters by source name.
- A dead container can be a **symptom** of a full disk, not the cause. Always check the host first.
- A watchdog that sends a message every tick becomes noise. The default is silent unless
  a threshold is crossed; do not add "heartbeat OK" to stdout.

## Verification

- `hostcheck.sh` exits 0 and prints `STATUS : OK` on a healthy host.
- `hostcheck.sh --alert` emits empty stdout on a healthy host (proof it is cron-ready).
- When a threshold is crossed (e.g. `LOAD_WARN=1`), `--alert` prints an alert block with
  the hostname plus the reason.
- `systemctl --failed` is empty after the fix, and the next `hostcheck.sh` run
  no longer lists that unit.