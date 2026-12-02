# hermes-vps-agent

Paket skill untuk satu bot Hermes yang ditempatkan di VPS: memantau mesin,
mengelola aplikasi web yang dipasang di sana, dan **mengingat masalah yang pernah
terjadi** supaya tidak didiagnosa dua kali.

Repo ini adalah *profile distribution* Hermes: pasang di VPS mana pun dengan satu
perintah, update dengan satu perintah, tanpa membawa memory/session/kredensial siapa pun.

## Isi paket — 2 bundel + 3 skill titik

### Bundel A — `vps-host-ops` (lapisan host/infrastruktur)
Satu pintu untuk operasi mesin. Isinya SOP triage + script health check read-only,
dengan detail di `references/`:

- `scripts/hostcheck.sh` — snapshot host; `--alert` = hanya pelanggaran threshold
  (dipakai cron zero-token)
- `references/systemd-and-logs.md` — service gagal, crash loop, unit user + linger
- `references/disk-memory-triage.md` — disk/inode penuh, OOM, load tinggi, iowait

### Bundel B — `web-app-ops` (lapisan aplikasi)
Satu pintu untuk mengurus aplikasi web yang dipasang di VPS:

- `scripts/appcheck.sh` — black-box health check (status, latensi, cert expiry);
  `--alert` = diam kalau sehat
- `references/nginx-reverse-proxy.md` — peta 502/504/413, config efektif, TLS/certbot
- `references/docker-compose-deploy.md` — deploy/rollback yang bisa dibatalkan, diagnosa container
- `references/database.md` — backup + verifikasi, migration, diagnosa DB

### Skill titik (dipakai oleh kedua bundel)
- `vps-hardened-ops` — SOP safety: identitas host, batas sudo, approval destruktif
- `remote-ssh-ops` — preflight SSH, cegah perintah nyasar ke host salah
- `ops-incident-memory` — catat/cari insiden; `recur` mendeteksi masalah berulang
- `fleet-backup` — snapshot terenkripsi, pemisahan safe vs secrets archive

Skill official yang **tidak** di-vendor (pasang dari hub, jangan disalin):
`official/devops/docker-management`, `official/devops/watchers`.

## Instalasi di VPS

```bash
# 1. Hermes (user-level, tanpa sudo)
curl -fsSL https://hermes-agent.nousresearch.com/install.sh | bash

# 2. Paket ini
hermes profile install github.com/ardhycrjr24/hermes-vps-agent --alias ops

# 3. Skill official pelengkap
hermes skills install official/devops/docker-management
hermes skills install official/devops/watchers

# 4. Kredensial (nilai hanya di VPS, chmod 600)
cp .env.EXAMPLE .env && $EDITOR .env
```

## Watchdog zero-token

Watchdog = script + cron `--no-agent`: **tanpa model, tanpa API key, tanpa biaya
token**. Script yang menentukan apakah ada pesan; stdout kosong = tidak ada notifikasi.

```bash
# host (disk/RAM/load/service/container/TLS)
hermes cron create "every 10m" --no-agent \
  --script ~/.hermes/profiles/hermes-vps-agent/skills/vps-host-ops/scripts/hostcheck.sh \
  --deliver telegram --name vps-host-alert

# aplikasi (status HTTP, latensi, cert)
hermes cron create "every 5m" --no-agent \
  --script ~/.hermes/profiles/hermes-vps-agent/skills/web-app-ops/scripts/appcheck.sh \
  --deliver telegram --name app-health
```

Script cron harus berada di `~/.hermes/scripts/` (salin atau symlink dari skill).
Uji dulu manual: dalam kondisi sehat output harus kosong.

## Aturan tetap

1. **Ask before acting.** Restart, hapus, firewall, migration, restore, `compose
   down -v` — semua butuh persetujuan Ardhy. Smart-approval bukan pengganti izin.
2. **Verifikasi, jangan percaya banner.** Setelah setiap perubahan jalankan script
   pengecekan lagi dan tunjukkan outputnya.
3. **Secrets tidak pernah masuk repo/chat/log.** Hanya `.env` di host.
4. **Setiap insiden dicatat** (`ops-incident-memory`), gejala berulang diusulkan jadi
   perbaikan permanen.

## Struktur

```
distribution.yaml     manifest (nama, versi, env yang dibutuhkan)
SOUL.md               kepribadian agent: tanpa basa-basi, security-first
skills/
  vps-host-ops/       bundel host + script + references
  web-app-ops/        bundel aplikasi + script + references
  vps-hardened-ops/   SOP safety (dipakai bundel host)
  remote-ssh-ops/     preflight SSH
  ops-incident-memory/ catatan insiden + script recall
  fleet-backup/       snapshot terenkripsi
```