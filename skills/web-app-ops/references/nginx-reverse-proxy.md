# Nginx Reverse Proxy & TLS

## 1. Peta gejala → penyebab

| Gejala | Kemungkinan penyebab | Bukti yang diambil |
|---|---|---|
| 502 Bad Gateway | upstream mati / port salah / socket permission | `error.log` baris "connect() failed", `ss -tulpn` |
| 504 Gateway Timeout | upstream lambat/hang, DB lock, worker habis | waktu respons upstream, `docker logs` |
| 413 Request Entity Too Large | `client_max_body_size` default 1m | ukuran upload, config server block |
| 403 Forbidden (statis) | permission file / SELinux / `try_files` salah | `ls -l` file, `error.log` |
| Redirect loop | Cloudflare SSL mode + certbot redirect | `curl -IL` melihat rantai 301 |
| `nginx: [emerg] ... duplicated` | dua server block untuk domain sama | `nginx -T \| grep server_name` |
| Site default muncul | belum ada `server_name` cocok / belum `sites-enabled` | `nginx -T` |

## 2. Baca config efektif (bukan file)

```
nginx -t                                  # validasi dulu, selalu
nginx -T | grep -n "server_name"          # config gabungan + nomor baris
nginx -T | sed -n '/server {/,/}/p'       # block server
ls -l /etc/nginx/sites-enabled/           # symlink apa yang aktif
```

Config efektif = hasil include + drop-in. Jangan menyimpulkan dari satu file saja.

## 3. Pola proxy yang aman

```nginx
server {
    listen 443 ssl http2;
    server_name domain.tld;

    client_max_body_size 20m;

    location / {
        proxy_pass http://127.0.0.1:3000;
        proxy_http_version 1.1;
        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;
        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto $scheme;
        proxy_read_timeout 60s;
    }
}
```

Kalau aplikasi di container: `proxy_pass http://<service>:<port>;` hanya valid bila
nginx berada di network Docker yang sama; kalau tidak, pakai `127.0.0.1:<published-port>`.

## 4. TLS

```
certbot --nginx -d domain.tld -d www.domain.tld        # menerbitkan + pasang
certbot renew --dry-run                                # uji perpanjangan
systemctl list-timers | grep certbot                   # pastikan timer aktif
openssl x509 -enddate -noout -in /etc/letsencrypt/live/domain.tld/cert.pem
```

- Sisa <14 hari: perpanjang sekarang, jangan menunggu.
- Port 80 harus tetap terbuka (HTTP-01 challenge). Kalau UFW aktif, pastikan
  `ufw allow 80,443/tcp` sudah ada **sebelum** mengaktifkan firewall.
- Setelah mengubah config: `nginx -t && systemctl reload nginx` (reload, bukan restart).

## 5. Yang butuh approval

- Mengubah/menghapus server block yang melayani domain produksi.
- Menghapus sertifikat atau folder `/etc/letsencrypt/live/*`.
- Membuka port baru di firewall.
- `nginx -s stop` (bukan reload).