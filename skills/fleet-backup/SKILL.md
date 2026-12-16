---
name: fleet-backup
description: Use when creating or restoring encrypted fleet backups.
---

# Fleet Backup & Encrypted Snapshot (`hermes-backup`)

Use this capability when creating a backup (snapshot) of the fleet's state, verifying archive integrity, or performing a safe restore without leaking tokens.

## Partitioned Snapshot Architecture

To comply with the **Zero Token Leakage** principle, a snapshot is always split into two archives:
1. **Safe Archive (`fleet_safe_*.tar.gz`):** Contains code files, `SOUL.md`, all of `skills/`, `scripts/`, `cron/`, `memories/`, and the `tasks/` history. This archive is safe to upload to cloud storage or git.
2. **Secrets Archive (`fleet_secrets_*.tar.gz.enc`):** Contains sensitive credentials (`.env`, `auth.json`, and `config.yaml`). It must be encrypted with OpenSSL AES-256-CBC using a passphrase, or its file permissions locked down to `chmod 0600`.
3. **Checksum Integrity (`SHA256SUMS`):** Cryptographic validation before any restore is performed.

## CLI Commands (`hermes-backup`)

```bash
# 1. Create a new encrypted snapshot (recommended for cold storage/off-site)
hermes-backup create --passphrase "KATA_SANDI_PILIHAN"

# 2. Create a quick local snapshot (owner-only chmod 0600)
hermes-backup create --no-encrypt

# 3. List all stored snapshots
hermes-backup list

# 4. Verify the authenticity and integrity of the snapshot files
hermes-backup verify ~/.hermes/backups/snapshot_20260921_022631

# 5. Simulate a restore (dry run) without changing the system
hermes-backup restore ~/.hermes/backups/snapshot_20260921_022631 --dry-run

# 6. Restore the fleet to the snapshot state (requires confirmation)
hermes-backup restore ~/.hermes/backups/snapshot_20260921_022631 --passphrase "KATA_SANDI_PILIHAN"
```
