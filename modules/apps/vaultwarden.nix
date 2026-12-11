{
  config,
  lib,
  ...
}:
let
  cfg = config.services.nixron;
  app = cfg.apps.vaultwarden;
  applib = import ./lib.nix { inherit lib; };
  host = applib.appHostname cfg app.subdomain;
in
{
  options.services.nixron.apps.vaultwarden = applib.mkAppOptions {
    id = "vaultwarden";
    name = "Vaultwarden";
    defaultSubdomain = "vault";
  };

  config = lib.mkIf (cfg.enable && app.enable) {
    services.vaultwarden = {
      enable = true;
      config = {
        DOMAIN = "https://${host}";
        SIGNUPS_ALLOWED = false;
        ROCKET_ADDRESS = "127.0.0.1";
        ROCKET_PORT = 8222;
      };
    };

    services.nginx.virtualHosts.${host} = {
      forceSSL = cfg.acme.enable;
      enableACME = cfg.acme.enable;
      locations."/" = {
        proxyPass = "http://127.0.0.1:8222";
        proxyWebsockets = true;
      };
    };

    systemd.tmpfiles.rules = [
      "d ${cfg.dataDir}/apps/vaultwarden 0750 nixron nixron -"
    ];
  };
}
