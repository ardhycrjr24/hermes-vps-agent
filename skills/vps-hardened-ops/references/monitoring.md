# Monitoring on the VPS

## Uptime Kuma

Repo: `louislam/uptime-kuma`. Standard install from the repo's `compose.yaml`,
but with hardened defaults:

- Bind to `127.0.0.1:3001` and reach it through an authenticated reverse proxy.
  Do not publish the dashboard directly to the internet.
- Do NOT mount `/var/run/docker.sock` writable. If container metrics are needed,
  use a read-only socket proxy.
- Persist `/app/data` in a named volume.
- Verify at least one alert actually fires (test notification), not just that the
  container reports healthy.

## What to monitor

- HTTPS endpoint status and certificate expiry
- Database reachability and disk usage
- Container health and restart counts
- Backup job completion (and restore drill, periodically)
