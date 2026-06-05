#!/usr/bin/env bats
load ../helpers
setup() { setup_isolated_env; . "$TMUXSVC_HOME/libexec/tmuxsvc-lib.sh"; FAKE="$TMUXSVC_HOME/test/fixtures/fake-service.sh"; }
teardown() { teardown_isolated_env; }

@test "attach: without TTY gives copyable tmux command" {
  printf 'CMD="%s stay-up"\n' "$FAKE" > "$SVC_CONFIG_DIR/at.env"
  svc start at
  run svc attach at </dev/null
  [[ "$output" == *"tmux"*"attach"*"at"* ]]
}

@test "doctor: all valid exits 0" {
  printf 'CMD="sleep 1"\nHEALTH="port:39720"\n' > "$SVC_CONFIG_DIR/ok.env"
  run svc doctor; [ "$status" -eq 0 ]
}

@test "doctor: missing CMD / invalid HEALTH reports filename, exits non-0" {
  printf 'HEALTH="port:1"\n' > "$SVC_CONFIG_DIR/no-cmd.env"
  printf 'CMD="x"\nHEALTH="tcp://bad"\n' > "$SVC_CONFIG_DIR/bad-h.env"
  run svc doctor
  [ "$status" -ne 0 ]
  [[ "$output" == *"no-cmd.env"* ]]; [[ "$output" == *"bad-h.env"* ]]
}

@test "doctor: detects orphan session (session without definition)" {
  tmux_c new-session -d -s ghost 'sleep 60'
  run svc doctor
  [[ "$output" == *"orphan"*"ghost"* ]]
}
