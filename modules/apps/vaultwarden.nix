{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.services.nixron;
  app = cfg.apps.vaultwarden;
  applib = import ./lib.nix { inherit lib; };
  host = applib.appHostname cfg app.subdomain;
  ips = applib.containerIPs.vaultwarden;
in
{
  options.services.nixron.apps.vaultwarden = (applib.mkAppOptions {
    id = "vaultwarden";
    name = "Vaultwarden";
    defaultSubdomain = "vault";
  }) // {
    runtime = lib.mkOption {
      type = lib.types.enum [ "host" "nixos-container" "podman" "incus" ];
      default = "nixos-container";
      description = "Runtime to use for Vaultwarden";
    };
  };

  config = lib.mkIf (cfg.enable && app.enable) {
    # Host runtime (default)
    services.vaultwarden = lib.mkIf (app.runtime == "host") {
      enable = true;
      config = {
        DOMAIN = "https://${host}";
        SIGNUPS_ALLOWED = false;
        ROCKET_ADDRESS = "127.0.0.1";
        ROCKET_PORT = 8222;
      };
    };

    # nixos-container runtime
    containers.vaultwarden = lib.mkIf (app.runtime == "nixos-container") {
      autoStart = true;
      privateNetwork = true;
      hostAddress = ips.host;
      localAddress = ips.local;
      config = { pkgs, ... }: {
        networking.firewall.allowedTCPPorts = [ 80 ];
        services.vaultwarden = {
          enable = true;
          config = {
            DOMAIN = "https://${host}";
            SIGNUPS_ALLOWED = false;
            ROCKET_ADDRESS = "0.0.0.0";
            ROCKET_PORT = 80;
          };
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
          then "http://${ips.local}:80"
          else "http://127.0.0.1:8222";
        proxyWebsockets = true;
      };
    };

    systemd.tmpfiles.rules = [
      "d ${cfg.dataDir}/apps/vaultwarden 0750 nixron nixron -"
    ];
  };
}
