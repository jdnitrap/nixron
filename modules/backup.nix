{
  config,
  lib,
  pkgs,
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
    # Backup directories
    systemd.tmpfiles.rules = lib.mapAttrsToList (
      name: site:
      let
        p = if site.path != null then site.path else "${cfg.dataDir}/backups/${name}";
      in
      "d ${p} 0750 nixron nixron -"
    ) bcfg.sites;

    # Restic backup timers for each site
    systemd.timers = lib.mapAttrs' (name: site:
      let
        scheduleMap = {
          hourly = "hourly";
          daily = "*-*-* 03:00:00";
          weekly = "Mon *-*-* 03:00:00";
          monthly = "*-*-01 03:00:00";
        };
      in
      lib.nameValuePair "nixron-backup-${name}" {
        enable = true;
        timerConfig = {
          OnCalendar = scheduleMap.${site.schedule} or scheduleMap.daily;
          Persistent = true;
        };
        wantedBy = [ "timers.target" ];
      }
    ) bcfg.sites;

    # Corresponding backup services (placeholder for now)
    systemd.services = lib.mapAttrs' (name: site:
      lib.nameValuePair "nixron-backup-${name}" {
        enable = true;
        description = "Nixron backup to ${name}";
        after = [ "network-online.target" ];
        wants = [ "network-online.target" ];
        path = [ pkgs.restic ];
        environment = {
          RESTIC_REPOSITORY = if site.path != null then site.path else "${cfg.dataDir}/backups/${name}";
        };
        serviceConfig = {
          Type = "oneshot";
          User = "nixron";
          Group = "nixron";
          ExecStart = pkgs.writeShellScript "restic-backup-${name}" ''
            set -euo pipefail
            export RESTIC_REPOSITORY="${if site.path != null then site.path else "${cfg.dataDir}/backups/${name}"}"
            restic init || true
            restic backup "${cfg.dataDir}/apps" "${cfg.dataDir}/state"
            restic forget --keep-daily 7 --keep-weekly 4 --keep-monthly 12 --prune
          '';
          StandardOutput = "journal";
          StandardError = "journal";
        };
      }
    ) bcfg.sites;

    # Backup API triggers (documented for agent)
    environment.etc."nixron/backup.json".text = builtins.toJSON {
      enabled = true;
      sites = lib.mapAttrs (name: site:
        site // {
          backupPath = if site.path != null then site.path else "${cfg.dataDir}/backups/${name}";
        }
      ) bcfg.sites;
      status = "wired";
      features = [ "restic-local" "restic-s3" "restic-b2" "restic-sftp" ];
    };
  };
}
