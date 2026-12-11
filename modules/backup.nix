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
    systemd.tmpfiles.rules = [
      "d ${cfg.dataDir}/secrets 0700 nixron nixron -"
    ] ++ lib.mapAttrsToList (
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

    # Corresponding backup services
    systemd.services = lib.mapAttrs' (name: site:
      let
        repoPath = if site.path != null then site.path else "${cfg.dataDir}/backups/${name}";
      in
      lib.nameValuePair "nixron-backup-${name}" {
        enable = true;
        description = "Nixron backup to ${name}";
        after = [ "network-online.target" ];
        wants = [ "network-online.target" ];
        path = [ pkgs.restic ];
        environment = {
          RESTIC_REPOSITORY = repoPath;
          RESTIC_PASSWORD_FILE = "${cfg.dataDir}/secrets/backup-${name}-password";
        };
        serviceConfig = {
          Type = "oneshot";
          User = "nixron";
          Group = "nixron";
          PrivateTmp = true;
          NoNewPrivileges = true;
          ExecStart = pkgs.writeShellScript "restic-backup-${name}" ''
            set -euo pipefail

            # Verify password file exists
            if [ ! -f "$RESTIC_PASSWORD_FILE" ]; then
              echo "Password file missing: $RESTIC_PASSWORD_FILE" >&2
              echo "Create it with: echo 'your-password' > $RESTIC_PASSWORD_FILE" >&2
              exit 1
            fi

            # Initialize repo if needed
            restic cat config >/dev/null 2>&1 || restic init

            # Backup apps, state, and identity directories
            restic backup \
              "${cfg.dataDir}/apps" \
              "${cfg.dataDir}/state" \
              "${cfg.dataDir}/identity" \
              2>&1 | logger -t restic-backup-${name}

            # Prune old snapshots
            restic forget --keep-daily 7 --keep-weekly 4 --keep-monthly 12 --prune \
              2>&1 | logger -t restic-backup-${name}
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
      setup = "Create password file: echo 'your-password' > ${cfg.dataDir}/secrets/backup-{sitename}-password";
    };
  };
}
