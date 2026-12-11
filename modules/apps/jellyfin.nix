{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.services.nixron;
  app = cfg.apps.jellyfin;
  applib = import ./lib.nix { inherit lib; };
  host = applib.appHostname cfg app.subdomain;
  ips = applib.containerIPs.jellyfin;
in
{
  options.services.nixron.apps.jellyfin = (applib.mkAppOptions {
    id = "jellyfin";
    name = "Jellyfin";
    defaultSubdomain = "media";
  }) // {
    runtime = lib.mkOption {
      type = lib.types.enum [ "host" "nixos-container" "podman" "incus" ];
      default = "nixos-container";
      description = "Runtime to use for Jellyfin";
    };
  };

  config = lib.mkIf (cfg.enable && app.enable) {
    # Host runtime
    services.jellyfin = lib.mkIf (app.runtime == "host") {
      enable = true;
    };

    # nixos-container runtime
    containers.jellyfin = lib.mkIf (app.runtime == "nixos-container") {
      autoStart = true;
      privateNetwork = true;
      hostAddress = ips.host;
      localAddress = ips.local;
      config = { pkgs, ... }: {
        networking.firewall.allowedTCPPorts = [ 8096 ];
        services.jellyfin = {
          enable = true;
        };
        system.stateVersion = config.system.stateVersion;
      };
    };

    # Proxy vhost
    services.nginx.virtualHosts.${host} = lib.mkIf (app.runtime != "podman" && app.runtime != "incus") {
      forceSSL = cfg.acme.enable;
      enableACME = cfg.acme.enable;
      locations."/" = {
        proxyPass = if app.runtime == "nixos-container"
          then "http://${ips.local}:8096"
          else "http://127.0.0.1:8096";
        proxyWebsockets = true;
      };
    };

    systemd.tmpfiles.rules = [
      "d ${cfg.dataDir}/apps/jellyfin 0750 nixron nixron -"
    ];
  };
}
