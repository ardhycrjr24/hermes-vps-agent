# Database: Backup, Migration, Diagnostics

Applies to MySQL/MariaDB and PostgreSQL. Every operation that touches data
has one rule: **back up first, verify the backup is readable, only then act.**

## 1. Diagnosing "the app errors but the container is alive"

```
# MySQL/MariaDB
mysqladmin ping -h 127.0.0.1 -u <user> -p          # password prompt, never on the CLI
mysql -e "SHOW PROCESSLIST;"                        # hanging query / lock
mysql -e "SHOW ENGINE INNODB STATUS\G" | head -40   # most recent deadlock
df -h /var/lib/mysql                                # full DB disk = write errors

# PostgreSQL
pg_isready -h 127.0.0.1
psql -c "select pid, state, wait_event_type, left(query,60) from pg_stat_activity;"
```

Common patterns:
- `Too many connections` → a connection leak in the app (connection pool) or a small
  `max_connections`; fix the pool, do not just raise the limit.
- `Deadlock found` → inconsistent lock ordering; fix the query/transaction.
- `Disk full` → the table cannot write; clean up binlogs/old data **after** a backup.
- `Can't connect ... (111)` → the DB is down or only listening on a socket/loopback.

## 2. A correct backup

```
# MySQL: consistent, without a long lock
mysqldump --single-transaction --quick --routines --triggers \
  -u <user> -p <db> | gzip > /var/backups/<db>-$(date +%F-%H%M).sql.gz

# PostgreSQL
pg_dump -Fc <db> > /var/backups/<db>-$(date +%F-%H%M).dump

# verify the archive is readable (MANDATORY, not optional)
gzip -t /var/backups/<file>.sql.gz && echo "arsip utuh"
gzip -dc /var/backups/<file>.sql.gz | head -5      # does it have content?
```

Store it outside the database volume (host or object storage). A backup that sits on
the same volume is not a backup. Retention: 7 daily, 4 weekly.

Restore drill (to a temporary DB, not production):

```
mysql -e "CREATE DATABASE drill;"
gzip -dc <file>.sql.gz | mysql drill
mysql -e "SELECT COUNT(*) FROM drill.<main_table>;"
mysql -e "DROP DATABASE drill;"        # requires approval
```

## 3. Migration

1. Back up and verify first.
2. Run the migration as a separate step (not automatically at container start):
   `docker compose run --rm app <migrate>`.
3. Record the schema version before/after; keep it in the deploy notes.
4. An application rollback does **not** reverse the schema. If the migration is destructive
   (`DROP COLUMN`, rename), prepare a rollback script or a backup restore plan.

## 4. What requires explicit approval

- `DROP DATABASE`, `TRUNCATE`, `DELETE` without `WHERE`.
- Restoring into a production database.
- Changing `max_connections`, the buffer pool, or any other DB config in production.
- Deleting backup/binlog files.
- `docker compose down -v` on the DB service (deletes the data volume).