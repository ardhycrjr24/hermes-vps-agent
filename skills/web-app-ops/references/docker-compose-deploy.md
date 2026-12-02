# Docker Compose: Deploy, Rollback, Diagnosa

## 1. Deploy (urutan yang bisa dibatalkan)

```
# 0. prasyarat
bash ../vps-host-ops/scripts/hostcheck.sh        # host sehat, disk cukup
docker compose ps                                # state sekarang
docker compose pull <svc>                        # ambil image baru (belum aktif)

# 1. migrasi terpisah, bukan saat container start
docker compose run --rm <svc> <migrate-cmd>      # gagal di sini = belum ada trafik berubah

# 2. aktifkan
docker compose up -d --no-deps <svc>             # ganti satu service saja

# 3. bukti sebelum menyatakan selesai
docker compose ps
bash ../web-app-ops/scripts/appcheck.sh https://domain/health
```

Aturan: **satu service per langkah**. `docker compose up -d` tanpa `--no-deps` bisa
ikut me-restart database.

## 2. Rollback

```
TAG=<versi-lama> docker compose up -d --no-deps <svc>
bash ../web-app-ops/scripts/appcheck.sh https://domain/health
```

- Rollback image bukan rollback data. Migration yang sudah jalan tetap jalan —
  putuskan sadar-sadar dan catat di insiden.
- `docker compose down` (apalagi `-v`) bukan rollback; itu mematikan aplikasi.

## 3. Diagnosa container

```
docker compose ps
docker compose logs --tail=100 --no-color <svc>
docker inspect -f '{{.State.Status}} {{.State.ExitCode}} {{.State.OOMKilled}}' <container>
docker stats --no-stream
docker exec -it <container> sh                   # masuk ke dalam
docker inspect -f '{{json .Config.Env}}' <container> | head -c 300   # jangan paste penuh
```

Pola yang sering:

| Status/gejala | Arti | Langkah |
|---|---|---|
| `Restarting` berulang | crash loop | `logs` terakhir sebelum exit, cek `RestartCount` |
| `Exited (137)` | SIGKILL — sering OOM | `OOMKilled=true` → naikkan `mem_limit` / turunkan worker |
| `Exited (1)` | app error saat start | jalankan command manual di container |
| `unhealthy` | healthcheck gagal | cek endpoint healthcheck di dalam container |
| `Up` tapi 502 | port publish tidak cocok | `docker port <container>` vs `proxy_pass` |
| volume kosong setelah recreate | path salah / anonymous volume | bandingkan `docker inspect` mounts vs compose |

## 4. Perintah berbahaya (approval wajib)

```
docker compose down            # menghentikan app produksi
docker compose down -v         # MENGHAPUS VOLUME = kehilangan data
docker system prune -a         # menghapus image yang mungkin dipakai untuk rollback
docker volume rm <vol>
docker rm -f <container>       # mematikan tanpa urutan stop
```

Sebelum `prune`: pastikan image tag rollback masih ada (`docker images | grep <app>`).

## 5. Higiene compose

- Tag image eksplisit (`app:2026.12.01-a1b2c3`), **jangan** `latest` — tanpa tag,
  rollback tidak mungkin.
- `restart: unless-stopped` untuk service produksi.
- Healthcheck nyata (menyentuh DB), bukan sekadar `curl localhost`.
- `.env` dipisah dari compose file, `chmod 600`, tidak di-commit.
- Volume bernama (named volume) untuk data; bind mount untuk config.
- Log driver dengan rotasi (`max-size`, `max-file`) agar disk tidak penuh.