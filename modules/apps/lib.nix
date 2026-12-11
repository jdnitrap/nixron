{ lib }:
{
  # Shared option shape for Nixron App Store packages.
  mkAppOptions =
    {
      id,
      name,
      defaultSubdomain,
    }:
    {
      enable = lib.mkEnableOption "Nixron app: ${name}";

      subdomain = lib.mkOption {
        type = lib.types.str;
        default = defaultSubdomain;
        description = "Subdomain under services.nixron.domain for ${name}.";
      };

      autoUpdate = lib.mkOption {
        type = lib.types.bool;
        default = false;
        description = "Allow platform auto-updates for this app (when updater lands).";
      };
    };

  appHostname =
    cfg: subdomain: "${subdomain}.${cfg.domain}";

  # nixos-container IP allocation (10.233.x.0/24 ranges)
  # Each app gets a unique range to avoid collisions when multiple apps are enabled
  containerIPs = {
    vaultwarden = { host = "10.233.0.1"; local = "10.233.0.2"; };
    gitea = { host = "10.233.1.1"; local = "10.233.1.2"; };
    nextcloud = { host = "10.233.4.1"; local = "10.233.4.2"; };
    jellyfin = { host = "10.233.2.1"; local = "10.233.2.2"; };
    immich = { host = "10.233.5.1"; local = "10.233.5.2"; };
    bookstack = { host = "10.233.3.1"; local = "10.233.3.2"; };
  };
}
