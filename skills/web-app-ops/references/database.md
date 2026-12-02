# Database: Backup, Migration, Diagnosa

Berlaku untuk MySQL/MariaDB dan PostgreSQL. Semua operasi yang menyentuh data
punya satu aturan: **backup dulu, verifikasi backup bisa dibaca, baru bertindak.**

## 1. Diagnosa "aplikasi error tapi container hidup"

```
# MySQL/MariaDB
mysqladmin ping -h 127.0.0.1 -u <user> -p          # prompt password, jangan di CLI
mysql -e "SHOW PROCESSLIST;"                        # query menggantung / lock
mysql -e "SHOW ENGINE INNODB STATUS\G" | head -40   # deadlock terakhir
df -h /var/lib/mysql                                # disk DB penuh = error tulis

# PostgreSQL
pg_isready -h 127.0.0.1
psql -c "select pid, state, wait_event_type, left(query,60) from pg_stat_activity;"
```

Pola umum:
- `Too many connections` → koneksi bocor di app (connection pool) atau `max_connections`
  kecil; perbaiki pool, jangan hanya menaikkan batas.
- `Deadlock found` → urutan lock tidak konsisten; perbaiki query/transaksi.
- `Disk full` → tabel tidak bisa menulis; bersihkan binlog/lama **setelah** backup.
- `Can't connect ... (111)` → DB mati atau hanya listen di socket/loopback.

## 2. Backup yang benar

```
# MySQL: konsisten, tanpa lock panjang
mysqldump --single-transaction --quick --routines --triggers \
  -u <user> -p <db> | gzip > /var/backups/<db>-$(date +%F-%H%M).sql.gz

# PostgreSQL
pg_dump -Fc <db> > /var/backups/<db>-$(date +%F-%H%M).dump

# verifikasi arsip bisa dibaca (WAJIB, bukan opsional)
gzip -t /var/backups/<file>.sql.gz && echo "arsip utuh"
gzip -dc /var/backups/<file>.sql.gz | head -5      # ada isinya?
```

Simpan di luar volume database (host atau object storage). Backup yang tinggal di
volume yang sama bukan backup. Retensi: harian 7, mingguan 4.

Restore drill (ke DB sementara, bukan produksi):

```
mysql -e "CREATE DATABASE drill;"
gzip -dc <file>.sql.gz | mysql drill
mysql -e "SELECT COUNT(*) FROM drill.<tabel_utama>;"
mysql -e "DROP DATABASE drill;"        # butuh approval
```

## 3. Migration

1. Backup + verifikasi dulu.
2. Jalankan migration sebagai langkah terpisah (bukan auto saat container start):
   `docker compose run --rm app <migrate>`.
3. Catat versi skema sebelum/sesudah; simpan di catatan deploy.
4. Rollback aplikasi **tidak** membalik skema. Kalau migration destruktif
   (`DROP COLUMN`, rename), siapkan rollback script atau backup restore plan.

## 4. Yang butuh approval eksplisit

- `DROP DATABASE`, `TRUNCATE`, `DELETE` tanpa `WHERE`.
- Restore ke database produksi.
- Mengubah `max_connections`, buffer pool, atau config DB lain di produksi.
- Menghapus file backup/binlog.
- `docker compose down -v` pada service DB (menghapus volume data).