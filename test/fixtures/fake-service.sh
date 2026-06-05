#!/bin/sh
# Usage: fake-service.sh <mode> [port]
# stay-up [port]   : stay alive; if port given, run TCP listener (nc -l loop)
# exit-now         : exit immediately with code 1 (fast crash)
# exit-after-N     : run N seconds then exit with code 1 (slow crash)
mode="$1"; port="${2:-}"
case "$mode" in
  stay-up)
    if [ -n "$port" ]; then
      while :; do printf 'HTTP/1.1 200 OK\r\nContent-Length: 2\r\n\r\nok' | nc -l "$port" >/dev/null 2>&1 || sleep 0.2; done
    else
      while :; do sleep 3600; done
    fi ;;
  exit-now) exit 1 ;;
  exit-after-*) sleep "${mode#exit-after-}"; exit 1 ;;
  *) echo "bad mode" >&2; exit 2 ;;
esac
