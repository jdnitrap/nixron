{
  config,
  lib,
  ...
}:
let
  cfg = config.services.nixron;
  app = cfg.apps.gitea;
  applib = import ./lib.nix { inherit lib; };
  host = applib.appHostname cfg app.subdomain;
in
{
  options.services.nixron.apps.gitea = applib.mkAppOptions {
    id = "gitea";
    name = "Gitea";
    defaultSubdomain = "git";
  };

  config = lib.mkIf (cfg.enable && app.enable) {
    services.gitea = {
      enable = true;
      appName = "Nixron Gitea";
      settings.server = {
        DOMAIN = host;
        ROOT_URL = "https://${host}/";
        HTTP_ADDR = "127.0.0.1";
        HTTP_PORT = 3001;
      };
    };

    services.nginx.virtualHosts.${host} = {
      forceSSL = cfg.acme.enable;
      enableACME = cfg.acme.enable;
      locations."/" = {
        proxyPass = "http://127.0.0.1:3001";
        proxyWebsockets = true;
      };
    };

    systemd.tmpfiles.rules = [
      "d ${cfg.dataDir}/apps/gitea 0750 nixron nixron -"
    ];
  };
}
