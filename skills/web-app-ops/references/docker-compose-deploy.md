# Docker Compose: Deploy, Rollback, Diagnostics

## 1. Deploy (a sequence that can be cancelled)

```
# 0. prerequisites
bash ../vps-host-ops/scripts/hostcheck.sh        # host healthy, enough disk
docker compose ps                                # current state
docker compose pull <svc>                        # pull the new image (not active yet)

# 1. separate migration, not at container start
docker compose run --rm <svc> <migrate-cmd>      # failure here = no traffic changed yet

# 2. activate
docker compose up -d --no-deps <svc>             # replace one service only

# 3. evidence before declaring done
docker compose ps
bash ../web-app-ops/scripts/appcheck.sh https://domain/health
```

Rule: **one service per step**. `docker compose up -d` without `--no-deps` can
restart the database along with it.

## 2. Rollback

```
TAG=<old-version> docker compose up -d --no-deps <svc>
bash ../web-app-ops/scripts/appcheck.sh https://domain/health
```

- An image rollback is not a data rollback. Migrations that already ran stay applied;
  decide deliberately and record it in the incident.
- `docker compose down` (especially with `-v`) is not a rollback; it takes the app down.

## 3. Container diagnostics

```
docker compose ps
docker compose logs --tail=100 --no-color <svc>
docker inspect -f '{{.State.Status}} {{.State.ExitCode}} {{.State.OOMKilled}}' <container>
docker stats --no-stream
docker exec -it <container> sh                   # get inside
docker inspect -f '{{json .Config.Env}}' <container> | head -c 300   # do not paste it in full
```

Common patterns:

| Status/symptom | Meaning | Step |
|---|---|---|
| `Restarting` repeatedly | crash loop | last `logs` before exit, check `RestartCount` |
| `Exited (137)` | SIGKILL, often OOM | `OOMKilled=true` → raise `mem_limit` / reduce workers |
| `Exited (1)` | app error at start | run the command manually in the container |
| `unhealthy` | healthcheck failing | check the healthcheck endpoint inside the container |
| `Up` but 502 | published port mismatch | `docker port <container>` vs `proxy_pass` |
| empty volume after recreate | wrong path / anonymous volume | compare `docker inspect` mounts vs compose |

## 4. Dangerous commands (approval required)

```
docker compose down            # stops the production app
docker compose down -v         # DELETES VOLUMES = data loss
docker system prune -a         # deletes images that may be needed for rollback
docker volume rm <vol>
docker rm -f <container>       # kills without the stop sequence
```

Before `prune`: make sure the rollback image tag still exists (`docker images | grep <app>`).

## 5. Compose hygiene

- Explicit image tags (`app:2026.12.01-a1b2c3`), **never** `latest`: without a tag,
  rollback is impossible.
- `restart: unless-stopped` for production services.
- A real healthcheck (touches the DB), not just `curl localhost`.
- `.env` kept separate from the compose file, `chmod 600`, not committed.
- Named volumes for data; bind mounts for config.
- A log driver with rotation (`max-size`, `max-file`) so the disk does not fill up.