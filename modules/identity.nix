{
  config,
  lib,
  ...
}:
let
  cfg = config.services.nixron;
  icfg = cfg.identity;
  inherit (lib)
    mkEnableOption
    mkOption
    mkIf
    types
    ;
in
{
  options.services.nixron.identity = {
    enable = mkEnableOption "Nixron identity directory and SSO" // {
      default = true;
    };

    oidcIssuerPath = mkOption {
      type = types.str;
      default = "/oidc";
      description = "Path prefix for the built-in OIDC issuer (served with the dashboard in later builds).";
    };

    require2FA = mkOption {
      type = types.bool;
      default = false;
      description = "Require TOTP or passkey for all users.";
    };
  };

  config = mkIf (cfg.enable && icfg.enable) {
    # Full OIDC/LDAP lands in later iterations. Scaffold writes directory layout + config flag.
    systemd.tmpfiles.rules = [
      "d ${cfg.dataDir}/identity 0750 nixron nixron -"
      "d ${cfg.dataDir}/identity/users 0750 nixron nixron -"
      "d ${cfg.dataDir}/identity/groups 0750 nixron nixron -"
    ];

    environment.etc."nixron/identity.json".text = builtins.toJSON {
      enabled = true;
      oidcIssuerPath = icfg.oidcIssuerPath;
      require2FA = icfg.require2FA;
      status = "scaffold";
    };
  };
}
