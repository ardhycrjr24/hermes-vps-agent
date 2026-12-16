# Template: Incident Summary for the Obsidian Vault

Used only for incidents with `severity: high|critical` or incidents that give rise to
an architecture decision. Sent from the VPS to Zora (Telegram), then Zora writes this note
to the vault per the Memory Gatekeeper. Adjust the destination folder: `20 - Areas/Hermes Fleet/`
when it concerns the fleet, `00 - Inbox/` when in doubt.

The technical source of truth stays on the VPS: `<incident-root>/<file>.md`.

```markdown
---
title: Incident <YYYY-MM-DD>: <short symptom>
date: YYYY-MM-DD
tags: [incident, ops, <service>]
project: SIMA
status: resolved
updated: YYYY-MM-DD
---

# Incident <YYYY-MM-DD>: <short symptom>

**Service:** <name> · **Severity:** <low|medium|high|critical> · **Duration:** <minutes/hours>

## Symptoms
<1-3 lines, what the user or monitoring saw>

## Root cause
<the actual cause, not the symptom>

## Actions
<what was actually run, including what failed>

## Prevention
<the permanent change that prevents recurrence, or "none yet, needs a decision">

## References
- Full detail: `~/.hermes/workspace/incidents/<file>.md` (on the VPS)
- Related: [[SOP ...]] / [[SIMA]]
```

Rules: no tokens, passwords, or full IPs; if you need to reference a credential, write
its location only. Do not copy raw logs.