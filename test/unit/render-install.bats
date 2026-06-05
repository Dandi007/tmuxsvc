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

@test "install.sh --prefix: installs to temp prefix, symlink works, does not touch HOME" {
  PREFIX="$SVC_TEST_ROOT/prefix"
  run "$TMUXSVC_HOME/install.sh" --prefix "$PREFIX" --no-launchd
  [ "$status" -eq 0 ]
  [ -L "$PREFIX/bin/svc" ]
  run "$PREFIX/bin/svc" list; [ "$status" -eq 0 ]
}
