{
  config,
  lib,
  ...
}:
let
  cfg = config.services.nixron;
  app = cfg.apps.bookstack;
  applib = import ./lib.nix { inherit lib; };
  host = applib.appHostname cfg app.subdomain;
in
{
  options.services.nixron.apps.bookstack = (applib.mkAppOptions {
    id = "bookstack";
    name = "BookStack";
    defaultSubdomain = "wiki";
  }) // {
    runtime = lib.mkOption {
      type = lib.types.enum [ "host" "nixos-container" "podman" "incus" ];
      default = "nixos-container";
      description = "Runtime to use for BookStack";
    };
  };

  config = lib.mkIf (cfg.enable && app.enable) {
    # BookStack requires database and PHP; for now document container path
    # Host deployment would need PHP stack

    containers.bookstack = lib.mkIf (app.runtime == "nixos-container") {
      autoStart = true;
      privateNetwork = true;
      hostAddress = "10.233.3.1";
      localAddress = "10.233.3.2";
      config = { pkgs, ... }: {
        networking.firewall.allowedTCPPorts = [ 80 ];
        services.mysql = {
          enable = true;
          package = pkgs.mysql80;
        };
        # TODO: Wire full BookStack PHP stack in container
        system.stateVersion = "24.05";
      };
    };

    services.nginx.virtualHosts.${host} = lib.mkIf (app.runtime != "podman" && app.runtime != "incus") {
      forceSSL = cfg.acme.enable;
      enableACME = cfg.acme.enable;
      locations."/" = {
        proxyPass = if app.runtime == "nixos-container"
          then "http://10.233.3.2:80"
          else "http://127.0.0.1:8085";
        proxyWebsockets = true;
      };
    };

    systemd.tmpfiles.rules = [
      "d ${cfg.dataDir}/apps/bookstack 0750 nixron nixron -"
    ];
  };
}
