# Demo / VM-oriented host config for Nixron.
{
  lib,
  pkgs,
  ...
}:
{
  networking.hostName = "nixron-demo";

  services.nixron = {
    enable = true;
    domain = "example.com";
    adminEmail = "admin@example.com";
    acme.enable = false; # self-signed / no LE in local demo
    acme.acceptTerms = false;

    identity.enable = true;
    identity.authelia.enable = true;
    identity.authelia.jwtSecret = "demo-jwt-secret-min-32-characters!!";
    identity.authelia.sessionSecret = "demo-session-secret-min-32-chars!!";

    backup.enable = true;
    mail.enable = false; # Requires real SMTP setup

    apps = {
      vaultwarden.enable = true;
      vaultwarden.runtime = "nixos-container";
      vaultwarden.subdomain = "vault";
      gitea.enable = false;
      nextcloud.enable = false;
      wordpress.enable = false;
      immich.enable = false;
    };
  };

  # Local demo: hit dashboard on localhost without real DNS/TLS.
  services.nginx.virtualHosts."my.example.com" = lib.mkForce {
    listen = [
      {
        addr = "0.0.0.0";
        port = 80;
      }
    ];
    locations."/" = {
      proxyPass = "http://127.0.0.1:8080";
      proxyWebsockets = true;
    };
  };

  users.users.demo = {
    isNormalUser = true;
    extraGroups = [ "wheel" ];
    initialPassword = "demo";
  };

  services.openssh.enable = true;
  system.stateVersion = "25.11";

  # VM convenience
  virtualisation.vmVariant = {
    virtualisation.memorySize = 2048;
    virtualisation.cores = 2;
  };
}
