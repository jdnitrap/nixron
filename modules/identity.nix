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

    # Authelia for OIDC/auth
    services.authelia = mkIf icfg.authelia.enable {
      enable = true;
      instances.main = {
        enable = true;
        settings = {
          theme = "dark";
          server = {
            host = "127.0.0.1";
            port = 9091;
            path = "";
          };
          log = {
            level = "info";
          };
          jwt = {
            secret = icfg.authelia.jwtSecret;
            expiration = "1h";
            refresh_expiration = "24h";
          };
          session = {
            secret = icfg.authelia.sessionSecret;
            cookies = [{
              name = "authelia_session";
              domain = cfg.domain;
              authelia_url = "https://auth.${cfg.domain}";
              default_redirection_url = "https://${cfg.dashboard}.${cfg.domain}";
              inactivity = "15m";
              expiration = "1h";
            }];
          };
          regulation = {
            max_retries = 3;
            find_time = "2m";
            ban_time = "15m";
          };
          identity_providers = {
            oidc = {
              enabled = true;
              cors = {
                endpoints = [ "authorization" "token" "revocation" "introspection" ];
                allowed_origins = [ "https://${cfg.domain}" ];
              };
              clients = [];  # Apps register clients here
            };
          };
          authentication_backend = {
            file = {
              path = "${cfg.dataDir}/identity/users.yml";
            };
          };
          access_control = {
            rules = [
              {
                rule = "bypass";
                policy = "bypass";
                resources = [ "^/api/health$" ];
              }
              {
                rule = "allow";
                policy = "one_factor";
              }
            ];
          };
        };
      };
    };

    # Proxy Authelia
    services.nginx.virtualHosts."auth.${cfg.domain}" = mkIf icfg.authelia.enable {
      forceSSL = cfg.acme.enable;
      enableACME = cfg.acme.enable;
      locations = {
        "/" = {
          proxyPass = "http://127.0.0.1:9091";
          proxyWebsockets = true;
        };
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
