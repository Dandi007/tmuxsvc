# test/helpers.bash — all tests source this; guarantees zero contact with live environment
setup_isolated_env() {
  export TMUXSVC_HOME="$BATS_TEST_DIRNAME/../.."
  export SVC_TEST_ROOT="$(mktemp -d /tmp/tmuxsvc-test.XXXXXX)"
  export SVC_CONFIG_DIR="$SVC_TEST_ROOT/services.d"
  export SVC_GLOBAL_ENV="$SVC_TEST_ROOT/env"
  export SVC_LOG_DIR="$SVC_TEST_ROOT/log"
  export SVC_RUN_DIR="$SVC_TEST_ROOT/run"
  export SVC_TMUX_SOCKET="tmuxsvc-test-$$"
  mkdir -p "$SVC_CONFIG_DIR" "$SVC_LOG_DIR" "$SVC_RUN_DIR"
  PATH="$TMUXSVC_HOME/bin:$PATH"
}

teardown_isolated_env() {
  tmux -L "$SVC_TMUX_SOCKET" kill-server 2>/dev/null || true
  rm -rf "$SVC_TEST_ROOT"
}

# Test port range 39700-39749, assert idle at setup
free_port() {
  local p="$1"
  ! lsof -nP -iTCP:"$p" -sTCP:LISTEN >/dev/null 2>&1 || { echo "port $p busy" >&2; return 1; }
}
