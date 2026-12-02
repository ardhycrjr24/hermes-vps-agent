---
name: vps-hardened-ops
description: "Use when operating a remote VPS over SSH. Hardened SOP."
version: 0.1.0
author: Ardhy (ardhy95), Hermes Agent
license: MIT
platforms: [linux, macos]
metadata:
  hermes:
    tags: [vps, ssh, deploy, devops, hardening, monitoring]
    related_skills: [remote-ssh-ops, infra-registry-maintenance, hermes-agent]
---

# VPS Hardened Ops Skill

Operate a remote VPS from an agent that reaches it over SSH. Owns the safety
ritual: host identity, secret isolation, and post-change verification. Does not
implement application code or read application repos — that stays with the
human's local IDE.

Host-specific facts (IP, user, domain, stack) are NOT in this skill. Keep them
in a host registry note outside the repo (see `references/host-registry.md`).
This skill is reusable across any number of VPS instances.

## When to Use

- User asks to deploy, inspect, harden, or troubleshoot a remote VPS
- User asks to set up SSH, firewall, TLS, Docker Compose, or monitoring on a server
- A previous VPS change must be verified against actual state
- Delegating VPS work to a native Hermes instance while the orchestrator runs elsewhere

Don't use for:
- Editing an application repo (respect the user's repo-touch restriction)
- Storing or transmitting real credentials in chat or in any file
- Running destructive host or Docker commands without explicit approval
- Local-only development that never touches a remote host

## Prerequisites

- SSH access already works: `terminal(command="ssh -o BatchMode=yes <user>@<host> true")`
- `security.redact_secrets` enabled and `approvals.mode` set to `smart` or `manual`
- Host registry note exists with the target's IP, user, domain, and role
- For deploy work: repo URL (read-only deploy key), container registry, and secrets sourced from env, never inlined

## Core Invariants (never relax without explicit user approval)

1. Confirm before ANY of: credentials/keys, service start/stop/restart,
   config writes, account changes, deletions, or spend. Smart-mode auto-approval
   is NOT a substitute for asking the user.
2. Verify actual state after every change. A success banner is not evidence.
3. Keep secrets out of files under version control and out of chat. Use env vars,
   `.env` with `chmod 600`, or Docker secrets.
4. Every deletion on the host needs approval for the exact command: `rm` in all
   forms (including a single file), `rmdir`, `mv` that overwrites, Docker
   `rm`/`rmi`/`down`/`prune`/`volume rm`, `git clean -fdx`, `truncate`, `shred`,
   `dd` to a device, and `DROP`/`TRUNCATE`/`DELETE` without `WHERE` in a
   database. Prefer reversible paths: `mv` to `.disabled-<date>` instead of `rm`,
   and take a snapshot before touching data. Approval is still mandatory during
   an incident or when panicking.
5. Never paste real key/token values into a conversation. Ask the user to
   confirm only the *presence* and *type* of a credential.
6. Never assume the target host. Verify the shell prompt / `hostname` before
   running the first config command (see `remote-ssh-ops` (§ Preflight)).

## Sudo Policy

- Default: sudo for the deploy user is PASSWORD-BASED. No NOPASSWD by default.
- NOPASSWD is added only when a real automation script requires it, and then:
  per-command allowlist, exact binary path, no wildcard that opens free
  arguments, explicit approval for each addition, and the change recorded in the
  host registry.
- `NOPASSWD: ALL` is forbidden, without exception.
- A sudo password must never appear on a command line, in a file, or in an env
  var written by the agent.

## How to Run

Frame every remote action through the `terminal` tool, one command per step:

```
terminal(command="ssh <user>@<host> 'hostname; whoami; uptime'", timeout=30)
```

For a multi-step handoff to a native instance, write a HANDOFF file into the
shared workspace with: verified findings, known issues with evidence, the
user's explicit constraints, and the required report format. Give the user one
sentence to paste to the native agent pointing at that file. Do not fabricate
results you could not run.

## Quick Reference

```
ssh -o BatchMode=yes <user>@<host> true          # key-only auth check
ssh <user>@<host> 'hostname'                     # verify target identity
ssh <user>@<host> 'sudo ufw status verbose'      # firewall state
ssh <user>@<host> 'sudo ss -tulpn'               # listening ports
ssh <user>@<host> 'docker ps --format "{{.Names}}\t{{.Status}}"'  # containers
ssh <user>@<host> 'df -h; free -h'               # disk + RAM
ssh <user>@<host> 'systemctl --failed'           # failed units
```

## Procedure

### A. First access to a new host

1. Confirm the host in the registry and the user's goal. **Criterion:** target identified by name, not by assumed IP.
2. Verify SSH key-only login succeeds: `ssh -o BatchMode=yes <user>@<host> true`. **Criterion:** exit 0 with no password prompt.
3. Verify identity on the remote shell: `hostname; whoami`. **Criterion:** output matches the registry entry.
4. Only then proceed to hardening. **Criterion:** no config command ran before identity was confirmed.

### B. Baseline hardening

1. User + sudo exists; root login disabled only AFTER key login verified in a second session.
2. Firewall allows only required ports; `sudo ufw status verbose` shows the intended list.
3. Fail2ban is a Tahap 2 (the second hardening pass for that host, scheduled
   with the user) target, not an automatic baseline. Its absence is an open
   finding to schedule, not a policy violation.
4. Activating UFW or Fail2ban is a config write and needs explicit approval.
   Enabling the firewall on a live host before an allow rule for the SSH port
   exists locks the operator out.
5. Always-on security services are never stopped for convenience.

### C. Deploy (see `references/deploy-patterns.md`)

1. Pull or build the image, then start containers — never delete volumes to "fix" state.
2. Run migrations as a separate, abortable step; do not auto-migrate on container start.
3. Roll back by re-deploying the previous image tag, not by deleting data.
4. Confirm health before switching traffic.

### D. Monitoring

1. Run the monitoring stack on the VPS itself, bound to loopback or behind authenticated reverse proxy — never expose an unauthenticated dashboard.
2. Never share `/var/run/docker.sock` writable; use a read-only socket proxy if container metrics are required.
3. Verify an alert actually fires in a test, not just that the container is up.

### E. Close out

1. Re-run the Quick Reference read-only commands and record actual output.
2. Report: what changed, what was verified, what remains. Never claim success from a banner alone.

## Pitfalls

- A pasted multi-command block can land on the wrong host if an `ssh`/`docker exec` step failed. Deliver one numbered command per message and verify the prompt each time.
- Certbot / reverse-proxy changes can produce redirect loops: check `curl -I` end to end.
- Cloudflare proxy hides the origin IP; `dig +short` returning a Cloudflare IP is expected when orange-cloud is on.
- Backup volume must be named and persistent; a container recreate must not wipe the database.
- A passphrase-protected private key defeats `ssh -o BatchMode=yes`: with an empty
  ssh-agent the result is `Permission denied (publickey,password)`, which looks
  like a broken authorized_keys. Diagnose with `ssh-keygen -y -P "" -f <key>`
  (fails ⇒ encrypted) and `ssh-add -l` (no identities). Never ask the user for
  the passphrase — have them run `ssh-add --apple-use-keychain <key>` in their
  own terminal, then retry through the agent.
- The current session's skill loader will not show a newly created skill until a new session — this is expected.
- Non-interactive SSH has no TTY, so sudo blocks. Use `sudo -n` to fail fast with
  `a password is required` rather than hanging; treat that as a valid baseline
  result, not a blocker.
- A short drop-in in `/etc/ssh/sshd_config.d/` can override the main config.
  Never infer effective SSH settings from file size — prove them with
  `sudo sshd -T`.
- Disabling `PasswordAuthentication` also disables the provider's break-glass
  account if that account is password-only. Before hardening SSH, prove
  break-glass has a working key; otherwise the safety exit dies with the
  password.

## Verification

- `ssh -o BatchMode=yes <user>@<host> true` → exit 0, no prompt
- `hostname` on remote matches the registry
- Firewall and listening ports match the documented allowlist
- Every claimed change is backed by a fresh read-only command output
- No secret values appear in transcripts, files, or handoff notes
