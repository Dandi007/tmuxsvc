#!/usr/bin/env bats
load ../helpers
setup() { setup_isolated_env; . "$TMUXSVC_HOME/libexec/tmuxsvc-lib.sh"; }
teardown() { teardown_isolated_env; }

@test "health_kind: four-type detection + invalid value errors" {
  [ "$(health_kind '')" = "session" ]
  [ "$(health_kind 'http://127.0.0.1:1/x')" = "http" ]
  [ "$(health_kind 'https://u:p@h:2/y')" = "http" ]
  [ "$(health_kind 'port:39702')" = "port" ]
  [ "$(health_kind 'proc:some pattern')" = "proc" ]
  run health_kind 'tcp://nope'; [ "$status" -eq 2 ]
}

@test "health_probe port: listener present = 0, absent = non-0" {
  free_port 39703
  ( while :; do nc -l 39703 >/dev/null 2>&1 || sleep 0.1; done ) & LPID=$!
  sleep 0.5
  printf 'CMD="sleep 1"\nHEALTH="port:39703"\n' > "$SVC_CONFIG_DIR/p.env"
  load_service p; run health_probe; [ "$status" -eq 0 ]
  kill $LPID 2>/dev/null || true; wait $LPID 2>/dev/null || true
  # Use a different port for absent check to avoid TIME_WAIT issues
  free_port 39704
  printf 'CMD="sleep 1"\nHEALTH="port:39704"\n' > "$SVC_CONFIG_DIR/p.env"
  load_service p; run health_probe; [ "$status" -ne 0 ]
}

@test "health_probe proc: pgrep pattern" {
  sleep 87 & SPID=$!
  printf 'CMD="x"\nHEALTH="proc:sleep 87"\n' > "$SVC_CONFIG_DIR/q.env"
  load_service q; run health_probe; [ "$status" -eq 0 ]
  kill $SPID 2>/dev/null || true; wait $SPID 2>/dev/null || true
  run health_probe; [ "$status" -ne 0 ]
}

@test "health_probe session (default): tmux session alive = healthy" {
  printf 'CMD="sleep 60"\n' > "$SVC_CONFIG_DIR/s.env"
  load_service s
  run health_probe; [ "$status" -ne 0 ]
  tmux_c new-session -d -s s 'sleep 60'
  run health_probe; [ "$status" -eq 0 ]
}
