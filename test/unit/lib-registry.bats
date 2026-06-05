#!/usr/bin/env bats
load ../helpers
setup() { setup_isolated_env; . "$TMUXSVC_HOME/libexec/tmuxsvc-lib.sh"; }
teardown() { teardown_isolated_env; }

@test "list_services: PRIORITY ascending, same priority by name" {
  printf 'CMD="x"\nPRIORITY=20\n' > "$SVC_CONFIG_DIR/b-core.env"
  printf 'CMD="x"\nPRIORITY=30\n' > "$SVC_CONFIG_DIR/a-tunnel.env"
  printf 'CMD="x"\n'              > "$SVC_CONFIG_DIR/zapp.env"
  printf 'CMD="x"\n'              > "$SVC_CONFIG_DIR/mapp.env"
  [ "$(list_services | tr '\n' ' ')" = "b-core a-tunnel mapp zapp " ]
}

@test "list_services_reverse: strict reverse (stop order)" {
  printf 'CMD="x"\nPRIORITY=20\n' > "$SVC_CONFIG_DIR/b-core.env"
  printf 'CMD="x"\nPRIORITY=30\n' > "$SVC_CONFIG_DIR/a-tunnel.env"
  [ "$(list_services_reverse | tr '\n' ' ')" = "a-tunnel b-core " ]
}

@test "list_services: empty directory outputs empty, exit 0" {
  run list_services; [ "$status" -eq 0 ]; [ -z "$output" ]
}
