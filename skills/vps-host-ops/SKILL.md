---
name: vps-host-ops
description: "Use when operating or triaging a Linux host/VPS."
version: 1.0.0
author: Ardhy (ardhy95), Hermes Agent
license: MIT
platforms: [linux, macos]
metadata:
  hermes:
    tags: [vps, host, systemd, disk, monitoring, triage, hardening]
    category: devops
    related_skills: [vps-hardened-ops, remote-ssh-ops, ops-incident-memory, fleet-backup]
---

# VPS Host Ops Skill (lapisan host/infrastruktur)

Bundel operasi tingkat **host**: kesehatan mesin, service systemd, disk/memori,
firewall, akses SSH, dan backup. Tidak mengurus aplikasi web itu sendiri — itu
`web-app-ops`. Semua langkah di sini read-only dulu; tindakan yang mengubah state
butuh approval eksplisit.

## When to Use

- Cek kondisi host: load, RAM, disk, inode, container mati, service gagal.
- Service systemd tidak mau start atau restart loop.
- Disk penuh / inode habis / OOM killer aktif.
- Mau pasang watchdog otomatis yang kirim alert ke Telegram tanpa biaya token.
- Sebelum deploy aplikasi: pastikan host-nya sehat dan ada ruang disk.

Jangan pakai untuk:
- Konfigurasi nginx, TLS, atau container aplikasi → `web-app-ops`.
- Hardening pertama kali (UFW, sshd, sudo policy) → `vps-hardened-ops` (SOP lengkap
  + aturan approval).
- Menyimpan temuan insiden → `ops-incident-memory`.

## Prerequisites

- Akses SSH key-only yang sudah terverifikasi: `ssh -o BatchMode=yes <user>@<host> true`
  mengembalikan exit 0 tanpa prompt. Kalau gagal, ikuti `remote-ssh-ops` (preflight)
  dulu — jangan menebak host.
- `bash` + `curl` + `openssl` di host. Docker opsional (kalau ada container).
- Tidak butuh sudo untuk `hostcheck.sh`. Tindakan yang butuh sudo harus lewat
  persetujuan Ardhy.

## How to Run

```
bash scripts/hostcheck.sh            # laporan penuh (dipakai saat diagnosa)
bash scripts/hostcheck.sh --alert    # hanya pelanggaran threshold; diam = sehat
```

Threshold bisa dioverride lewat env saat dipanggil dari cron:

```
DISK_WARN=90 MEM_WARN=85 LOAD_WARN=4 bash scripts/hostcheck.sh --alert
```

Pasang sebagai watchdog zero-token di host:

```
hermes cron create "every 10m" --no-agent --script hostcheck.sh \
  --deliver telegram --name vps-host-alert
```

## Quick Reference

```
ssh <user>@<host> 'hostname; uptime; df -h; free -h'     # snapshot manual
systemctl --failed --no-legend                            # unit gagal
systemctl status <unit> --no-pager -l                     # status detail
journalctl -u <unit> -n 80 --no-pager                     # log unit
systemctl restart <unit>                                  # BUTUH APPROVAL
ss -tulpn                                                 # port listen
docker ps -a --format '{{.Names}}\t{{.Status}}'           # container
```

## Procedure

### A. Triage host (urutan tetap)

1. `bash scripts/hostcheck.sh` — satu perintah, semua sinyal dasar.
2. **Criterion:** setiap masalah yang muncul di baris `STATUS` punya satu hipotesis
   penyebab sebelum tindakan apa pun.
3. Cek `ops-incident-memory`: `python3 ../ops-incident-memory/scripts/incident.py find "<gejala>"`.
   Kalau pernah terjadi, baca fix lamanya lebih dulu.
4. Baru masuk ke reference yang cocok:
   - service gagal / restart loop → `references/systemd-and-logs.md`
   - disk/inode penuh, OOM, load tinggi → `references/disk-memory-triage.md`
   - host tidak bisa diakses / SSH bermasalah → skill `remote-ssh-ops`
5. Setelah selesai: catat insidennya (`ops-incident-memory`), lalu verifikasi ulang
   dengan `hostcheck.sh`.

### B. Tindakan yang mengubah state

1. Sebutkan perintah persisnya ke Ardhy dan tunggu persetujuan (restart, stop, UFW
   enable, hapus file, prune docker, edit unit).
2. Jalankan **satu perintah per langkah**, verifikasi prompt/hostname tiap kali.
3. **Criterion:** setelah tindakan, jalankan `hostcheck.sh` lagi dan tunjukkan
   perubahannya — bukan klaim "sudah normal".

### C. Watchdog

1. Uji dulu manual: `bash scripts/hostcheck.sh --alert` saat kondisi sehat harus
   menghasilkan stdout kosong.
2. Pasang cron `--no-agent` (nol token, tanpa model). Script = pesannya.
3. Verifikasi: `hermes cron list` menampilkan job aktif dengan deliver `telegram`,
   dan sekali test alert benar-benar terkirim (picu dengan threshold rendah).

## Pitfalls

- `/dev`, `tmpfs`, `overlay` sering 100% terpakai dan **bukan** masalah; script sudah
  memfilternya. Jangan menambal alert untuk filesystem semu.
- Load tinggi di VPS kecil bisa berarti disk I/O lambat (bukan CPU); cek `iostat`/
  `%iowait` sebelum menyimpulkan aplikasi bersalah.
- `systemctl restart` pada service yang sedang menulis data bisa memicu korupsi —
  cek dulu apakah ada transaksi/migration berjalan.
- Inode habis (bukan disk) gejalanya "disk masih lega tapi tidak bisa tulis file";
  pakai `df -Pi`. Di BSD/macOS angka inode tidak sebanding — script menandainya n/a.
- `df -x` tidak portabel (BSD tidak punya); script memfilter lewat nama source.
- Container mati bisa jadi **gejala** disk penuh, bukan sebab — selalu cek host dulu.
- Watchdog yang mengirim pesan tiap tick akan jadi noise. Default-nya diam kecuali
  threshold dilewati; jangan menambahkan "heartbeat OK" ke stdout.

## Verification

- `hostcheck.sh` exit 0 dan menampilkan `STATUS : OK` pada host sehat.
- `hostcheck.sh --alert` mengeluarkan stdout kosong pada host sehat (bukti siap cron).
- Saat threshold dilewati (mis. `LOAD_WARN=1`), `--alert` mencetak blok alert dengan
  hostname + alasan.
- `systemctl --failed` kosong setelah tindakan perbaikan, dan `hostcheck.sh` berikutnya
  tidak lagi mencantumkan unit tersebut.