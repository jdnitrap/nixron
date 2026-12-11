{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.services.nixron;
  app = cfg.apps.wordpress;
  applib = import ./lib.nix { inherit lib; };
  host = applib.appHostname cfg app.subdomain;
in
{
  options.services.nixron.apps.wordpress = (applib.mkAppOptions {
    id = "wordpress";
    name = "WordPress";
    defaultSubdomain = "blog";
  }) // {
    runtime = lib.mkOption {
      type = lib.types.enum [ "host" "nixos-container" "podman" "incus" ];
      default = "podman";
      description = "Runtime to use for WordPress";
    };
  };

  config = lib.mkIf (cfg.enable && app.enable) {
    # Host runtime (PHP + MySQL via system services)
    services.nginx.virtualHosts.${host} = {
      forceSSL = cfg.acme.enable;
      enableACME = cfg.acme.enable;
      locations."/" = if app.runtime == "host"
        then {
          root = "${cfg.dataDir}/apps/wordpress/htdocs";
          extraConfig = ''
            try_files $uri $uri/ /index.php?$args;
          '';
        }
        else {
          proxyPass = if app.runtime == "podman"
            then "http://127.0.0.1:8003"
            else "http://127.0.0.1:8003";
          proxyWebsockets = true;
        };
    };

    # Create podman network for WordPress before containers start
    systemd.services.podman-network-wordpress = lib.mkIf (app.runtime == "podman") {
      description = "Create podman network for WordPress";
      type = "oneshot";
      path = [ pkgs.podman ];
      serviceConfig = {
        RemainAfterExit = true;
      };
      script = ''
        podman network exists wordpress || podman network create wordpress
      '';
      wantedBy = [ "multi-user.target" ];
      before = [ "podman-wordpress-db.service" "podman-wordpress.service" ];
    };

    # Podman OCI container runtime for WordPress (with companion MariaDB)
    virtualisation.oci-containers.containers.wordpress-db = lib.mkIf (app.runtime == "podman") {
      image = "mariadb:latest";
      networks = [ "wordpress" ];
      environment = {
        MARIADB_DATABASE = "wordpress";
        MARIADB_USER = "wordpress";
        MARIADB_PASSWORD = "changeme";
        MARIADB_ROOT_PASSWORD = "rootchangeme";
      };
      volumes = [ "${cfg.dataDir}/apps/wordpress/db:/var/lib/mysql" ];
    };

    virtualisation.oci-containers.containers.wordpress = lib.mkIf (app.runtime == "podman") {
      image = "wordpress:latest";
      ports = [ "127.0.0.1:8003:80" ];
      networks = [ "wordpress" ];
      dependsOn = [ "wordpress-db" ];
      environment = {
        WORDPRESS_DB_HOST = "wordpress-db";
        WORDPRESS_DB_NAME = "wordpress";
        WORDPRESS_DB_USER = "wordpress";
        WORDPRESS_DB_PASSWORD = "changeme";
      };
      volumes = [ "${cfg.dataDir}/apps/wordpress/data:/var/www/html" ];
    };

    systemd.tmpfiles.rules = [
      "d ${cfg.dataDir}/apps/wordpress 0750 nixron nixron -"
      "d ${cfg.dataDir}/apps/wordpress/htdocs 0750 nixron nixron -"
      "d ${cfg.dataDir}/apps/wordpress/data 0750 nixron nixron -"
      "d ${cfg.dataDir}/apps/wordpress/db 0750 nixron nixron -"
    ];

    environment.etc."nixron/apps/wordpress.json".text = builtins.toJSON {
      id = "wordpress";
      host = host;
      status = if app.runtime == "podman" then "wired-podman" else "scaffold";
    };
  };
}
