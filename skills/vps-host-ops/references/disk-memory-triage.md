# Disk, Memory & Load Triage

The diagnosis order when `hostcheck.sh` reports DISK / RAM / LOAD. Goal: find the
**space eater** before deleting anything.

## 1. Disk full

```
df -h                                   # which partition
df -Pi                                  # inodes exhausted? (Linux)
du -xh --max-depth=1 / 2>/dev/null | sort -h | tail -15
journalctl --disk-usage                 # systemd logs
docker system df                        # images/containers/volumes
```

Frequent space eaters on a VPS:
- `/var/log` (unbounded journal): fix with `journalctl --vacuum-size=200M`
  (this deletes logs, **needs approval**)
- `/var/lib/docker`: old images, build cache, orphan volumes
- `/var/lib/mysql` or a database volume: do not touch without a backup plan
- application log files without logrotate
- `/tmp` holding old deploy files

Rule: `du` first, then delete. Never `rm -rf` a directory whose contents you have
not accounted for. Prefer `mv` to `.disabled-<date>` for suspicious files.

## 2. Inodes exhausted (disk still has room)

Symptom: `No space left on device` even though `df -h` looks fine.

```
df -Pi | sort -k5 -n | tail
find <dir> -xdev -type f | wc -l
find <dir> -xdev -type d -name 'session*' -o -name 'cache*' | head
```

Usually thousands of small files: application session/cache/temp files. The fix is
scheduled cleanup + rotation, not repeated manual deletion.

## 3. RAM exhausted / OOM

```
free -h
ps -eo pid,ppid,rss,comm --sort=-rss | head -12
journalctl -k --since "1 hour ago" | grep -iE 'oom|killed process'
dmesg -T 2>/dev/null | grep -i oom | tail
```

If there is OOM: raise the container memory limit (`mem_limit`) or lower the worker
count (php-fpm `pm.max_children`, gunicorn `--workers`, node `--max-old-space-size`).
Adding swap is acceptable as a damper, not as a solution.

## 4. High load

```
uptime
vmstat 1 5          # wa column (iowait) vs us/sy
iostat -x 1 3       # %util per disk (needs sysstat)
```

- high `us`/`sy` → CPU genuinely busy (heavy process, loop, build)
- high `wa` → slow I/O; common on a VPS with network-based disks
- high load + low CPU + high wa → find the I/O process: `iotop -o` (if present)

## 5. Order of action

1. Identify the space eater/process with numeric evidence.
2. Report to the owner: what, how big, impact, options (delete/rotate/move).
3. After approval: run one command, re-measure with the same command.
4. Add permanent prevention (logrotate, journal limits, scheduled
   `docker system prune`) and record it in `ops-incident-memory`.
