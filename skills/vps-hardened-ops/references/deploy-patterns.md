# Deploy Patterns

## Docker Compose + CI (preferred when the app changes often)

Flow: push to git → CI runs tests and builds image → VPS pulls image →
`docker compose up -d` → migrations as a separate step.

Requirements:
- MySQL/Postgres data in a **named volume**, never a directory removed on recreate.
- `.env` supplied at runtime via `env_file` or Docker secrets, never `COPY`ed into the image.
- Keep the previous image tag so rollback is a re-deploy, not a data deletion.
- Healthcheck + readiness gate before switching traffic.
- Deploy key is read-only; CI cannot push back to the repo.

## Bare-metal fallback

Only when the app rarely changes or Docker is unavailable. Steps are
`git pull` → dependency install → migrations → asset build → reload service.
Each step must be separately verifiable and abortable.

## Reverse proxy + TLS

- Terminate TLS at nginx with certbot; keep Cloudflare SSL mode in step with the
  origin certificate state (Flexible at first, Full/strict once cert is live).
- Bind internal tools (monitoring, agent APIs) to loopback or protect them with
  an access proxy and service token.
