{
  config,
  lib,
  ...
}:
let
  cfg = config.services.nixron;
  app = cfg.apps.wordpress;
  applib = import ./lib.nix { inherit lib; };
  host = applib.appHostname cfg app.subdomain;
in
{
  options.services.nixron.apps.wordpress = applib.mkAppOptions {
    id = "wordpress";
    name = "WordPress";
    defaultSubdomain = "blog";
  };

  config = lib.mkIf (cfg.enable && app.enable) {
    # WordPress on NixOS is commonly via a container or custom module.
    # Scaffold reserves hostname + state; wire a concrete package in catalog work.
    services.nginx.virtualHosts.${host} = {
      forceSSL = cfg.acme.enable;
      enableACME = cfg.acme.enable;
      root = "${cfg.dataDir}/apps/wordpress/htdocs";
      locations."/".extraConfig = ''
        try_files $uri $uri/ /index.php?$args;
      '';
    };

    systemd.tmpfiles.rules = [
      "d ${cfg.dataDir}/apps/wordpress 0750 nixron nixron -"
      "d ${cfg.dataDir}/apps/wordpress/htdocs 0750 nixron nixron -"
    ];

    environment.etc."nixron/apps/wordpress.json".text = builtins.toJSON {
      id = "wordpress";
      host = host;
      status = "scaffold-needs-php-fpm-package";
    };
  };
}
