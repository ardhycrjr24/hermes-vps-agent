---
name: ops-incident-memory
description: "Use when recording or recalling past ops incidents."
version: 1.0.0
author: Ardhy (ardhy95), Hermes Agent
license: MIT
platforms: [linux, macos]
metadata:
  hermes:
    tags: [ops, incident, memory, runbook, vps, sre, triage]
    category: devops
    related_skills: [vps-hardened-ops, remote-ssh-ops, memory-governance, fleet-backup]
---

# Ops Incident Memory Skill

Skill ini membuat agen operasional punya **ingatan insiden**: setiap masalah yang
pernah terjadi dicatat dalam format yang bisa dicari ulang, sehingga sesi berikutnya
bertanya "pernah kejadian ini?" sebelum mendiagnosa dari nol. Isinya hanya data
operasional (gejala, akar masalah, tindakan, pencegahan) — bukan log mentah dan bukan
secret.

## When to Use

- Sebelum mulai diagnosa insiden baru: cari dulu apakah gejalanya pernah tercatat.
- Setelah insiden selesai (atau setelah workaround dipasang): catat apa adanya.
- Saat audit rutin: cari gejala berulang yang menandakan tambalan sementara harus
  diganti perbaikan permanen.
- Saat menulis laporan mingguan ke Ardhy: ambil daftar insiden + status.

Jangan pakai untuk:
- Bug aplikasi yang sedang dikembangkan (itu tugas repo + issue tracker).
- Menyimpan log mentah, output `docker logs`, atau stack trace penuh — ringkas jadi
  gejala + akar masalah saja.
- Menyimpan kredensial, token, IP internal sensitif, atau data pribadi.

## Prerequisites

- Python 3.9+ (stdlib saja, tanpa dependensi).
- Direktori kerja insiden. Default resolve berurutan: `$OPS_INCIDENTS_DIR` →
  `$HERMES_HOME/workspace/incidents` → `~/.hermes/workspace/incidents`.

## How to Run

Script hidup di dalam skill; panggil dengan path relatif skill:

```
python3 scripts/incident.py add   --service <svc> --severity <low|medium|high|critical> \
                                  --signature "<gejala singkat>" --fix "<tindakan>" --body "<markdown>"
python3 scripts/incident.py find  "gejala yang sedang dihadapi"
python3 scripts/incident.py list
python3 scripts/incident.py recur
python3 scripts/incident.py index
```

Alur wajib: **`find` sebelum bertindak, `add` setelah selesai, `index` sudah otomatis
di setiap `add`.**

## Quick Reference

```
find  "502 setelah deploy"      # ranking insiden mirip + fix yang dulu dipakai
list                            # terbaru dulu
recur                           # signature muncul >1x → usul perbaikan permanen
add   --signature "..." --body "..."   # catat insiden baru, index ikut diperbarui
index                           # regenerate INCIDENTS.md setelah edit manual
```

## Procedure

### A. Sebelum diagnosa (Recall)

1. Jalankan `find "<gejala>"` dengan kata kunci gejala, bukan nama service saja.
2. **Criterion:** kalau ada skor cocok ≥2 token, baca file insiden itu dan sebutkan
   ke pengguna: "mirip insiden <tanggal>, dulu diperbaiki dengan <fix>".
3. Kalau fix lama masih valid, coba itu dulu sebelum investigasi baru — hemat waktu
   dan token. Kalau fix lama gagal, itu sinyal akar masalah belum tuntas.
4. Kalau tidak ada hasil, lanjut diagnosa normal (skill `vps-hardened-ops` untuk
   ritual safety-nya).

### B. Setelah insiden (Record)

1. Kumpulkan 5 field inti: `service`, `severity`, `signature`, `fix`, `status`.
2. `signature` harus berupa **gejala yang bisa dicari ulang**, bukan kalimat bebas:
   baik — "nginx 502 setelah deploy, php-fpm mati"; buruk — "server error kemarin".
   Signature jadi nama file, jadi kambuhnya masalah yang sama akan terlihat sebagai
   duplikat.
3. Body memakai struktur tetap: Gejala / Akar masalah / Tindakan / Pencegahan.
4. Jalankan `add`. Kalau script menolak karena nama file sudah ada (insiden identik
   di tanggal sama), pakai `--signature` yang lebih spesifik atau edit file yang ada.
5. **Criterion:** file baru muncul di `<root>/` dan barisnya masuk `INCIDENTS.md`.

### C. Eskalasi berulang (Recur)

1. Jalankan `recur` minimal sekali seminggu, atau setiap kali selesai menangani insiden.
2. Signature yang muncul ≥2x artinya tambalan sementara gagal. Laporkan ke Ardhy dengan
   format: gejala, jumlah kejadian, fix yang dipakai, usul perbaikan permanen.
3. **Criterion:** usul perbaikan permanen masuk sebagai keputusan/todo, bukan hanya
   catatan.

### D. Sinkronisasi ke knowledge base (opsional, disengaja)

Incident store di VPS adalah **sumber kebenaran operasional**. Vault Obsidian di Mac
adalah lapisan durable. Aturan:

1. Insiden rutin: cukup di VPS. Tidak perlu semua dikirim ke vault.
2. Insiden `severity: high|critical`, atau keputusan arsitektur yang lahir darinya →
   kirim ringkasan ke Zora (Telegram) dengan format template di
   `references/vault-incident-note.md`; Zora yang menulis ke vault
   (`20 - Areas/Hermes Fleet/` atau `00 - Inbox/`) sesuai Memory Gatekeeper.
3. Jangan duplikasi seluruh file insiden ke vault — cukup ringkasan + path sumber.

## Pitfalls

- Signature terlalu generik ("error", "down") membuat `find` dan `recur` tidak berguna.
  Gejala harus menyebut service + perilaku + pemicu.
- Menulis log mentah ke body membuat file cepat basi dan menyulitkan pencarian; ringkas
  jadi gejala + akar masalah.
- `--body` kosong akan menghasilkan skeleton yang harus diisi manual — jangan biarkan
  insiden tercatat tanpa akar masalah dan pencegahan.
- Dua insiden identik di tanggal yang sama akan bertabrakan nama file; ini disengaja
  supaya duplikat terlihat, bukan diam-diam menimpa data lama.
- Jangan pernah menaruh token, password, IP publik lengkap, atau kunci SSH di field
  mana pun. Kalau perlu merujuk, tulis lokasinya ("token di .env VPS"), bukan nilainya.
- `INCIDENTS.md` adalah file generated. Edit insiden di file masing-masing, lalu jalankan
  `index`; jangan edit tabel index langsung.

## Verification

- `list` menampilkan insiden yang baru dicatat, dengan tanggal yang benar.
- `find "<gejala>"` mengembalikan insiden lama dengan token cocok yang relevan.
- `recur` mendeteksi signature duplikat setelah dua insiden dengan gejala sama dicatat.
- `INCIDENTS.md` berisi satu baris per file insiden dan tanggal `updated` hari ini.
- Tidak ada nilai secret di file mana pun di dalam store (`search_files` untuk pola
  `token|password|secret|BEGIN .*PRIVATE KEY` sebelum commit).