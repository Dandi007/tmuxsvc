#!/usr/bin/env bats
load ../helpers
setup() { setup_isolated_env; . "$TMUXSVC_HOME/libexec/tmuxsvc-lib.sh"; }
teardown() {
  [ -n "${LPID:-}" ] && { kill "$LPID" 2>/dev/null || true; wait "$LPID" 2>/dev/null || true; }
  teardown_isolated_env
}

# Bind a LISTEN socket on ADDR:PORT via python3, wait until it is up. Sets LPID.
_listen_on() {
  python3 -c 'import socket,sys,time
s=socket.socket(); s.setsockopt(socket.SOL_SOCKET,socket.SO_REUSEADDR,1)
s.bind((sys.argv[1],int(sys.argv[2]))); s.listen(16); time.sleep(60)' "$1" "$2" &
  LPID=$!
  local i
  for i in $(seq 1 50); do
    lsof -nP -iTCP:"$2" -sTCP:LISTEN >/dev/null 2>&1 && return 0
    sleep 0.1
  done
  return 1
}

@test "health_url_host: parses host, strips basic-auth userinfo" {
  [ "$(health_url_host 'http://127.0.0.1:3002/x')" = "127.0.0.1" ]
  [ "$(health_url_host 'http://100.64.0.3:3101/system/health')" = "100.64.0.3" ]
  [ "$(health_url_host 'http://u:p@127.0.0.1:39744/')" = "127.0.0.1" ]
}

@test "port_listener_conflict: loopback listener does NOT block a distinct (tailnet) IP" {
  free_port 39717
  _listen_on 127.0.0.1 39717
  # same address -> conflict
  run port_listener_conflict 127.0.0.1 39717; [ "$status" -eq 0 ]
  # different specific address (the tailnet-expose false-positive) -> no conflict
  run port_listener_conflict 100.64.0.3 39717; [ "$status" -eq 1 ]
}

@test "port_listener_conflict: wildcard listener blocks every bind address" {
  free_port 39718
  _listen_on 0.0.0.0 39718
  run port_listener_conflict 127.0.0.1 39718; [ "$status" -eq 0 ]
  run port_listener_conflict 100.64.0.3 39718; [ "$status" -eq 0 ]
}

@test "port_listener_conflict: binding wildcard ourselves collides with any listener" {
  free_port 39719
  _listen_on 127.0.0.1 39719
  run port_listener_conflict '*' 39719; [ "$status" -eq 0 ]
  run port_listener_conflict '' 39719; [ "$status" -eq 0 ]   # unparseable host == conservative
}

@test "port_listener_conflict: free port = no conflict" {
  free_port 39720
  run port_listener_conflict 127.0.0.1 39720; [ "$status" -eq 1 ]
}
