---
name: ops-incident-memory
description: "Use when recording or recalling past ops incidents."
version: 1.0.0
author: the operator, Hermes Agent
license: MIT
platforms: [linux, macos]
metadata:
  hermes:
    tags: [ops, incident, memory, runbook, vps, sre, triage]
    category: devops
    related_skills: [vps-hardened-ops, remote-ssh-ops, memory-governance, fleet-backup]
---

# Ops Incident Memory Skill

This skill gives an operational agent **incident memory**: every problem that has
ever happened is recorded in a searchable format, so the next session
asks "has this happened before?" before diagnosing from scratch. It holds only operational
data (symptoms, root cause, actions, prevention), not raw logs and not
secrets.

## When to Use

- Before starting a new incident diagnosis: first search whether the symptoms were ever recorded.
- After an incident is closed (or after a workaround is in place): record it as it happened.
- During routine audits: look for recurring symptoms that show a temporary patch must
  be replaced with a permanent fix.
- When writing the weekly report to the operator: pull the incident list plus status.

Do not use it for:
- Application bugs still under development (that belongs to the repo and issue tracker).
- Storing raw logs, `docker logs` output, or full stack traces. Summarize them into
  symptoms plus root cause only.
- Storing credentials, tokens, sensitive internal IPs, or personal data.

## Prerequisites

- Python 3.9+ (stdlib only, no dependencies).
- Incident working directory. The default resolves in order: `$OPS_INCIDENTS_DIR` then
  `$HERMES_HOME/workspace/incidents` then `~/.hermes/workspace/incidents`.

## How to Run

The script lives inside the skill; call it with the skill-relative path:

```
python3 scripts/incident.py add   --service <svc> --severity <low|medium|high|critical> \
                                  --signature "<short symptom>" --fix "<action>" --body "<markdown>"
python3 scripts/incident.py find  "symptom currently being faced"
python3 scripts/incident.py list
python3 scripts/incident.py recur
python3 scripts/incident.py index
```

Mandatory flow: **`find` before acting, `add` after finishing, `index` is already automatic
on every `add`.**

## Quick Reference

```
find  "502 after deploy"       # ranks similar incidents + the fix used back then
list                           # newest first
recur                          # signature appears >1x, propose a permanent fix
add   --signature "..." --body "..."   # record a new incident, index is updated too
index                          # regenerate INCIDENTS.md after a manual edit
```

## Procedure

### A. Before diagnosis (Recall)

1. Run `find "<symptom>"` with symptom keywords, not just the service name.
2. **Criterion:** if a match scores at least 2 tokens, read that incident file and tell
   the user: "similar to incident <date>, fixed back then with <fix>".
3. If the old fix is still valid, try it first before a new investigation. That saves time
   and tokens. If the old fix fails, that is a signal the root cause was never closed.
4. If there are no results, continue with normal diagnosis (the `vps-hardened-ops` skill for
   its safety ritual).

### B. After the incident (Record)

1. Collect 5 core fields: `service`, `severity`, `signature`, `fix`, `status`.
2. `signature` must be a **searchable symptom**, not a free-form sentence:
   good: "nginx 502 after deploy, php-fpm dead"; bad: "server error yesterday".
   The signature becomes the filename, so a recurrence of the same problem shows up as
   a duplicate.
3. The body uses a fixed structure: Symptoms / Root cause / Actions / Prevention.
4. Run `add`. If the script refuses because the filename already exists (identical incident
   on the same date), use a more specific `--signature` or edit the existing file.
5. **Criterion:** the new file appears in `<root>/` and its row lands in `INCIDENTS.md`.

### C. Recurring escalation (Recur)

1. Run `recur` at least once a week, or every time you finish handling an incident.
2. A signature that appears 2x or more means the temporary patch failed. Report it to the operator with
   this format: symptoms, number of occurrences, fixes used, proposed permanent fix.
3. **Criterion:** the proposed permanent fix lands as a decision or todo, not just
   a note.

### D. Sync to the knowledge base (optional, deliberate)

The incident store on the VPS is the **operational source of truth**. The Obsidian vault on the Mac
is the durable layer. Rules:

1. Routine incidents: stay on the VPS. Not all of them need to go to the vault.
2. Incidents with `severity: high|critical`, or architecture decisions born from them:
   send a summary to Zora (Telegram) with the template format in
   `references/vault-incident-note.md`; Zora writes it to the vault
   (`20 - Areas/Hermes Fleet/` or `00 - Inbox/`) per the Memory Gatekeeper.
3. Do not duplicate the whole incident file into the vault. A summary plus the source path is enough.

## Pitfalls

- A signature that is too generic ("error", "down") makes `find` and `recur` useless.
  The symptom must name the service, the behaviour, and the trigger.
- Writing raw logs into the body makes files go stale fast and makes search harder; summarize
  into symptoms plus root cause.
- An empty `--body` produces a skeleton you must fill in by hand. Do not let an
  incident be recorded without a root cause and prevention.
- Two identical incidents on the same date will collide on filename; this is deliberate
  so duplicates are visible instead of silently overwriting old data.
- Never put tokens, passwords, full public IPs, or SSH keys in any field.
  If you need to reference them, write the location ("token in the VPS .env"), not the value.
- `INCIDENTS.md` is a generated file. Edit incidents in their own files, then run
  `index`; do not edit the index table directly.

## Verification

- `list` shows the newly recorded incident, with the correct date.
- `find "<symptom>"` returns older incidents with relevant matching tokens.
- `recur` detects a duplicate signature after two incidents with the same symptoms are recorded.
- `INCIDENTS.md` has one row per incident file and today's `updated` date.
- No secret values in any file inside the store (`search_files` for the pattern
  `token|password|secret|BEGIN .*PRIVATE KEY` before commit).