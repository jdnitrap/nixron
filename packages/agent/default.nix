{ writeShellApplication, coreutils }:
writeShellApplication {
  name = "nixron-agent";
  runtimeInputs = [ coreutils ];
  text = ''
    data_dir=/var/lib/nixron
    while [[ $# -gt 0 ]]; do
      case "$1" in
        --data-dir) data_dir="$2"; shift 2 ;;
        *) echo "unknown arg: $1" >&2; exit 1 ;;
      esac
    done

    mkdir -p "$data_dir/state"
    echo "nixron-agent scaffold watching $data_dir"
    # Later: apply app installs, trigger nixos-rebuild, report health to dashboard.
    while true; do
      date -Iseconds > "$data_dir/state/agent-heartbeat"
      sleep 30
    done
  '';
}
