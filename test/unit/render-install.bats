#!/usr/bin/env bats
load ../helpers
setup() { setup_isolated_env; }
teardown() { teardown_isolated_env; }

@test "render: two plists rendered to SVC_RUN_DIR/rendered, plutil lint passes, no template residue" {
  run svc render; [ "$status" -eq 0 ]
  for p in com.tmuxsvc.boot.plist com.tmuxsvc.watchdog.plist; do
    f="$SVC_RUN_DIR/rendered/$p"
    [ -f "$f" ]; plutil -lint "$f"
    ! grep -q '{{' "$f"
    # launchd spawns with a bare PATH; rendered plists must carry brew paths (regression: tmux not found after reboot)
    grep -q '/opt/homebrew/bin' "$f"
  done
}

@test "install.sh --prefix: copies engine to temp prefix (no symlinks — launchd cannot readdir/exec on removable volumes), does not touch HOME" {
  PREFIX="$SVC_TEST_ROOT/prefix"
  run "$TMUXSVC_HOME/install.sh" --prefix "$PREFIX" --no-launchd
  [ "$status" -eq 0 ]
  for b in svc svc-run svc-watchdog svc-background; do
    [ -x "$PREFIX/bin/$b" ]
    [ ! -L "$PREFIX/bin/$b" ]
  done
  [ -f "$PREFIX/libexec/tmuxsvc-lib.sh" ]
  [ -f "$PREFIX/share/boot.plist.tmpl" ]
  [ -f "$PREFIX/share/watchdog.plist.tmpl" ]
  run "$PREFIX/bin/svc" list; [ "$status" -eq 0 ]
}
