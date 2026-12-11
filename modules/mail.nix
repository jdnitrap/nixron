{
  config,
  lib,
  ...
}:
let
  cfg = config.services.nixron;
  mcfg = cfg.mail;
  inherit (lib)
    mkEnableOption
    mkOption
    mkIf
    types
    ;
in
{
  options.services.nixron.mail = {
    enable = mkEnableOption "Nixron built-in mail server (platform feature)";

    domains = mkOption {
      type = types.listOf types.str;
      default = [ cfg.domain ];
      defaultText = "[ services.nixron.domain ]";
      description = "Mail domains.";
    };

    openFirewall = mkOption {
      type = types.bool;
      default = true;
      description = "Open SMTP/submission/IMAP ports when mail is enabled.";
    };
  };

  config = mkIf (cfg.enable && mcfg.enable) {
    networking.firewall.allowedTCPPorts = lib.mkIf mcfg.openFirewall [
      25   # SMTP
      465  # SMTPS
      587  # Submission
      993  # IMAPS
      143  # IMAP
    ];

    # Mail directory structure
    systemd.tmpfiles.rules = [
      "d ${cfg.dataDir}/mail 0750 postfix postfix -"
      "d ${cfg.dataDir}/mail/vmail 0750 vmail vmail -"
    ];

    # Minimal Postfix + Dovecot mail server
    services.postfix = {
      enable = true;
      origin = cfg.domain;
      relayHost = "";
      networks = [ "127.0.0.0/8" ];
      config = {
        myhostname = "mail.${cfg.domain}";
        mydomain = cfg.domain;
        mynetworks = "127.0.0.0/8 [::1]/128";
        virtual_mailbox_domains = lib.concatStringsSep ", " mcfg.domains;
        virtual_mailbox_base = "${cfg.dataDir}/mail/vmail";
        virtual_mailbox_maps = "hash:${cfg.dataDir}/mail/vmailbox";
        virtual_alias_maps = "hash:${cfg.dataDir}/mail/virtual";
        virtual_uid_maps = "static:997";
        virtual_gid_maps = "static:997";
      };
    };

    services.dovecot2 = {
      enable = true;
      protocols = [ "imap" ];
      mailLocation = "maildir:${cfg.dataDir}/mail/vmail/%u";
      extraConfig = ''
        service auth {
          unix_listener /var/spool/postfix/private/auth {
            mode = 0666
            user = postfix
            group = postfix
          }
        }
        passdb {
          driver = static
          args = password=password
        }
        userdb {
          driver = static
          args = uid=vmail gid=vmail home=${cfg.dataDir}/mail/vmail/%u
        }
      '';
    };

    # vmail user for mail storage
    users.users.vmail = {
      uid = 997;
      group = "vmail";
      home = "${cfg.dataDir}/mail/vmail";
      createHome = false;
      shell = "/run/current-system/sw/bin/nologin";
    };

    users.groups.vmail.gid = 997;

    environment.etc."nixron/mail.json".text = builtins.toJSON {
      enabled = true;
      domains = mcfg.domains;
      status = "wired";
      dns = {
        mx = "mail.${cfg.domain}";
        spf = "v=spf1 mx -all";
        dkim = "TODO: generate DKIM key";
        dmarc = "v=DMARC1; p=quarantine";
      };
      ports = {
        smtp = 25;
        submission = 587;
        smtps = 465;
        imap = 143;
        imaps = 993;
      };
    };
  };
}
