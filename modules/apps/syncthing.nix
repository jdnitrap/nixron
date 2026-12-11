{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.services.nixron;
  app = cfg.apps.syncthing;
  applib = import ./lib.nix { inherit lib; };
  host = applib.appHostname cfg app.subdomain;
in
{
  options.services.nixron.apps.syncthing = (applib.mkAppOptions {
    id = "syncthing";
    name = "Syncthing";
    defaultSubdomain = "sync";
  }) // {
    runtime = lib.mkOption {
      type = lib.types.enum [ "host" "nixos-container" "podman" "incus" ];
      default = "host";
      description = "Runtime to use for Syncthing";
    };
  };

  config = lib.mkIf (cfg.enable && app.enable) {
    services.syncthing = lib.mkIf (app.runtime == "host") {
      enable = true;
      user = "nixron";
      group = "nixron";
      dataDir = "${cfg.dataDir}/apps/syncthing";
      settings.gui = {
        enabled = true;
        address = "127.0.0.1:8384";
      };
    };

    services.nginx.virtualHosts.${host} = lib.mkIf (app.runtime == "host") {
      forceSSL = cfg.acme.enable;
      enableACME = cfg.acme.enable;
      locations."/" = {
        proxyPass = "http://127.0.0.1:8384";
        proxyWebsockets = true;
      };
    };

    systemd.tmpfiles.rules = [
      "d ${cfg.dataDir}/apps/syncthing 0750 nixron nixron -"
    ];
  };
}
