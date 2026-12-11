{
  config,
  lib,
  ...
}:
let
  cfg = config.services.nixron;
in
{
  config = lib.mkIf cfg.enable {
    networking.firewall.enable = lib.mkDefault true;
    # App-specific ports are opened by each app module.
    # Platform baseline (80/443) is in proxy.nix; mail in mail.nix.
    environment.etc."nixron/firewall.json".text = builtins.toJSON {
      managedBy = "nixron";
      baseline = [
        80
        443
      ];
      status = "scaffold";
    };
  };
}
