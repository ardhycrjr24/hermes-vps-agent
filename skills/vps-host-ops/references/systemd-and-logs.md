# Systemd & Log Triage

This reference is used when `systemctl --failed` is not empty, or a service is
stuck in a restart loop. Everything read-only first; a restart needs approval.

## 1. Read the actual state

```
systemctl status <unit> --no-pager -l
systemctl show <unit> -p Restart -p NRestarts -p ExecStart -p User -p WorkingDirectory -p Environment
systemctl list-units --state=failed --no-legend
journalctl -u <unit> -n 100 --no-pager            # last 100 lines
journalctl -u <unit> --since "30 min ago" -p err  # errors only
```

What to look for, in order:
1. `Active:` → `failed` / `activating (auto-restart)` / `inactive (dead)`
2. `NRestarts` high → crash loop, not just a single stop
3. `Main PID` 0 → the process never ran (ExecStart/permission/config problem)
4. The last error line **before** exit: that is usually the cause, the rest are consequences

## 2. Common cause patterns

| Symptom | Check | Note |
|---|---|---|
| `status=203/EXEC` | `ExecStart` path, permissions, shebang | binary missing / not executable |
| `status=226/NAMESPACE` | `ProtectSystem`, `ReadWritePaths` | unit restricts itself too much |
| `status=1/FAILURE` fast | invalid app config | run the binary manually in the foreground |
| `activating (auto-restart)` nonstop | `Restart=always` + crash | stop it first: `systemctl stop`, then debug |
| `address already in use` | `ss -tulpn \| grep :<port>` | old process still alive / port used by something else |
| `Permission denied` at start | `User=`, ownership of the data dir | do not fix it with chmod 777 |
| exit after a few minutes | OOM killer: `journalctl -k \| grep -i oom` | see `disk-memory-triage.md` |

## 3. Safe order of action

1. If it is a restart loop: `systemctl stop <unit>` first so the log stops spinning.
2. Run the `ExecStart` command manually in the foreground (as the same user
   from `systemctl show -p User`). The real error usually shows up here.
3. Fix the cause, not the symptom (do not just raise `RestartSec`).
4. `systemctl daemon-reload` if the unit file changed, then `start`.
5. Verify: `systemctl is-active`, `systemctl --failed`, and the application's
   endpoint/health check (`web-app-ops`).

## 4. User units (without root)

The Hermes gateway on a VPS is generally a **user** systemd unit:

```
systemctl --user status hermes-gateway
systemctl --user restart hermes-gateway
loginctl show-user <user> -p Linger     # must be yes to survive logout
```

`loginctl enable-linger <user>` needs sudo → ask the owner for approval. Without
linger, the service dies when the last SSH session closes, the classic cause of
"the bot runs, then disappears".

## 5. What must not be done without approval

- `systemctl disable`, `mask`, or removing a unit.
- `journalctl --vacuum-*` (deleting log evidence).
- `systemctl restart` on a database/application currently serving transactions.
- Changing a unit file that governs an always-on service (firewall, sshd, fail2ban).
