#!/usr/bin/env bash
# hostcheck.sh — read-only health snapshot of a Linux host.
#
# Two modes:
#   hostcheck.sh            full human report (diagnose)
#   hostcheck.sh --alert    ONLY breached thresholds; empty stdout = silent tick
#                           (use this with `hermes cron create --no-agent`)
#
# Read-only by design: no restart, no write, no sudo required.
# Exit code is always 0 so a cron tick never looks like a job failure.

set -uo pipefail
MODE="report"
[ "${1:-}" = "--alert" ] && MODE="alert"

DISK_WARN=${DISK_WARN:-85}
MEM_WARN=${MEM_WARN:-90}
LOAD_WARN=${LOAD_WARN:-4.0}
INODE_WARN=${INODE_WARN:-85}

problems=()
note() { problems+=("$*"); }

have() { command -v "$1" >/dev/null 2>&1; }

# ---------- collect ----------
host=$(hostname 2>/dev/null || echo unknown)
os=$(. /etc/os-release 2>/dev/null && echo "${PRETTY_NAME:-unknown}" || sw_vers -productName 2>/dev/null || echo "unknown")

load1=$(awk '{print $1}' /proc/loadavg 2>/dev/null)
[ -z "${load1:-}" ] && load1=$(sysctl -n vm.loadavg 2>/dev/null | awk '{print $2}')
load1=${load1:-0}
if awk -v l="$load1" -v w="$LOAD_WARN" 'BEGIN{exit !(l>w)}'; then
  note "LOAD ${load1} (> ${LOAD_WARN}) on ${host}"
fi

if have free; then
  mem_pct=$(free | awk '/^Mem:/ {printf "%d", $3*100/$2}')
  swap_pct=$(free | awk '/^Swap:/ {if ($2>0) printf "%d", $3*100/$2; else printf "0"}')
  [ "${mem_pct:-0}" -ge "$MEM_WARN" ] && note "RAM ${mem_pct}% on ${host} (swap ${swap_pct}%)"
fi

# df -P is the portable form; pseudo filesystems are filtered by source name
# here because BSD/macOS df has no -x flag.
skip_src() {
  case "$1" in devfs*|devtmpfs*|tmpfs*|udev*|overlay*|shm*|map*|none|proc|sysfs*) return 0 ;; esac
  return 1
}

disk_rows=""
while read -r src pct mount; do
  pct=${pct%\%}
  [ -z "$pct" ] && continue
  skip_src "$src" && continue
  [ "$mount" = "/dev" ] && continue
  disk_rows+="  ${pct}%  ${mount}  (${src})"$'\n'
  [ "$pct" -ge "$DISK_WARN" ] && note "DISK ${mount} ${pct}% full on ${host}"
done < <(df -P 2>/dev/null | awk 'NR>1 && NF>=6 {print $1, $5, $6}')

# Inode check is GNU df only (Linux target); BSD df has a different layout.
inode_rows=""
if df -Pi 2>/dev/null | head -1 | grep -q 'IUse%'; then
  while read -r src pct mount; do
    pct=${pct%\%}
    [ -z "$pct" ] && continue
    skip_src "$src" && continue
    inode_rows+="  ${pct}%  ${mount}"$'\n'
    [ "$pct" -ge "$INODE_WARN" ] && note "INODE ${mount} ${pct}% used on ${host}"
  done < <(df -Pi 2>/dev/null | awk 'NR>1 && NF>=6 {print $1, $5, $6}')
else
  inode_rows="  (n/a — df tanpa dukungan inode)"
fi

failed_units=""
if have systemctl; then
  failed_units=$(systemctl --failed --no-legend --no-pager 2>/dev/null | awk '{print $1}')
  while read -r u; do
    [ -n "$u" ] && note "SYSTEMD unit failed: ${u}"
  done <<< "$failed_units"
fi

docker_rows=""
if have docker && docker info >/dev/null 2>&1; then
  docker_rows=$(docker ps -a --format '{{.Names}}\t{{.Status}}' 2>/dev/null)
  while IFS=$'\t' read -r name status; do
    [ -z "$name" ] && continue
    case "$status" in
      Up*) : ;;
      *) note "CONTAINER not running: ${name} (${status})" ;;
    esac
  done <<< "$docker_rows"
  while read -r name; do
    health=$(docker inspect -f '{{if .State.Health}}{{.State.Health.Status}}{{end}}' "$name" 2>/dev/null)
    [ "$health" = "unhealthy" ] && note "CONTAINER unhealthy: ${name}"
  done <<< "$(docker ps --format '{{.Names}}' 2>/dev/null)"
fi

cert_rows=""
if have openssl; then
  for d in /etc/letsencrypt/live/*/cert.pem; do
    [ -e "$d" ] || continue
    end=$(openssl x509 -enddate -noout -in "$d" 2>/dev/null | cut -d= -f2)
    [ -z "$end" ] && continue
    days=$(( ( $(date -d "$end" +%s 2>/dev/null || echo 0) - $(date +%s) ) / 86400 ))
    cert_rows+="  ${days}d  ${d}"$'\n'
    [ "$days" -lt 14 ] && note "TLS cert expires in ${days}d: ${d}"
  done
fi

# ---------- output ----------
if [ "$MODE" = "alert" ]; then
  [ ${#problems[@]} -eq 0 ] && exit 0
  echo "⚠ HOST ALERT — ${host} ($(date '+%Y-%m-%d %H:%M %Z'))"
  printf '  - %s\n' "${problems[@]}"
  echo
  echo "Diagnosa: jalankan hostcheck.sh untuk laporan penuh, lalu cari insiden lama."
  exit 0
fi

echo "HOST      : ${host} — ${os}"
echo "UPTIME    : $(uptime -p 2>/dev/null || uptime | sed 's/^ *//')"
echo "LOAD      : ${load1} (warn > ${LOAD_WARN})"
have free && free -h | sed -n '1,3p'
echo
echo "-- disk --";  printf '%s' "${disk_rows:-  (n/a)}"
echo "-- inode --"; printf '%s' "${inode_rows:-  (n/a)}"
echo "-- systemd failed --"; echo "  ${failed_units:-none}"
echo "-- docker --"; echo "${docker_rows:-  (no docker or no permission)}"
echo "-- tls certs --"; printf '%s' "${cert_rows:-  (none found)}"
echo
if [ ${#problems[@]} -eq 0 ]; then
  echo "STATUS    : OK — tidak ada threshold yang dilewati"
else
  echo "STATUS    : ${#problems[@]} masalah"
  printf '  ! %s\n' "${problems[@]}"
fi
exit 0