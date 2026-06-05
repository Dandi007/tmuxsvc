#!/usr/bin/env bats
load ../helpers
setup() {
  setup_isolated_env
  OLD="$SVC_TEST_ROOT/old"; OUT="$SVC_TEST_ROOT/out"
  mkdir -p "$OLD/services.d" "$OLD/lib"
  cat > "$OLD/services.d/cc-switch.env" <<'EOF'
NAME=cc-switch
LABEL=local.uther.cc-switch
BACKEND=tmux
TMUX_SESSION=cc-switch
WRAPPER=/Users/uther/.local/lib/local-services/cc-switch.zsh
LOG=/Users/uther/.local/var/log/local-services/cc-switch.log
HEALTH_KIND=http
HEALTH_URL="http://127.0.0.1:15721/health"
EOF
  cat > "$OLD/services.d/oc.env" <<'EOF'
NAME=oc
LABEL=local.uther.oc
BACKEND=tmux
WRAPPER=/x/oc.zsh
LOG=/y/oc.log
HEALTH_KIND=http
HEALTH_URL="http://127.0.0.1:4095/config"
HEALTH_AUTH_USER=opencode
HEALTH_AUTH_PASS=pw
EOF
  cat > "$OLD/services.d/tun.env" <<'EOF'
NAME=tun
LABEL=l
BACKEND=tmux
WRAPPER=/x/tun.zsh
LOG=/y/t.log
HEALTH_KIND=process
HEALTH_PATTERN="cloudflared tunnel run"
EOF
}
teardown() { teardown_isolated_env; }

@test "convert three HEALTH types + auth embedded in URL + WRAPPER to CMD" {
  run "$TMUXSVC_HOME/migrate.sh" "$OLD/services.d" "$OUT"
  [ "$status" -eq 0 ]
  grep -q 'CMD="/Users/uther/.local/lib/local-services/cc-switch.zsh"' "$OUT/cc-switch.env"
  grep -q 'HEALTH="http://127.0.0.1:15721/health"' "$OUT/cc-switch.env"
  grep -q 'HEALTH="http://opencode:pw@127.0.0.1:4095/config"' "$OUT/oc.env"
  grep -q 'HEALTH="proc:cloudflared tunnel run"' "$OUT/tun.env"
  ! grep -qE '^(NAME|LABEL|BACKEND|TMUX_SESSION|LOG|HEALTH_KIND)=' "$OUT/cc-switch.env"
}

@test "input directory read-only: old files unchanged after migrate" {
  before="$(cat "$OLD/services.d/cc-switch.env")"
  "$TMUXSVC_HOME/migrate.sh" "$OLD/services.d" "$OUT"
  [ "$(cat "$OLD/services.d/cc-switch.env")" = "$before" ]
}
