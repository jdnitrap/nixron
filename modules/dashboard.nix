{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.services.nixron;
  dcfg = cfg.dashboard;
  inherit (lib)
    mkOption
    mkIf
    types
    ;
  dashboardPkg = pkgs.callPackage ../packages/dashboard { };
  agentPkg = pkgs.callPackage ../packages/agent { };
in
{
  options.services.nixron.dashboard = {
    port = mkOption {
      type = types.port;
      default = 8080;
      description = "Local port for the Nixron dashboard API/UI.";
    };

    package = mkOption {
      type = types.package;
      default = dashboardPkg;
      defaultText = "packages.dashboard";
      description = "Dashboard package.";
    };

    agentPackage = mkOption {
      type = types.package;
      default = agentPkg;
      defaultText = "packages.agent";
      description = "Privileged deploy/status agent.";
    };

    allowUnauthenticated = mkOption {
      type = types.bool;
      default = false;
      description = "Allow unauthenticated access to mutating API (lab mode only; production must use token).";
    };
  };

  config = mkIf cfg.enable {
    environment.systemPackages = [
      dcfg.package
      dcfg.agentPackage
    ];

    systemd.services.nixron-dashboard = {
      description = "Nixron admin dashboard";
      wantedBy = [ "multi-user.target" ];
      after = [ "network.target" ];
      serviceConfig = {
        ExecStart = "${dcfg.package}/bin/nixron-dashboard --listen 127.0.0.1:${toString dcfg.port} --data-dir ${cfg.dataDir}";
        User = "nixron";
        Group = "nixron";
        Restart = "on-failure";
        WorkingDirectory = cfg.dataDir;
        StateDirectory = "nixron";
        EnvironmentFiles = lib.optional (!dcfg.allowUnauthenticated) "${cfg.dataDir}/secrets/api-token";
      };
      environment = {
        NIXRON_DOMAIN = cfg.domain;
        NIXRON_DASHBOARD_HOST = "${cfg.dashboardSubdomain}.${cfg.domain}";
      } // lib.optionalAttrs dcfg.allowUnauthenticated {
        NIXRON_ALLOW_UNAUTHENTICATED = "true";
      };
    };

    systemd.services.nixron-agent = {
      description = "Nixron platform agent (status + apply helper)";
      wantedBy = [ "multi-user.target" ];
      after = [ "nixron-dashboard.service" ];
      serviceConfig = {
        ExecStart = "${dcfg.agentPackage}/bin/nixron-agent --data-dir ${cfg.dataDir}";
        Restart = "on-failure";
        # Agent needs broader rights later for nixos-rebuild; scaffold runs as root.
        User = "root";
      };
    };
  };
}
