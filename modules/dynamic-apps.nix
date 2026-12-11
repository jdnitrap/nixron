{ config, lib, ... }:
let
  cfg = config.services.nixron;
  dynamicAppsPath = "/var/lib/nixron/apps.nix";
in
{
  config = lib.mkIf (cfg.enable && cfg.dynamicApps.enable && builtins.pathExists dynamicAppsPath) {
    imports = [ dynamicAppsPath ];
  };
}
