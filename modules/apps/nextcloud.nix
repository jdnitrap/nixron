{
  config,
  lib,
  ...
}:
let
  cfg = config.services.nixron;
  app = cfg.apps.nextcloud;
  applib = import ./lib.nix { inherit lib; };
  host = applib.appHostname cfg app.subdomain;
in
{
  options.services.nixron.apps.nextcloud = applib.mkAppOptions {
    id = "nextcloud";
    name = "Nextcloud";
    defaultSubdomain = "cloud";
  };

  config = lib.mkIf (cfg.enable && app.enable) {
    services.nextcloud = {
      enable = true;
      hostName = host;
      https = cfg.acme.enable;
      config = {
        adminuser = "admin";
        adminpassFile = "${cfg.dataDir}/secrets/nextcloud-admin-pass";
        dbtype = "sqlite";
      };
    };

    services.nginx.virtualHosts.${host} = {
      forceSSL = cfg.acme.enable;
      enableACME = cfg.acme.enable;
    };

    systemd.tmpfiles.rules = [
      "d ${cfg.dataDir}/apps/nextcloud 0750 nixron nixron -"
      "f ${cfg.dataDir}/secrets/nextcloud-admin-pass 0600 nextcloud nextcloud - changeme-set-before-prod"
    ];
  };
}
