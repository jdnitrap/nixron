{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.services.nixron;
  app = cfg.apps.gitea;
  applib = import ./lib.nix { inherit lib; };
  host = applib.appHostname cfg app.subdomain;
in
{
  options.services.nixron.apps.gitea = (applib.mkAppOptions {
    id = "gitea";
    name = "Gitea";
    defaultSubdomain = "git";
  }) // {
    runtime = lib.mkOption {
      type = lib.types.enum [ "host" "nixos-container" "podman" "incus" ];
      default = "nixos-container";
      description = "Runtime to use for Gitea";
    };
  };

  config = lib.mkIf (cfg.enable && app.enable) {
    # Host runtime
    services.gitea = lib.mkIf (app.runtime == "host") {
      enable = true;
      appName = "Nixron Gitea";
      settings.server = {
        DOMAIN = host;
        ROOT_URL = "https://${host}/";
        HTTP_ADDR = "127.0.0.1";
        HTTP_PORT = 3001;
      };
    };

    # nixos-container runtime
    containers.gitea = lib.mkIf (app.runtime == "nixos-container") {
      autoStart = true;
      privateNetwork = true;
      hostAddress = "10.233.1.1";
      localAddress = "10.233.1.2";
      config = { pkgs, ... }: {
        networking.firewall.allowedTCPPorts = [ 80 ];
        services.gitea = {
          enable = true;
          appName = "Nixron Gitea";
          settings.server = {
            DOMAIN = host;
            ROOT_URL = "https://${host}/";
            HTTP_ADDR = "0.0.0.0";
            HTTP_PORT = 80;
          };
        };
        system.stateVersion = "24.05";
      };
    };

    # Proxy vhost
    services.nginx.virtualHosts.${host} = lib.mkIf (app.runtime != "podman" && app.runtime != "incus") {
      forceSSL = cfg.acme.enable;
      enableACME = cfg.acme.enable;
      locations."/" = {
        proxyPass = if app.runtime == "nixos-container"
          then "http://10.233.1.2:80"
          else "http://127.0.0.1:3001";
        proxyWebsockets = true;
      };
    };

    systemd.tmpfiles.rules = [
      "d ${cfg.dataDir}/apps/gitea 0750 nixron nixron -"
    ];
  };
}
