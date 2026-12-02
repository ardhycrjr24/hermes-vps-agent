---
name: fleet-backup
description: Use when creating or restoring encrypted fleet backups.
---

# Fleet Backup & Encrypted Snapshot (`hermes-backup`)

Gunakan kapabilitas ini saat membuat cadangan (snapshot) kondisi armada, memverifikasi integritas arsip, atau melakukan restore aman tanpa membocorkan token.

## Arsitektur Pemisahan Arsip (Partitioned Snapshot)

Untuk mematuhi prinsip **Zero Token Leakage**, snapshot selalu dipisahkan menjadi dua arsip:
1. **Safe Archive (`fleet_safe_*.tar.gz`):** Berisi berkas kode, `SOUL.md`, seluruh `skills/`, `scripts/`, `cron/`, `memories/`, dan riwayat `tasks/`. Arsip ini aman diunggah ke penyimpanan awan atau git.
2. **Secrets Archive (`fleet_secrets_*.tar.gz.enc`):** Berisi kredensial sensitif (`.env`, `auth.json`, dan `config.yaml`). Wajib dienkripsi dengan OpenSSL AES-256-CBC menggunakan passphrase atau dikunci izin berkasnya ke `chmod 0600`.
3. **Integritas Checksum (`SHA256SUMS`):** Validasi kriptografis sebelum pemulihan dilakukan.

## Perintah CLI (`hermes-backup`)

```bash
# 1. Buat snapshot baru terenkripsi (Disarankan untuk cold storage/off-site)
hermes-backup create --passphrase "KATA_SANDI_PILIHAN"

# 2. Buat snapshot lokal cepat (Owner-only chmod 0600)
hermes-backup create --no-encrypt

# 3. Lihat daftar seluruh snapshot yang tersimpan
hermes-backup list

# 4. Verifikasi keaslian dan integritas berkas snapshot
hermes-backup verify ~/.hermes/backups/snapshot_20260921_022631

# 5. Simulasi pemulihan (Dry-Run) tanpa mengubah sistem
hermes-backup restore ~/.hermes/backups/snapshot_20260921_022631 --dry-run

# 6. Pulihkan armada ke kondisi snapshot (membutuhkan konfirmasi)
hermes-backup restore ~/.hermes/backups/snapshot_20260921_022631 --passphrase "KATA_SANDI_PILIHAN"
```
