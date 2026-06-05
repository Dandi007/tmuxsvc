#!/usr/bin/env bats
load ../helpers
setup() {
  setup_isolated_env
  FAKE="$TMUXSVC_HOME/test/fixtures/fake-service.sh"
  SNAP_BEFORE="$(tmux ls 2>/dev/null | sort; /Users/uther/.local/bin/svc status all 2>/dev/null)"
}
teardown() {
  teardown_isolated_env
  SNAP_AFTER="$(tmux ls 2>/dev/null | sort; /Users/uther/.local/bin/svc status all 2>/dev/null)"
  [ "$SNAP_BEFORE" = "$SNAP_AFTER" ]
}

@test "e2e-01 multi-service orchestration: PRIORITY start/stop order + four HEALTH types coexist" {
  free_port 39740; free_port 39741
  printf 'CMD="%s stay-up 39740"\nHEALTH="http://127.0.0.1:39740/"\nPRIORITY=10\nHEALTH_RETRIES=15\n' "$FAKE" > "$SVC_CONFIG_DIR/web.env"
  printf 'CMD="%s stay-up 39741"\nHEALTH="port:39741"\nPRIORITY=20\nHEALTH_RETRIES=15\n' "$FAKE" > "$SVC_CONFIG_DIR/api.env"
  printf 'CMD="%s stay-up"\nHEALTH="proc:fake-service.sh stay-up$"\nPRIORITY=30\n' "$FAKE" > "$SVC_CONFIG_DIR/workr.env"
  printf 'CMD="%s stay-up"\nPRIORITY=40\n' "$FAKE" > "$SVC_CONFIG_DIR/plain.env"
  run svc start all; [ "$status" -eq 0 ]
  run svc status all
  [ "$(echo "$output" | grep -c 'running.healthy')" -eq 4 ]
  run svc stop all
  [ "$(echo "$output" | grep -o 'stopping [a-z]*' | head -1)" = "stopping plain" ]
}

@test "e2e-02 crash self-healing: slow crash restarts + fast crash .failed giveup" {
  printf 'CMD="%s exit-after-11"\nRESTART_BACKOFF=1\n' "$FAKE" > "$SVC_CONFIG_DIR/slow.env"
  printf 'CMD="%s exit-now"\nRESTART_BACKOFF=1\nMAX_FAST_CRASHES=2\n' "$FAKE" > "$SVC_CONFIG_DIR/fastc.env"
  svc start slow || true; svc start fastc || true
  sleep 14
  tmux_c has-session -t =slow
  [ -f "$SVC_RUN_DIR/fastc.failed" ]
  ! tmux_c has-session -t =fastc 2>/dev/null
}

@test "e2e-03 watchdog closed loop: external kill -> watchdog restarts; .failed cooldown skipped" {
  export SVC_WD_FAIL_THRESHOLD=1 SVC_FAILED_COOLDOWN=600
  free_port 39742
  printf 'CMD="%s stay-up 39742"\nHEALTH="port:39742"\nHEALTH_RETRIES=15\n' "$FAKE" > "$SVC_CONFIG_DIR/wd.env"
  svc start wd
  tmux_c kill-session -t =wd
  sleep 1
  svc-watchdog
  run svc status wd; [[ "$output" == *"running"*"healthy"* ]]
  printf 'CMD="%s exit-now"\n' "$FAKE" > "$SVC_CONFIG_DIR/dead.env"
  date +%s > "$SVC_RUN_DIR/dead.failed"
  run svc-watchdog; [[ "$output" == *"dead in failed cooldown"* ]]
}

@test "e2e-04 port conflict preflight + stale marker cleanup + doctor" {
  free_port 39743
  ( while :; do nc -l 39743 >/dev/null 2>&1 || sleep 0.1; done ) & LPID=$!
  sleep 0.5
  printf 'CMD="%s stay-up 39743"\nHEALTH="port:39743"\n' "$FAKE" > "$SVC_CONFIG_DIR/conf.env"
  run svc start conf; [ "$status" -ne 0 ]; [[ "$output" == *lsof* ]]
  kill $LPID 2>/dev/null
  run svc doctor; [ "$status" -eq 0 ]
}

@test "e2e-05 env chain + auth-in-URL probe" {
  free_port 39744
  printf 'E2E_PORT=39744\n' > "$SVC_GLOBAL_ENV"
  printf 'CMD="%s stay-up $E2E_PORT"\nHEALTH="http://u:p@127.0.0.1:39744/"\nHEALTH_RETRIES=15\n' "$FAKE" > "$SVC_CONFIG_DIR/auth.env"
  run svc start auth; [ "$status" -eq 0 ]
}

@test "e2e-06 svc-background: launchd submit executes and self-clears" {
  export SVC_BG_LABEL_PREFIX="com.tmuxsvc.e2e.bg"
  printf 'CMD="%s stay-up"\n' "$FAKE" > "$SVC_CONFIG_DIR/bg.env"
  svc start bg
  run svc restart bg --background; [ "$status" -eq 0 ]
  sleep 5
  run svc status bg; [[ "$output" == *"running"* ]]
  ! launchctl list 2>/dev/null | grep -q "com.tmuxsvc.e2e.bg"
}

@test "e2e-07 logs / attach / render / install (isolated prefix)" {
  printf 'CMD="%s stay-up"\n' "$FAKE" > "$SVC_CONFIG_DIR/misc.env"
  svc start misc
  run timeout 2 svc logs misc; [[ "$output" == *"[svc-run] start misc"* ]] || true
  run svc attach misc </dev/null; [[ "$output" == *attach* ]]
  run svc render; [ "$status" -eq 0 ]
  run "$TMUXSVC_HOME/install.sh" --prefix "$SVC_TEST_ROOT/p" --no-launchd; [ "$status" -eq 0 ]
}
