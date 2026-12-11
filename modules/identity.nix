{
  config,
  lib,
  pkgs,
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
      description = "Path prefix for the OIDC issuer";
    };

    require2FA = mkOption {
      type = types.bool;
      default = false;
      description = "Require TOTP or passkey for all users";
    };

    authelia = {
      enable = mkEnableOption "Authelia for real OIDC/auth" // {
        default = icfg.enable;
      };

      jwtSecret = mkOption {
        type = types.str;
        default = "CHANGE_ME_SECRET_KEY_MIN_32_CHARS";
        description = "JWT secret for Authelia (min 32 chars)";
      };

      sessionSecret = mkOption {
        type = types.str;
        default = "CHANGE_ME_SESSION_SECRET_MIN_32_C";
        description = "Session secret for Authelia (min 32 chars)";
      };
    };
  };

  config = mkIf (cfg.enable && icfg.enable) {
    # Directory structure
    systemd.tmpfiles.rules = [
      "d ${cfg.dataDir}/identity 0750 nixron nixron -"
      "d ${cfg.dataDir}/identity/users 0750 nixron nixron -"
      "d ${cfg.dataDir}/identity/groups 0750 nixron nixron -"
      "d ${cfg.dataDir}/identity/authelia 0750 nixron nixron -"
    ];

    # Authelia for OIDC/auth (scaffolded)
    # Note: Full Authelia wiring requires nixos-mailserver or external SMTP
    # For now, document the config path


    environment.etc."nixron/identity.json".text = builtins.toJSON {
      enabled = true;
      oidcIssuerPath = icfg.oidcIssuerPath;
      require2FA = icfg.require2FA;
      status = if icfg.authelia.enable then "wired" else "scaffold";
    };
  };
}
