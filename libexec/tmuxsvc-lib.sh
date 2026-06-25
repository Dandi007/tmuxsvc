#!/bin/sh
# tmuxsvc-lib.sh — shared library. POSIX sh. Sourced by all bin/ entrypoints.

: "${SVC_CONFIG_DIR:=$HOME/.config/svc/services.d}"
: "${SVC_GLOBAL_ENV:=$HOME/.config/svc/env}"
: "${SVC_LOG_DIR:=$HOME/.local/var/log/svc}"
: "${SVC_RUN_DIR:=$HOME/.local/var/run/svc}"
: "${SVC_TMUX_SOCKET:=}"

# shellcheck disable=SC2034
SCHEMA_KEYS="CMD HEALTH DIR PRIORITY LOG HEALTH_TIMEOUT HEALTH_INITIAL_DELAY HEALTH_RETRIES RESTART_BACKOFF MAX_FAST_CRASHES"

tmux_c() {
  if [ -n "$SVC_TMUX_SOCKET" ]; then tmux -L "$SVC_TMUX_SOCKET" "$@"; else tmux "$@"; fi
}

# load_service <name>: source global env then definition file (both set -a), validate + fill defaults.
# Side effect: current process gets service's full env (svc-run uses directly).
load_service() {
  SERVICE="$1"
  SERVICE_FILE="$SVC_CONFIG_DIR/$SERVICE.env"
  if [ ! -f "$SERVICE_FILE" ]; then echo "unknown service: $SERVICE" >&2; return 2; fi
  CMD='' HEALTH='' DIR='' PRIORITY='' LOG=''
  HEALTH_TIMEOUT='' HEALTH_INITIAL_DELAY='' HEALTH_RETRIES=''
  RESTART_BACKOFF='' MAX_FAST_CRASHES=''
  set -a
  # shellcheck disable=SC1090
  [ -f "$SVC_GLOBAL_ENV" ] && . "$SVC_GLOBAL_ENV"
  # shellcheck disable=SC1090
  . "$SERVICE_FILE"
  set +a
  : "${CMD:?missing CMD in $SERVICE_FILE}"
  : "${DIR:=$HOME}"
  : "${PRIORITY:=50}"
  : "${LOG:=$SVC_LOG_DIR/$SERVICE.log}"
  : "${HEALTH_TIMEOUT:=3}"
  : "${HEALTH_INITIAL_DELAY:=0}"
  : "${HEALTH_RETRIES:=30}"
  : "${RESTART_BACKOFF:=2}"
  : "${MAX_FAST_CRASHES:=5}"
}

# ---- health ----
health_kind() {
  case "$1" in
    "") echo session ;;
    http://*|https://*) echo http ;;
    port:[0-9]*) echo port ;;
    proc:?*) echo proc ;;
    *) echo "invalid HEALTH value: $1" >&2; return 2 ;;
  esac
}

# health_url_host: extract host from an http(s) HEALTH url (strips optional user:pass@).
# Empty output means unparseable -> callers treat as wildcard (conservative).
health_url_host() {
  printf '%s' "$1" | sed -n 's#.*://\([^/@]*@\)\{0,1\}\([^:/]*\):[0-9][0-9]*.*#\2#p'
}

# port_listener_conflict HOST PORT — return 0 if starting a LISTEN bind on HOST:PORT
# would collide with an existing listener, else 1. Unlike a bare port check, this is
# bind-address aware: a 127.0.0.1 listener does NOT block a bind on a distinct IP
# (e.g. a tailnet 100.64.x.x address), but a wildcard (*/0.0.0.0) listener blocks any
# bind, and binding wildcard ourselves collides with any existing listener.
port_listener_conflict() {
  _plc_host="${1:-}"; _plc_port="${2:-}"
  [ -n "$_plc_port" ] || return 1
  [ "$_plc_host" = localhost ] && _plc_host=127.0.0.1
  while IFS= read -r _plc_entry; do
    [ -n "$_plc_entry" ] || continue
    _plc_laddr="${_plc_entry%:*}"          # strip :port (handles 1.2.3.4 / * / [::1])
    case "$_plc_host" in
      ''|'*'|'0.0.0.0') return 0 ;;          # we'd bind wildcard -> any listener collides
    esac
    case "$_plc_laddr" in
      '*'|'0.0.0.0') return 0 ;;             # existing wildcard listener blocks our bind
      "$_plc_host")  return 0 ;;             # same specific address
    esac
  done <<EOF
$(lsof -nP -iTCP:"$_plc_port" -sTCP:LISTEN -Fn 2>/dev/null | sed -n 's/^n//p')
EOF
  return 1
}

is_running() { tmux_c has-session -t "=$1" 2>/dev/null; }

# health_probe: uses already-loaded definition to probe (curl uses --noproxy, basic auth embedded in URL)
health_probe() {
  case "$(health_kind "$HEALTH")" in
    session) is_running "$SERVICE" ;;
    http) curl -fsS --max-time "$HEALTH_TIMEOUT" --connect-timeout 1 --noproxy '*' "$HEALTH" >/dev/null ;;
    port) nc -z 127.0.0.1 "${HEALTH#port:}" >/dev/null 2>&1 ;;
    proc) pgrep -f "${HEALTH#proc:}" >/dev/null ;;
    *) return 2 ;;
  esac
}

# ---- registry: derived from directory, no hardcoded service list anywhere ----
list_services() {
  for f in "$SVC_CONFIG_DIR"/*.env; do
    [ -e "$f" ] || continue
    n="$(basename "$f" .env)"
    # shellcheck disable=SC1090
    p="$( (PRIORITY=''; . "$f" >/dev/null 2>&1; echo "${PRIORITY:-50}") )"
    case "$p" in (*[!0-9]*|'') p=50 ;; esac
    printf '%04d %s\n' "$p" "$n"
  done | sort -k1,1n -k2,2 | awk '{print $2}'
}

list_services_reverse() { list_services | sed '1!G;h;$!d'; }

for_each() {
  if [ "$1" = all ]; then list_services | while IFS= read -r s; do "$2" "$s" || return $?; done
  else "$2" "$1"; fi
}

for_each_reverse() {
  if [ "$1" = all ]; then list_services_reverse | while IFS= read -r s; do "$2" "$s" || return $?; done
  else "$2" "$1"; fi
}
