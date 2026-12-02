# Template: Ringkasan Insiden untuk Vault Obsidian

Dipakai hanya untuk insiden `severity: high|critical` atau insiden yang melahirkan
keputusan arsitektur. Dikirim dari VPS ke Zora (Telegram), lalu Zora menulis note ini
ke vault sesuai Memory Gatekeeper. Sesuaikan folder tujuan: `20 - Areas/Hermes Fleet/`
kalau menyangkut armada, `00 - Inbox/` kalau ragu.

Sumber kebenaran teknis tetap di VPS: `<incident-root>/<file>.md`.

```markdown
---
title: Insiden <YYYY-MM-DD> — <gejala singkat>
date: YYYY-MM-DD
tags: [insiden, ops, <service>]
project: SIMA
status: resolved
updated: YYYY-MM-DD
---

# Insiden <YYYY-MM-DD> — <gejala singkat>

**Service:** <nama> · **Severity:** <low|medium|high|critical> · **Durasi:** <menit/jam>

## Gejala
<1-3 baris, apa yang terlihat pengguna/monitor>

## Akar masalah
<penyebab sebenarnya, bukan gejalanya>

## Tindakan
<yang benar-benar dijalankan, termasuk yang gagal>

## Pencegahan
<perubahan permanen yang mencegah kambuh, atau "belum ada — perlu keputusan">

## Referensi
- Detail lengkap: `~/.hermes/workspace/incidents/<file>.md` (di VPS)
- Terkait: [[SOP ...]] / [[SIMA]]
```

Aturan: tidak ada token/password/IP lengkap; kalau perlu merujuk kredensial, tulis
lokasinya saja. Jangan copy log mentah.