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
}
