#!/bin/sh
# install.sh [--prefix DIR] [--no-launchd]
# symlink bin/* to PREFIX/bin; render and bootstrap two plists (--no-launchd skips)
set -eu
TMUXSVC_HOME="$(cd "$(dirname "$0")" && pwd)"
PREFIX="$HOME/.local"; DO_LAUNCHD=1
while [ $# -gt 0 ]; do
  case "$1" in
    --prefix) PREFIX="$2"; shift 2 ;;
    --no-launchd) DO_LAUNCHD=0; shift ;;
    *) echo "unknown flag: $1" >&2; exit 2 ;;
  esac
done
mkdir -p "$PREFIX/bin"
for b in svc svc-run svc-watchdog svc-background; do
  ln -sf "$TMUXSVC_HOME/bin/$b" "$PREFIX/bin/$b"
done
echo "linked bin/* -> $PREFIX/bin/"
if [ "$DO_LAUNCHD" -eq 1 ]; then
  for p in $("$TMUXSVC_HOME/bin/svc" render); do
    dest="$HOME/Library/LaunchAgents/$(basename "$p")"
    cp "$p" "$dest"
    launchctl bootout "gui/$(id -u)/$(basename "$p" .plist)" 2>/dev/null || true
    launchctl bootstrap "gui/$(id -u)" "$dest"
    echo "bootstrapped $dest"
  done
fi
