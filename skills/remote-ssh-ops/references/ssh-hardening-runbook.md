# SSH Hardening Runbook (reusable)

Locking down sshd on a remote host without locking yourself out. Host facts live
in the registry; this file holds the generic sequence and the mechanisms behind
it. Nothing here is executed automatically.

## Gate before any config write

- Two live sessions as the non-root deploy user, both proven by key (`hostname`
  + `whoami` matching the record), held OPEN until verification passes. One
  session is not a safety net.
- One additional session on the break-glass account if it authenticates
  differently (often by password).
- The provider's console/VNC path is confirmed open and usable — that is the only
  way back in if every SSH session drops.
- Explicit approval per mutating step. A hardening plan in a file is a plan.

## Mechanism: drop-in precedence

The main config carries `Include /etc/ssh/sshd_config.d/*.conf` near the top.
Included files are parsed at that position, so **every drop-in beats any keyword
written below the Include**, and among repeats the first value read wins. Hence:

- Editing the main file's `PasswordAuthentication` line is a silent no-op when a
  cloud-init drop-in already sets it.
- Removing the drop-in alone is not enough when the main file also enables it —
  the effective value then falls back to that line.
- The reliable move: a NEW drop-in whose name sorts after the existing ones
  (`99-` prefix), then read the effective result.

Always read the effective config, never the files you edited:
`sudo sshd -T | grep -Ei 'permitrootlogin|passwordauthentication|kbdinteractive|permitemptypasswords'`.

## Trap guards

- `KbdInteractiveAuthentication` (formerly `ChallengeResponseAuthentication`)
  runs through PAM: with `PasswordAuthentication no` but this still `yes`,
  password logins can keep working. Disable both.
- Do not disable password auth while the only break-glass account is
  password-only. Give that account a key first, or you have deleted your own way
  back in.
- `systemctl reload ssh`, not `restart`: reload applies config to new
  connections without tearing down live ones.

## Sequence

1. Prove and hold the sessions (above).
2. Write the drop-in, no reload yet: `sudo tee
   /etc/ssh/sshd_config.d/99-hardening.conf` with `PermitRootLogin no`,
   `PasswordAuthentication no`, `KbdInteractiveAuthentication no`,
   `PermitEmptyPasswords no`, optional `MaxAuthTries 4`; `sudo chmod 644` it.
   **Criterion:** re-read the file back.
3. `sudo sshd -t` — syntax gate. **Criterion:** no output, exit 0. On error, fix
   or remove the drop-in and stop.
4. `sudo sshd -T | grep ...` — effective-config gate, still before reload.
   **Criterion:** shows `no` for each keyword. If unchanged, the drop-in is not
   being parsed: stop and investigate instead of reloading and hoping.
5. `sudo systemctl reload ssh`, then `is-active ssh` and `systemctl --failed`.
   **Criterion:** `active`, 0 failed units.
6. Verify from NEW connections:
   - key login still works (`-o PreferredAuthentications=publickey`)
   - password rejected: `ssh -o PreferredAuthentications=password -o
     PubkeyAuthentication=no <user>@<host> true` → `Permission denied
     (publickey)` with no `password` left in the offered list
   - `ssh -o BatchMode=yes root@<host> true` → denied
   - re-read `sshd -T` from the new session
   Close the held sessions only after all of the above pass.
7. Record results in the registry with provenance, including which items came
   from the agent and which were pasted by the user.

## Rollback ladder (cheapest first)

1. The held-open sessions — instant, which is why they stay open.
2. Provider console/VNC: rename the drop-in (`mv ... .disabled`, reversible),
   `sudo sshd -t`, `sudo systemctl reload ssh`, then prove login from outside.
3. Snapshot restore from the provider panel — last resort, not first reflex.

File removal on the host is a deletion and still needs explicit approval.

## Out of scope for an SSH hardening pass

Firewall (enabling UFW before the port-22 allow rule exists is itself a
lockout), sudoers/NOPASSWD changes, account removal, cipher/MAC/KDF tuning, and
app deployment. Each gets its own plan and its own approval.
