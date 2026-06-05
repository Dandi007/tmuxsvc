#!/usr/bin/env bats
load ../helpers
setup() { setup_isolated_env; . "$TMUXSVC_HOME/libexec/tmuxsvc-lib.sh"; FAKE="$TMUXSVC_HOME/test/fixtures/fake-service.sh"; }
teardown() { teardown_isolated_env; }

mk() {
  n="$1"; shift; printf '%s\n' "$@" > "$SVC_CONFIG_DIR/$n.env"
}

@test "start: creates session, waits for health, status shows running/healthy" {
  free_port 39710
  mk web "CMD=\"$FAKE stay-up 39710\"" 'HEALTH="port:39710"' 'HEALTH_RETRIES=10'
  run svc start web; [ "$status" -eq 0 ]
  run svc status web
  [[ "$output" == *"web"*"running"*"healthy"* ]]
}

@test "start: clears stale .failed/.stopping" {
  mk s1 "CMD=\"$FAKE stay-up\""
  touch "$SVC_RUN_DIR/s1.failed" "$SVC_RUN_DIR/s1.stopping"
  svc start s1
  [ ! -f "$SVC_RUN_DIR/s1.failed" ]; [ ! -f "$SVC_RUN_DIR/s1.stopping" ]
}

@test "start: port occupied refuses with lsof hint" {
  free_port 39711
  ( while :; do nc -l 39711 >/dev/null 2>&1 || sleep 0.1; done ) & LPID=$!
  sleep 0.5
  mk busy "CMD=\"$FAKE stay-up 39711\"" 'HEALTH="port:39711"'
  run svc start busy
  [ "$status" -ne 0 ]; [[ "$output" == *"lsof"* ]]
  kill $LPID 2>/dev/null
}

@test "stop: sentinel works, session gone, status=stopped" {
  mk s2 "CMD=\"$FAKE stay-up\""
  svc start s2
  run svc stop s2; [ "$status" -eq 0 ]
  sleep 1
  ! tmux_c has-session -t =s2 2>/dev/null
  run svc status s2; [[ "$output" == *"stopped"* ]]
}

@test "restart: healthy service restarts and stays healthy" {
  free_port 39712
  mk s3 "CMD=\"$FAKE stay-up 39712\"" 'HEALTH="port:39712"' 'HEALTH_RETRIES=10'
  svc start s3
  run svc restart s3; [ "$status" -eq 0 ]
  run svc health s3; [ "$status" -eq 0 ]
}

@test "start all/stop all: PRIORITY ascending start, reverse stop" {
  mk core "CMD=\"$FAKE stay-up\"" 'PRIORITY=10'
  mk app  "CMD=\"$FAKE stay-up\"" 'PRIORITY=90'
  run svc start all; [ "$status" -eq 0 ]
  [ "$(echo "$output" | grep -o 'starting [a-z]*' | tr '\n' ' ')" = "starting core starting app " ]
  run svc stop all
  [ "$(echo "$output" | grep -o 'stopping [a-z]*' | tr '\n' ' ')" = "stopping app stopping core " ]
}

@test "list: registry-derived order" {
  mk b "CMD=\"x\"" 'PRIORITY=20'; mk a "CMD=\"x\"" 'PRIORITY=30'
  [ "$(svc list | tr '\n' ' ')" = "b a " ]
}

@test "status all: includes failed flag column" {
  mk f1 "CMD=\"$FAKE exit-now\"" 'RESTART_BACKOFF=1' 'MAX_FAST_CRASHES=2'
  tmux_c new-session -d -s f1 "exec '$TMUXSVC_HOME/bin/svc-run' f1"
  sleep 6
  run svc status f1; [[ "$output" == *"failed"* ]]
}
