---
name: web-app-ops
description: "Use when deploying or fixing a web app on a VPS."
version: 1.0.0
author: Ardhy (ardhy95), Hermes Agent
license: MIT
platforms: [linux, macos]
metadata:
  hermes:
    tags: [web, deploy, nginx, tls, docker, compose, database, healthcheck, rollback]
    category: devops
    related_skills: [vps-host-ops, ops-incident-memory, docker-management]
---

# Web App Ops Skill (lapisan aplikasi)

Bundel operasi untuk **aplikasi web yang dipasang di VPS**: reverse proxy & TLS,
container/compose, deploy, rollback, health check, dan database. Berbeda dari
`vps-host-ops` yang mengurus mesinnya; di sini fokusnya aplikasi dan trafiknya.

## When to Use

- Aplikasi tidak bisa diakses (502/504/connection refused/timeout).
- Mau deploy versi baru, atau harus rollback ke versi sebelumnya.
- Sertifikat TLS mau habis atau HTTPS error.
- Restart container, ganti env, atau jalankan migration.
- Menyiapkan health check otomatis (bot yang memantau endpoint sendiri).

Jangan pakai untuk:
- Host penuh/kehabisan disk, service systemd gagal, load tinggi → `vps-host-ops`.
- Hardening server pertama kali (firewall, sshd) → `vps-hardened-ops`.
- Menyimpan pelajaran insiden → `ops-incident-memory`.

## Prerequisites

- Host sudah bisa diakses dan sehat (`vps-host-ops` → `hostcheck.sh` OK).
- Tahu stack-nya: nginx/Caddy sebagai proxy? Docker Compose? systemd? MySQL/Postgres?
  Kalau belum, periksa dulu: `docker ps`, `systemctl list-units --type=service --state=running`,
  `ss -tulpn`.
- `.env` produksi ada di host dengan `chmod 600`; nilainya tidak pernah ditulis di
  chat, log, atau commit.
- URL health check yang boleh diakses tanpa auth.

## How to Run

```
bash scripts/appcheck.sh https://domain/health https://domain/     # laporan
bash scripts/appcheck.sh --alert https://domain/health             # diam = sehat
```

Sebagai pemantau zero-token (nol model, nol API):

```
hermes cron create "every 5m" --no-agent --script appcheck.sh \
  --deliver telegram --name app-health
```

## Quick Reference

```
docker compose ps                        # status service
docker compose logs --tail=80 <svc>      # log container
docker compose up -d --no-deps <svc>     # restart satu service saja
curl -I https://domain                   # header + status
curl -s -o /dev/null -w '%{http_code} %{time_total}\n' https://domain
nginx -t && systemctl reload nginx        # tes config sebelum reload
tail -50 /var/log/nginx/error.log         # error upstream
```

## Procedure

### A. Diagnosa "situs tidak bisa dibuka"

1. Klasifikasi gejalanya dulu dengan `appcheck.sh` — unreachable, 5xx, atau lambat.
2. Petakan lapisan berurutan, jangan lompat:
   DNS → TCP/port → TLS → proxy (nginx) → aplikasi → database
3. Tiap lapisan punya bukti sendiri:
   - `dig +short domain` (DNS)
   - `ss -tulpn | grep :443` (port listen)
   - `curl -Iv https://domain` (TLS handshake)
   - `/var/log/nginx/error.log` (proxy → upstream)
   - `docker compose ps` / `journalctl -u <app>` (aplikasi)
   - `mysqladmin ping` / log DB (database)
4. Cek `ops-incident-memory` sebelum menduga-duga: `incident.py find "<gejala>"`.
5. Reference sesuai lapisan: `references/nginx-reverse-proxy.md`,
   `references/docker-compose-deploy.md`, `references/database.md`.

### B. Deploy versi baru

1. Prasyarat: host sehat, ada backup/snapshot, image/tag baru sudah dibuild.
2. Ikuti `references/docker-compose-deploy.md`: pull image → migration (langkah
   terpisah & bisa dibatalkan) → start → health check → baru switch trafik.
3. **Criterion:** `appcheck.sh` hijau pada URL produksi **sebelum** menyatakan selesai.
4. Kalau gagal: rollback ke tag sebelumnya (bukan menghapus volume).

### C. Rollback

1. `docker compose up -d --no-deps <svc>` dengan `TAG=<versi-lama>`.
2. Migration **tidak** otomatis dibalik — putuskan sadar-sadar, dan catat.
3. Verifikasi dengan `appcheck.sh`, lalu catat insiden + penyebabnya.

## Pitfalls

- 502 hampir selalu berarti proxy hidup tapi upstream mati — bukan nginx yang salah
  config. Cek container/aplikasi dulu.
- 504 = upstream lambat/hang, biasanya DB lock atau worker habis; jangan menaikkan
  `proxy_read_timeout` sebagai solusi pertama.
- Jangan pernah `docker compose down -v` untuk "membersihkan" — itu menghapus volume
  dan data. Butuh approval eksplisit.
- Migration yang jalan otomatis saat container start menyulitkan rollback. Jalankan
  terpisah dan bisa diulang (idempoten).
- `systemctl reload nginx` hanya aman setelah `nginx -t` lolos.
- Certbot bisa membuat redirect loop saat proxy Cloudflare aktif; tes `curl -I` end to
  end, bukan hanya dari dalam server.
- Health check yang mengembalikan 200 walau DB mati adalah health check palsu; pakai
  endpoint yang benar-benar menyentuh dependency.
- Menyimpan `.env` di repo/git = kebocoran kredensial. Nilai hanya di host, `chmod 600`.

## Verification

- `appcheck.sh <url>` menampilkan status 2xx/3xx dengan waktu respons wajar.
- `appcheck.sh --alert <url>` menghasilkan stdout kosong saat sehat.
- `docker compose ps` semua service `Up` (dan `healthy` kalau ada healthcheck).
- `nginx -t` OK dan `curl -I` mengembalikan header dari aplikasi, bukan halaman default.
- Rollback terbukti bisa: tag lama masih ada dan start bersih.