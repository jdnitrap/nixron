{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.services.nixron;
  inherit (lib)
    mkEnableOption
    mkOption
    mkIf
    mkDefault
    types
    ;
in
{
  imports = [
    ./proxy.nix
    ./identity.nix
    ./mail.nix
    ./backup.nix
    ./firewall.nix
    ./dashboard.nix
    ./runtime
    ./apps
    ./dynamic-apps.nix
  ];

  options.services.nixron = {
    enable = mkEnableOption "Nixron platform (NixOS Cloudron-alike)";

    domain = mkOption {
      type = types.str;
      example = "example.com";
      description = "Primary domain. Dashboard is my.<domain>; apps use subdomains.";
    };

    dashboardSubdomain = mkOption {
      type = types.str;
      default = "my";
      description = "Subdomain for the admin dashboard.";
    };

    adminEmail = mkOption {
      type = types.str;
      default = "admin@${cfg.domain}";
      defaultText = "admin@<domain>";
      description = "Primary admin contact and ACME email.";
    };

    dataDir = mkOption {
      type = types.path;
      default = "/var/lib/nixron";
      description = "Platform state directory (secrets, app data roots, backup metadata).";
    };

    acme = {
      enable = mkOption {
        type = types.bool;
        default = true;
        description = "Issue Let's Encrypt certificates for dashboard and apps.";
      };
      acceptTerms = mkOption {
        type = types.bool;
        default = false;
        description = "Must be true to request ACME certificates.";
      };
    };

    openFirewall = mkOption {
      type = types.bool;
      default = true;
      description = "Open HTTP/HTTPS (and mail ports when mail is enabled).";
    };

    dynamicApps = {
      enable = mkOption {
        type = types.bool;
        default = true;
        description = ''
          When true, the agent may write /var/lib/nixron/apps.nix.
          That file is imported when it exists (pathExists); NixOS cannot
          key imports on this option without recursion. Disable by setting
          false and removing apps.nix. Rebuilds that import it need --impure.
        '';
      };
    };
  };

  config = mkIf cfg.enable {
    assertions = [
      {
        assertion = cfg.domain != "";
        message = "services.nixron.domain must be set";
      }
    ];

    users.groups.nixron = { };
    users.users.nixron = {
      isSystemUser = true;
      group = "nixron";
      home = cfg.dataDir;
      createHome = true;
      description = "Nixron platform";
    };

    systemd.tmpfiles.rules = [
      "d ${cfg.dataDir} 0750 nixron nixron -"
      "d ${cfg.dataDir}/apps 0750 nixron nixron -"
      "d ${cfg.dataDir}/secrets 0700 nixron nixron -"
      "d ${cfg.dataDir}/backups 0750 nixron nixron -"
      "d ${cfg.dataDir}/state 0750 nixron nixron -"
    ];

    # Generate API token at activation if it doesn't exist
    system.activationScripts.nixron-api-token = ''
      mkdir -p ${cfg.dataDir}/secrets
      chmod 0700 ${cfg.dataDir}/secrets
      chown nixron:nixron ${cfg.dataDir}/secrets

      if [ ! -f ${cfg.dataDir}/secrets/api-token ]; then
        TOKEN=$(${pkgs.openssl}/bin/openssl rand -base64 32)
        echo "NIXRON_API_TOKEN=$TOKEN" > ${cfg.dataDir}/secrets/api-token.tmp
        mv ${cfg.dataDir}/secrets/api-token.tmp ${cfg.dataDir}/secrets/api-token
      fi
      chmod 0600 ${cfg.dataDir}/secrets/api-token
      chown nixron:nixron ${cfg.dataDir}/secrets/api-token
    '';

    environment.etc."nixron/platform.json".text = builtins.toJSON {
      domain = cfg.domain;
      dashboard = "${cfg.dashboardSubdomain}.${cfg.domain}";
      dataDir = cfg.dataDir;
      version = "0.1.0-full-scaffold";
    };
  };
}
