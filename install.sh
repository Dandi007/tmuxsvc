#!/bin/sh
# install.sh [--prefix DIR] [--no-launchd]
# COPY engine files into PREFIX (bin/, libexec/, share/); render and bootstrap two plists.
# Copy, not symlink: launchd jobs cannot readdir/exec on removable volumes (macOS TCC),
# so the installed engine must live entirely on the system volume. Re-run to update.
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
mkdir -p "$PREFIX/bin" "$PREFIX/libexec" "$PREFIX/share"
for b in svc svc-run svc-watchdog svc-background; do
  rm -f "$PREFIX/bin/$b"   # replace any pre-existing symlink/file atomically enough for our use
  cp "$TMUXSVC_HOME/bin/$b" "$PREFIX/bin/$b"
  chmod 0755 "$PREFIX/bin/$b"
done
cp "$TMUXSVC_HOME/libexec/tmuxsvc-lib.sh" "$PREFIX/libexec/tmuxsvc-lib.sh"
cp "$TMUXSVC_HOME/share/boot.plist.tmpl" "$TMUXSVC_HOME/share/watchdog.plist.tmpl" "$PREFIX/share/"
echo "installed engine -> $PREFIX/{bin,libexec,share}"
if [ "$DO_LAUNCHD" -eq 1 ]; then
  # render with the INSTALLED svc so plist paths point at PREFIX, not the repo checkout
  for p in $("$PREFIX/bin/svc" render); do
    dest="$HOME/Library/LaunchAgents/$(basename "$p")"
    cp "$p" "$dest"
    launchctl bootout "gui/$(id -u)/$(basename "$p" .plist)" 2>/dev/null || true
    launchctl bootstrap "gui/$(id -u)" "$dest"
    echo "bootstrapped $dest"
  done
fi
