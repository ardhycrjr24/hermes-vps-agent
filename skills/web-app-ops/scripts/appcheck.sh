#!/usr/bin/env bash
# appcheck.sh — black-box health check for a deployed web app.
#
# Usage:
#   appcheck.sh https://example.com/health  [more urls...]
#   appcheck.sh --alert https://example.com/health
#
# --alert  print NOTHING when everything is healthy (silent cron tick); on failure
#          print a short alert block for Telegram delivery.
#
# Checks per URL: DNS/TCP/TLS reachability, HTTP status, total time, cert expiry.
# Read-only: only GET requests, never POST, no auth headers, no state change.

set -uo pipefail
MODE="report"
if [ "${1:-}" = "--alert" ]; then MODE="alert"; shift; fi
[ $# -eq 0 ] && { echo "usage: appcheck.sh [--alert] <url> [url...]" >&2; exit 2; }

TIMEOUT=${TIMEOUT:-15}
SLOW_MS=${SLOW_MS:-3000}
CERT_WARN_DAYS=${CERT_WARN_DAYS:-14}
problems=()
rows=""

host_of() { sed -E 's#^[a-z]+://##; s#/.*$##; s#:.*$##' <<< "$1"; }

for url in "$@"; do
  read -r code time_total <<< "$(curl -sS -o /dev/null -m "$TIMEOUT" \
      -w '%{http_code} %{time_total}' "$url" 2>/dev/null || echo "000 0")"
  ms=$(awk -v t="${time_total:-0}" 'BEGIN{printf "%d", t*1000}')
  h=$(host_of "$url")

  if [ "$code" = "000" ]; then
    problems+=("UNREACHABLE ${url} (DNS/TCP/TLS gagal dalam ${TIMEOUT}s)")
    printf -v row '  %-4s  %-6s %6sms  %s %s\n' "FAIL" "down" "0" "$url" "-"
    rows+="$row"
    continue
  fi
  case "$code" in
    2*|3*) ;;
    5*) problems+=("HTTP ${code} ${url} — server error, cek log aplikasi/upstream") ;;
    4*) problems+=("HTTP ${code} ${url} — dicek tanpa auth; pastikan endpoint publik memang begini") ;;
  esac
  [ "$ms" -gt "$SLOW_MS" ] && problems+=("SLOW ${url} ${ms}ms (> ${SLOW_MS}ms)")

  cert=""
  if [ "${url%%://*}" = "https" ] && command -v openssl >/dev/null 2>&1; then
    end=$(echo | timeout 10 openssl s_client -servername "$h" -connect "${h}:443" 2>/dev/null \
          | openssl x509 -noout -enddate 2>/dev/null | cut -d= -f2)
    if [ -n "$end" ]; then
      days=$(( ( $(date -d "$end" +%s 2>/dev/null || date -j -f "%b %d %T %Y %Z" "$end" +%s 2>/dev/null || echo 0) - $(date +%s) ) / 86400 ))
      cert="cert ${days}d"
      [ "$days" -lt "$CERT_WARN_DAYS" ] && problems+=("TLS ${h} expires in ${days}d")
    fi
  fi
  printf -v row '  %-4s  %-6s %6sms  %s %s\n' "$code" "ok" "$ms" "$url" "$cert"
  rows+="$row"
done

if [ "$MODE" = "alert" ]; then
  [ ${#problems[@]} -eq 0 ] && exit 0
  echo "⚠ APP ALERT — $(date '+%Y-%m-%d %H:%M %Z')"
  printf '  - %s\n' "${problems[@]}"
  echo
  echo "Langkah: cek container (docker ps), lalu nginx error log, lalu insiden lama (incident.py find)."
  exit 0
fi

echo "APP CHECK — $(date '+%Y-%m-%d %H:%M %Z')"
printf '%s' "$rows"
if [ ${#problems[@]} -eq 0 ]; then
  echo "STATUS    : OK"
else
  echo
  echo "STATUS    : ${#problems[@]} masalah"
  printf '  ! %s\n' "${problems[@]}"
fi
exit 0