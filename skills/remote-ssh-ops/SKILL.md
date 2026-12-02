---
name: remote-ssh-ops
description: "Use when an agent runs commands on a remote host over SSH."
version: 0.1.0
license: MIT
platforms: [linux, macos]
metadata:
  hermes:
    tags: [ssh, remote, sudo, verification, devops]
---

# Remote SSH Ops (agent-side mechanics)

How to drive a remote host over SSH from inside an agent session: get
non-interactive auth working honestly, run privileged reads without a TTY, and
leave records a later session can trust. Per-host hardening policy lives in
`references/ssh-hardening-runbook.md`; app-code work and lab/web audits are out
of scope.

## When to Use

- Any task where the agent itself shells into a host: inspect, harden, deploy, verify
- A previous claim about a host must be checked against live state
- A handoff says "server is ready" and you need to know whether it actually is

## Preflight: auth before anything else

1. Read the host record first (registry note kept outside repos): alias → IP,
   user, key path, role, always-on services. Never assume the IP from context.
2. Confirm the key file: `ls -l <key>` — mode `0600`, owned by the invoking user.
3. Establish whether the key is passphrase-protected:
   `ssh-keygen -y -P "" -f <key>` succeeds ⇒ usable unattended; fails with
   `incorrect passphrase supplied` ⇒ encrypted. Cross-check `ssh-add -l`.
   - Encrypted key plus empty agent surfaces as `Permission denied
     (publickey,password)`, which reads exactly like a broken `authorized_keys`.
     Do not "fix" the remote side on that evidence.
   - Never ask for, accept, or type a passphrase or password. Have the user run
     `ssh-add --apple-use-keychain <key>` in their own terminal, then re-run
     `ssh-add -l` yourself and confirm an identity is present before retrying.
4. Verify target identity before any config command: `hostname; whoami` must
   match the record. Mismatch ⇒ stop; do not proceed "carefully".

## Running commands

- One command per SSH invocation, one invocation per step, labeled output. A
  block that partially fails runs its remainder on a host you did not intend.
- Always `-o BatchMode=yes -o ConnectTimeout=15`: without `BatchMode` an
  unanswerable prompt hangs the tool call instead of failing fast.
- Keep invocations read-only unless the user approved the specific change.
  Read-only means no `tee`, no `systemctl`, no package manager, no edits.

## Privileged reads without a TTY

- Use `sudo -n <cmd>`: it fails fast with `sudo: a password is required`, which
  is a clean, reportable result. Bare `sudo` over non-interactive SSH hangs or
  dies ambiguously.
- Try the unprivileged form before declaring an unknown: `ss -tuln` (ports, no
  process names) instead of `ss -tulpn`; `grep`/`cat` on `/etc/ssh/sshd_config`
  (usually `644`, so the file reads even though `sudo grep` cannot). Real partial
  output beats an unknown.
- Anything that genuinely needs privilege goes back to the user — they run it in
  their own session and paste the output, or you get explicit approval for a
  scoped NOPASSWD entry. Never place a password on a command line, in a file, or
  in an env var you wrote.
- Note which account performed a privileged check when it differs from the
  record's primary user: `sudo`-gated facts are host-wide, but a second
  sudo-capable account is itself a finding.

## Records: evidence, not intent

- A host record (registry, handoff, status note) is the next session's evidence
  base. Write a value only from output actually observed in the session.
- Plausible, consistent, or "that is the default" is not verification. If a
  needed state was not observed, record it as unknown, or tag it as user-reported
  with who ran it and how.
- Keep provenance compact: one legend line plus an inline tag (e.g. `[U]` = run
  manually by the user, output pasted verbatim) instead of a disclaimer per line.
  Keep the tag when asked to tidy the note — it records who-ran-what, and only the
  original command output justifies changing it.
- A record that admits three unknowns is more useful than one claiming six
  verified facts, three of which were inferred.

## Pitfalls

- A success banner, an exit 0, or a green status is not the state of the system:
  re-read the setting itself (`sshd -T`, `ufw status verbose`, `systemctl
  is-active`) after the change and quote that output.
- Config changes take effect for NEW connections only on `reload`. A live session
  keeps working after you have made login impossible — never read your own
  surviving session as proof the change is safe.
- Removing a file on the host is a deletion: it needs explicit approval for the
  exact command even during an incident. Prefer `mv` to `.disabled` over `rm`.
- Do not write a runbook and execute it in the same breath. Each mutating step
  needs its own approval.

## Verification checklist

- `hostname` / `whoami` match the record
- Every claimed fact traces to a command output visible in the session
- Anything not observed is labeled unknown or user-reported
- No secret values in transcripts, files, or notes

## Reference

- `references/ssh-hardening-runbook.md` — drop-in precedence, two-session gate,
  sshd validation order, verification matrix, rollback ladder.
