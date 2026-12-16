# Nginx Reverse Proxy & TLS

## 1. Symptom → cause map

| Symptom | Likely cause | Evidence to collect |
|---|---|---|
| 502 Bad Gateway | upstream dead / wrong port / socket permission | `error.log` line "connect() failed", `ss -tulpn` |
| 504 Gateway Timeout | upstream slow/hung, DB lock, workers exhausted | upstream response time, `docker logs` |
| 413 Request Entity Too Large | `client_max_body_size` defaults to 1m | upload size, server block config |
| 403 Forbidden (static) | file permission / SELinux / wrong `try_files` | `ls -l` on the file, `error.log` |
| Redirect loop | Cloudflare SSL mode + certbot redirect | `curl -IL` to see the 301 chain |
| `nginx: [emerg] ... duplicated` | two server blocks for the same domain | `nginx -T \| grep server_name` |
| Default site appears | no matching `server_name` / not in `sites-enabled` | `nginx -T` |

## 2. Read the effective config (not the file)

```
nginx -t                                  # validate first, always
nginx -T | grep -n "server_name"          # merged config + line numbers
nginx -T | sed -n '/server {/,/}/p'       # server block
ls -l /etc/nginx/sites-enabled/           # which symlinks are active
```

Effective config = the result of includes + drop-ins. Do not draw conclusions from a single file.

## 3. Safe proxy pattern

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

If the app runs in a container: `proxy_pass http://<service>:<port>;` is only valid when
nginx is on the same Docker network; otherwise use `127.0.0.1:<published-port>`.

## 4. TLS

```
certbot --nginx -d domain.tld -d www.domain.tld        # issue + install
certbot renew --dry-run                                # test the renewal
systemctl list-timers | grep certbot                   # make sure the timer is active
openssl x509 -enddate -noout -in /etc/letsencrypt/live/domain.tld/cert.pem
```

- Fewer than 14 days left: renew now, do not wait.
- Port 80 must stay open (HTTP-01 challenge). If UFW is active, make sure
  `ufw allow 80,443/tcp` is present **before** enabling the firewall.
- After changing config: `nginx -t && systemctl reload nginx` (reload, not restart).

## 5. What requires approval

- Changing/deleting a server block that serves a production domain.
- Deleting certificates or the `/etc/letsencrypt/live/*` folder.
- Opening a new port in the firewall.
- `nginx -s stop` (instead of reload).