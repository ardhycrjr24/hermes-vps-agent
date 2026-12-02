# Disk, Memory & Load Triage

Urutan diagnosa saat `hostcheck.sh` melaporkan DISK / RAM / LOAD. Tujuan: temukan
**pemakan ruang** sebelum menghapus apa pun.

## 1. Disk penuh

```
df -h                                   # partisi mana
df -Pi                                  # inode habis? (Linux)
du -xh --max-depth=1 / 2>/dev/null | sort -h | tail -15
journalctl --disk-usage                 # log systemd
docker system df                        # image/container/volume
```

Kandidat pemakan yang sering di VPS:
- `/var/log` (journal tanpa batas) — benahi dengan `journalctl --vacuum-size=200M`
  (ini menghapus log, **butuh approval**)
- `/var/lib/docker` — image lama, build cache, volume yatim
- `/var/lib/mysql` atau volume database — jangan disentuh tanpa rencana backup
- file log aplikasi tanpa logrotate
- `/tmp` berisi file deploy lama

Aturan: `du` dulu, baru hapus. Jangan pernah `rm -rf` direktori yang belum dijelaskan
isinya. Prefer `mv` ke `.disabled-<tanggal>` untuk file yang mencurigakan.

## 2. Inode habis (disk masih lega)

Gejala: `No space left on device` padahal `df -h` aman.

```
df -Pi | sort -k5 -n | tail
find <dir> -xdev -type f | wc -l
find <dir> -xdev -type d -name 'session*' -o -name 'cache*' | head
```

Biasanya ribuan file kecil: session/cache/temp file aplikasi. Solusinya pembersihan
terjadwal + rotasi, bukan menghapus manual berulang.

## 3. RAM habis / OOM

```
free -h
ps -eo pid,ppid,rss,comm --sort=-rss | head -12
journalctl -k --since "1 hour ago" | grep -iE 'oom|killed process'
dmesg -T 2>/dev/null | grep -i oom | tail
```

Kalau ada OOM: naikkan batas memori container (`mem_limit`) atau turunkan worker
(php-fpm `pm.max_children`, gunicorn `--workers`, node `--max-old-space-size`).
Menambah swap boleh sebagai peredam, bukan solusi.

## 4. Load tinggi

```
uptime
vmstat 1 5          # kolom wa (iowait) vs us/sy
iostat -x 1 3       # %util per disk (butuh sysstat)
```

- `us`/`sy` tinggi → CPU benar-benar sibuk (proses berat, loop, build)
- `wa` tinggi → I/O lambat; sering di VPS dengan disk network-based
- load tinggi + CPU rendah + wa tinggi → cari proses I/O: `iotop -o` (kalau ada)

## 5. Urutan tindakan

1. Identifikasi pemakan ruang/proses dengan bukti angka.
2. Laporkan ke Ardhy: apa, sebesar apa, dampaknya, opsi (hapus/rotate/pindah).
3. Setelah approval: jalankan satu perintah, ukur ulang dengan perintah yang sama.
4. Tambahkan pencegahan permanen (logrotate, batas journal, `docker system prune`
   terjadwal) dan catat di `ops-incident-memory`.