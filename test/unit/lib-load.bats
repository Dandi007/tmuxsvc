#!/usr/bin/env bats
load ../helpers
setup() { setup_isolated_env; }
teardown() { teardown_isolated_env; }

@test "load_service: CMD required, missing gives error with filename" {
  printf 'HEALTH="port:39700"\n' > "$SVC_CONFIG_DIR/bad.env"
  run sh -c ". '$TMUXSVC_HOME/libexec/tmuxsvc-lib.sh'; load_service bad"
  [ "$status" -ne 0 ]; [[ "$output" == *"bad.env"* ]]
}

@test "load_service: defaults derived (PRIORITY=50, LOG, DIR=HOME, tuning defaults)" {
  printf 'CMD="sleep 1"\n' > "$SVC_CONFIG_DIR/foo.env"
  run sh -c ". '$TMUXSVC_HOME/libexec/tmuxsvc-lib.sh'; load_service foo; echo \"\$PRIORITY|\$LOG|\$DIR|\$HEALTH_TIMEOUT|\$RESTART_BACKOFF|\$MAX_FAST_CRASHES\""
  [ "$status" -eq 0 ]
  [ "$output" = "50|$SVC_LOG_DIR/foo.log|$HOME|3|2|5" ]
}

@test "load_service: global env loaded first, definition can reference and override" {
  printf 'FOO_PORT=39701\n' > "$SVC_GLOBAL_ENV"
  printf 'CMD="serve $FOO_PORT"\n' > "$SVC_CONFIG_DIR/foo.env"
  run sh -c ". '$TMUXSVC_HOME/libexec/tmuxsvc-lib.sh'; load_service foo; echo \"\$CMD\""
  [ "$output" = "serve 39701" ]
}

@test "load_service: unknown service errors" {
  run sh -c ". '$TMUXSVC_HOME/libexec/tmuxsvc-lib.sh'; load_service nope"
  [ "$status" -eq 2 ]
}

@test "tmux_c: SVC_TMUX_SOCKET takes effect (isolated server)" {
  run sh -c ". '$TMUXSVC_HOME/libexec/tmuxsvc-lib.sh'; tmux_c list-sessions"
  [ "$status" -ne 0 ]
}
