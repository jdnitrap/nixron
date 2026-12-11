{
  config,
  lib,
  ...
}:
let
  cfg = config.services.nixron;
  bcfg = cfg.backup;
  inherit (lib)
    mkEnableOption
    mkOption
    mkIf
    types
    ;
in
{
  options.services.nixron.backup = {
    enable = mkEnableOption "Nixron encrypted backups" // {
      default = true;
    };

    sites = mkOption {
      type = types.attrsOf (
        types.submodule (
          { name, ... }:
          {
            options = {
              type = mkOption {
                type = types.enum [
                  "local"
                  "s3"
                  "b2"
                  "sftp"
                ];
                default = "local";
                description = "Backup destination type.";
              };
              path = mkOption {
                type = types.nullOr types.str;
                default = null;
                description = "Local path or S3 bucket URL.";
              };
              schedule = mkOption {
                type = types.str;
                default = "daily";
                description = "Human schedule label (wired to timers later).";
              };
              includeApps = mkOption {
                type = types.nullOr (types.listOf types.str);
                default = null;
                description = "Null = all apps; else only these app ids.";
              };
            };
          }
        )
      );
      default = {
        local = {
          type = "local";
          path = "${cfg.dataDir}/backups/local";
          schedule = "daily";
        };
      };
      description = "Named backup sites (Cloudron-style multi-site).";
    };
  };

  config = mkIf (cfg.enable && bcfg.enable) {
    systemd.tmpfiles.rules = lib.mapAttrsToList (
      name: site:
      let
        p = if site.path != null then site.path else "${cfg.dataDir}/backups/${name}";
      in
      "d ${p} 0750 nixron nixron -"
    ) bcfg.sites;

    environment.etc."nixron/backup.json".text = builtins.toJSON {
      enabled = true;
      sites = bcfg.sites;
      status = "scaffold";
    };
  };
}
