#!/bin/sh
# migrate.sh <old-services.d> <out-dir> — old schema -> new schema, one-shot tool, read-only input
set -eu
old="${1:?usage: migrate.sh <old-services.d> <out-dir>}"
out="${2:?usage: migrate.sh <old-services.d> <out-dir>}"
mkdir -p "$out"
for f in "$old"/*.env; do
  [ -e "$f" ] || continue
  case "$f" in *.bak*|*bak.*) continue ;; esac
  name="$(basename "$f" .env)"
  # Source old definition in subshell to read fields
  (
    # shellcheck disable=SC2034
    NAME='' LABEL='' BACKEND='' TMUX_SESSION='' WRAPPER='' LOG='' PREPARE=''
    # shellcheck disable=SC2034
    HEALTH_KIND='' HEALTH_URL='' HEALTH_PORT='' HEALTH_PATTERN='' HEALTH_AUTH_USER='' HEALTH_AUTH_PASS=''
    # shellcheck disable=SC1090
    . "$f"
    health=""
    case "${HEALTH_KIND:-}" in
      http)
        health="$HEALTH_URL"
        if [ -n "${HEALTH_AUTH_USER:-}" ]; then
          health="$(printf '%s' "$HEALTH_URL" | sed "s#://#://$HEALTH_AUTH_USER:$HEALTH_AUTH_PASS@#")"
        fi ;;
      port) health="port:$HEALTH_PORT" ;;
      process) health="proc:$HEALTH_PATTERN" ;;
      launchd|"") health="" ;;
    esac
    {
      echo "# migrated from $f on $(date '+%F')"
      echo "CMD=\"$WRAPPER\""
      [ -n "$health" ] && echo "HEALTH=\"$health\""
      [ -n "${PREPARE:-}" ] && echo "# TODO manual: old PREPARE=$PREPARE (fold into CMD script)"
    } > "$out/$name.env"
    echo "migrated $name"
  )
done
