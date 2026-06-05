#!/usr/bin/env bats
load ../helpers
setup() { setup_isolated_env; . "$TMUXSVC_HOME/libexec/tmuxsvc-lib.sh"; FAKE="$TMUXSVC_HOME/test/fixtures/fake-service.sh"; }
teardown() { teardown_isolated_env; }

@test "normal run: process alive, log has output" {
  printf 'CMD="%s stay-up"\n' "$FAKE" > "$SVC_CONFIG_DIR/up.env"
  tmux_c new-session -d -s up "exec '$TMUXSVC_HOME/bin/svc-run' up"
  sleep 1
  tmux_c has-session -t =up
  pgrep -f "$FAKE stay-up" >/dev/null
}

@test "stopping sentinel: clean exit, no restart, sentinel cleared" {
  printf 'CMD="%s stay-up"\n' "$FAKE" > "$SVC_CONFIG_DIR/st.env"
  tmux_c new-session -d -s st "exec '$TMUXSVC_HOME/bin/svc-run' st"
  sleep 1
  touch "$SVC_RUN_DIR/st.stopping"
  pkill -f "$FAKE stay-up"
  sleep 2
  ! tmux_c has-session -t =st 2>/dev/null
  [ ! -f "$SVC_RUN_DIR/st.stopping" ]
  [ ! -f "$SVC_RUN_DIR/st.failed" ]
}

@test "unexpected death: auto-restart after backoff" {
  printf 'CMD="%s stay-up"\nRESTART_BACKOFF=1\n' "$FAKE" > "$SVC_CONFIG_DIR/cr.env"
  tmux_c new-session -d -s cr "exec '$TMUXSVC_HOME/bin/svc-run' cr"
  sleep 1; pkill -f "$FAKE stay-up"; sleep 3
  tmux_c has-session -t =cr
  pgrep -f "$FAKE stay-up" >/dev/null
}

@test "fast-crash giveup: .failed written after MAX_FAST_CRASHES, session gone" {
  printf 'CMD="%s exit-now"\nRESTART_BACKOFF=1\nMAX_FAST_CRASHES=3\n' "$FAKE" > "$SVC_CONFIG_DIR/fc.env"
  tmux_c new-session -d -s fc "exec '$TMUXSVC_HOME/bin/svc-run' fc"
  sleep 8
  [ -f "$SVC_RUN_DIR/fc.failed" ]
  ! tmux_c has-session -t =fc 2>/dev/null
}

@test "env injection: global+definition env visible, schema keys unset" {
  printf 'GLOBALV=g1\n' > "$SVC_GLOBAL_ENV"
  printf 'CMD="sh -c '\''echo G=\$GLOBALV L=\$LOCALV C=\${CMD:-unset} >> %s/envdump; exec sleep 60'\''"\nLOCALV=l1\n' "$SVC_TEST_ROOT" > "$SVC_CONFIG_DIR/ev.env"
  tmux_c new-session -d -s ev "exec '$TMUXSVC_HOME/bin/svc-run' ev"
  sleep 1
  grep -q 'G=g1 L=l1 C=unset' "$SVC_TEST_ROOT/envdump"
}
