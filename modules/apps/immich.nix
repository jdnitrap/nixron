{
  config,
  lib,
  ...
}:
let
  cfg = config.services.nixron;
  app = cfg.apps.immich;
  applib = import ./lib.nix { inherit lib; };
  host = applib.appHostname cfg app.subdomain;
in
{
  options.services.nixron.apps.immich = applib.mkAppOptions {
    id = "immich";
    name = "Immich";
    defaultSubdomain = "photos";
  };

  config = lib.mkIf (cfg.enable && app.enable) {
    # Immich packaging varies by nixpkgs revision; reserve integration surface.
    services.nginx.virtualHosts.${host} = {
      forceSSL = cfg.acme.enable;
      enableACME = cfg.acme.enable;
      locations."/" = {
        proxyPass = "http://127.0.0.1:2283";
        proxyWebsockets = true;
      };
    };

    systemd.tmpfiles.rules = [
      "d ${cfg.dataDir}/apps/immich 0750 nixron nixron -"
    ];

    environment.etc."nixron/apps/immich.json".text = builtins.toJSON {
      id = "immich";
      host = host;
      status = "scaffold-enable-services.immich-when-pinned";
    };
  };
}
