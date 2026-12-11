{ lib, ... }:
let
  # NOTE: NixOS forbids referencing `config` inside `imports` (infinite recursion).
  # We only gate on pathExists. To disable dynamic apps, remove/rename this file
  # or set services.nixron.dynamicApps.enable = false and delete apps.nix
  # (agent should honor enable when writing — see agent/docs).
  dynamicAppsPath = "/var/lib/nixron/apps.nix";
in
{
  imports = lib.optional (builtins.pathExists dynamicAppsPath) dynamicAppsPath;
}
