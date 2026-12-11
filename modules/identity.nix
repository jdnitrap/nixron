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
    # Directory structure (secrets generated at activation, not in tmpfiles)
    systemd.tmpfiles.rules = [
      "d ${cfg.dataDir}/identity 0750 nixron nixron -"
      "d ${cfg.dataDir}/identity/users 0750 nixron nixron -"
      "d ${cfg.dataDir}/identity/groups 0750 nixron nixron -"
      "d ${cfg.dataDir}/identity/authelia 0750 nixron nixron -"
      "d ${cfg.dataDir}/secrets 0700 nixron nixron -"
    ];

    # Generate Authelia secrets at activation if they don't exist
    system.activationScripts.authelia-secrets = mkIf icfg.authelia.enable ''
      mkdir -p ${cfg.dataDir}/secrets
      chmod 0700 ${cfg.dataDir}/secrets
      chown nixron:nixron ${cfg.dataDir}/secrets

      for secret in authelia-jwt-secret authelia-encryption-key authelia-session-secret; do
        if [ ! -f ${cfg.dataDir}/secrets/$secret ]; then
          ${pkgs.openssl}/bin/openssl rand -base64 48 > ${cfg.dataDir}/secrets/$secret.tmp
          mv ${cfg.dataDir}/secrets/$secret.tmp ${cfg.dataDir}/secrets/$secret
        fi
        chmod 0600 ${cfg.dataDir}/secrets/$secret
        chown authelia-nixron:authelia-nixron ${cfg.dataDir}/secrets/$secret
      done
    '';

    # Authelia for OIDC/auth (secrets in files, not in Nix store)
    services.authelia.instances.nixron = mkIf icfg.authelia.enable {
      enable = true;
      secrets = {
        jwtSecretFile = "${cfg.dataDir}/secrets/authelia-jwt-secret";
        storageEncryptionKeyFile = "${cfg.dataDir}/secrets/authelia-encryption-key";
        sessionSecretFile = "${cfg.dataDir}/secrets/authelia-session-secret";
      };
      settings = {
        theme = "dark";
        default_redirection_url = "https://${cfg.domain}/";

        server = {
          host = "0.0.0.0";
          port = 9091;
          path = "";
        };

        log = {
          level = "info";
          file_path = "/var/log/authelia/authelia.log";
        };

        session = {
          cookies = [{
            domain = cfg.domain;
            authelia_url = "https://auth.${cfg.domain}";
          }];
        };

        regulation = {
          max_retries = 3;
          find_time = 300;
          ban_time = 900;
        };

        storage.local.path = "${cfg.dataDir}/identity/authelia/db.sqlite3";

        identity_verification = {
          reset_password.jwt_lifetime = "15m";
        };
      };
    };

    # Nginx proxy to Authelia at auth.${domain}
    services.nginx.virtualHosts."auth.${cfg.domain}" = mkIf icfg.authelia.enable {
      forceSSL = cfg.acme.enable;
      enableACME = cfg.acme.enable;
      locations."/" = {
        proxyPass = "http://127.0.0.1:9091";
        proxyWebsockets = true;
        extraConfig = ''
          proxy_set_header Host $host;
          proxy_set_header X-Forwarded-Proto $scheme;
          proxy_set_header X-Forwarded-Host $host;
          proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        '';
      };
    };

    environment.etc."nixron/identity.json".text = builtins.toJSON {
      enabled = true;
      oidcIssuerPath = icfg.oidcIssuerPath;
      require2FA = icfg.require2FA;
      status = if icfg.authelia.enable then "wired" else "scaffold";
    };
  };
}
