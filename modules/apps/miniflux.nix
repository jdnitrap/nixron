{
  config,
  lib,
  ...
}:
let
  cfg = config.services.nixron;
  app = cfg.apps.miniflux;
  applib = import ./lib.nix { inherit lib; };
  host = applib.appHostname cfg app.subdomain;
in
{
  options.services.nixron.apps.miniflux = (applib.mkAppOptions {
    id = "miniflux";
    name = "Miniflux";
    defaultSubdomain = "feeds";
  }) // {
    runtime = lib.mkOption {
      type = lib.types.enum [ "host" "nixos-container" "podman" "incus" ];
      default = "host";
      description = "Runtime to use for Miniflux";
    };
  };

  config = lib.mkIf (cfg.enable && app.enable) {
    services.miniflux = lib.mkIf (app.runtime == "host") {
      enable = true;
      config = {
        LISTEN_ADDR = "127.0.0.1:8084";
      };
    };

    services.nginx.virtualHosts.${host} = lib.mkIf (app.runtime == "host") {
      forceSSL = cfg.acme.enable;
      enableACME = cfg.acme.enable;
      locations."/" = {
        proxyPass = "http://127.0.0.1:8084";
        proxyWebsockets = true;
      };
    };

    systemd.tmpfiles.rules = [
      "d ${cfg.dataDir}/apps/miniflux 0750 nixron nixron -"
    ];
  };
}
