# Systemd & Log Triage

Referensi ini dipakai saat `systemctl --failed` tidak kosong, atau service
restart-loop. Semua read-only dulu; restart butuh approval.

## 1. Baca kondisi sebenarnya

```
systemctl status <unit> --no-pager -l
systemctl show <unit> -p Restart -p NRestarts -p ExecStart -p User -p WorkingDirectory -p Environment
systemctl list-units --state=failed --no-legend
journalctl -u <unit> -n 100 --no-pager            # 100 baris terakhir
journalctl -u <unit> --since "30 min ago" -p err  # hanya error
```

Yang dicari, berurutan:
1. `Active:` → `failed` / `activating (auto-restart)` / `inactive (dead)`
2. `NRestarts` tinggi → crash loop, bukan sekadar berhenti sekali
3. `Main PID` 0 → proses tidak pernah jalan (masalah ExecStart/permission/config)
4. Baris error terakhir **sebelum** exit — biasanya penyebab, sisanya akibat

## 2. Pola penyebab yang sering

| Gejala | Cek | Catatan |
|---|---|---|
| `status=203/EXEC` | path `ExecStart`, permission, shebang | binary tidak ada / tidak executable |
| `status=226/NAMESPACE` | `ProtectSystem`, `ReadWritePaths` | unit terlalu membatasi dirinya |
| `status=1/FAILURE` cepat | config app tidak valid | jalankan binary manual di foreground |
| `activating (auto-restart)` terus | `Restart=always` + crash | matikan dulu: `systemctl stop`, baru debug |
| `address already in use` | `ss -tulpn \| grep :<port>` | proses lama masih hidup / port dipakai lain |
| `Permission denied` saat start | `User=`, kepemilikan dir data | jangan perbaiki dengan chmod 777 |
| exit setelah beberapa menit | OOM killer: `journalctl -k \| grep -i oom` | lihat `disk-memory-triage.md` |

## 3. Urutan tindakan aman

1. Kalau restart-loop: `systemctl stop <unit>` dulu supaya log berhenti berputar.
2. Jalankan perintah `ExecStart` secara manual di foreground (sebagai user yang sama
   dari `systemctl show -p User`). Error asli biasanya muncul di sini.
3. Perbaiki penyebab, bukan gejalanya (jangan hanya menaikkan `RestartSec`).
4. `systemctl daemon-reload` kalau unit file berubah, lalu `start`.
5. Verifikasi: `systemctl is-active`, `systemctl --failed`, dan endpoint/health check
   aplikasinya (`web-app-ops`).

## 4. Unit user (tanpa root)

Hermes gateway di VPS umumnya systemd **user** unit:

```
systemctl --user status hermes-gateway
systemctl --user restart hermes-gateway
loginctl show-user <user> -p Linger     # harus yes agar hidup setelah logout
```

`loginctl enable-linger <user>` butuh sudo → minta approval Ardhy. Tanpa linger,
service mati saat sesi SSH terakhir ditutup — penyebab klasik "bot jalan lalu hilang".

## 5. Yang tidak boleh dilakukan tanpa approval

- `systemctl disable`, `mask`, atau menghapus unit.
- `journalctl --vacuum-*` (menghapus log bukti).
- `systemctl restart` pada database/aplikasi yang sedang melayani transaksi.
- Mengubah unit file yang mengatur service always-on (firewall, sshd, fail2ban).