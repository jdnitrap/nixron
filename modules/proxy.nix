{
  config,
  lib,
  ...
}:
let
  cfg = config.services.nixron;
  inherit (lib) mkIf;
  dashHost = "${cfg.dashboardSubdomain}.${cfg.domain}";
in
{
  config = mkIf cfg.enable {
    networking.firewall.allowedTCPPorts = lib.mkIf cfg.openFirewall [
      80
      443
    ];

    security.acme = lib.mkIf cfg.acme.enable {
      acceptTerms = cfg.acme.acceptTerms;
      defaults.email = cfg.adminEmail;
    };

    services.nginx = {
      enable = true;
      recommendedGzipSettings = true;
      recommendedOptimisation = true;
      recommendedProxySettings = true;
      recommendedTlsSettings = true;

      virtualHosts.${dashHost} = {
        forceSSL = cfg.acme.enable;
        enableACME = cfg.acme.enable;
        locations."/" = {
          proxyPass = "http://127.0.0.1:${toString config.services.nixron.dashboard.port}";
          proxyWebsockets = true;
        };
      };
    };
  };
}
