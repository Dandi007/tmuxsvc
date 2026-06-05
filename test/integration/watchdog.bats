#!/usr/bin/env bats
load ../helpers
setup() { setup_isolated_env; . "$TMUXSVC_HOME/libexec/tmuxsvc-lib.sh"; FAKE="$TMUXSVC_HOME/test/fixtures/fake-service.sh"
  export SVC_WD_FAIL_THRESHOLD=2 SVC_FAILED_COOLDOWN=4; }
teardown() { teardown_isolated_env; }

@test "unhealthy threshold reached -> watchdog restart brings back to healthy" {
  free_port 39730
  printf 'CMD="%s stay-up 39730"\nHEALTH="port:39730"\nHEALTH_RETRIES=10\n' "$FAKE" > "$SVC_CONFIG_DIR/w1.env"
  svc start w1
  svc stop w1; sleep 1
  rm -f "$SVC_RUN_DIR/w1.stopping" 2>/dev/null
  svc-watchdog
  run svc status w1; [[ "$output" == *"stopped"* ]]
  svc-watchdog
  run svc status w1; [[ "$output" == *"running"*"healthy"* ]]
}

@test "healthy service clears failure counter" {
  free_port 39731
  printf 'CMD="%s stay-up 39731"\nHEALTH="port:39731"\nHEALTH_RETRIES=10\n' "$FAKE" > "$SVC_CONFIG_DIR/w2.env"
  svc start w2
  echo 1 > "$SVC_RUN_DIR/w2.wd-fails"
  svc-watchdog
  [ ! -f "$SVC_RUN_DIR/w2.wd-fails" ]
}

@test "fresh .failed skipped; after cooldown clears marker and retries" {
  printf 'CMD="%s stay-up"\n' "$FAKE" > "$SVC_CONFIG_DIR/w3.env"
  date +%s > "$SVC_RUN_DIR/w3.failed"
  svc-watchdog; svc-watchdog
  ! tmux_c has-session -t =w3 2>/dev/null
  sleep "$SVC_FAILED_COOLDOWN"
  svc-watchdog
  [ ! -f "$SVC_RUN_DIR/w3.failed" ]
}
