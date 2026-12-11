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
      "d ${cfg.dataDir}/mail 0750 nixron nixron -"
      "d ${cfg.dataDir}/mail/vmail 0750 nixron nixron -"
      "d ${cfg.dataDir}/mail/certs 0700 nixron nixron -"
    ];

    # Postfix mail server
    services.postfix = {
      enable = true;
      setgidGroup = "postdrop";
      hostname = lib.head mcfg.domains;
      origin = lib.head mcfg.domains;
      relayDomains = mcfg.domains;
      virtualAliasMaps = "hash:${cfg.dataDir}/mail/virtual";
      config = {
        virtual_mailbox_domains = lib.concatStringsSep "," mcfg.domains;
        virtual_mailbox_base = "${cfg.dataDir}/mail/vmail";
        virtual_mailbox_maps = "hash:${cfg.dataDir}/mail/vmailbox";
        virtual_uid_maps = "static:nixron";
        virtual_gid_maps = "static:nixron";
      };
    };

    # Dovecot IMAP/POP3
    services.dovecot2 = {
      enable = true;
      protocols = [ "imap" "pop3" ];
      mailstoreType = "maildir";
      mailLocation = "${cfg.dataDir}/mail/vmail/%u";
      sslServerCert = "/etc/nixron/mail/certs/cert.pem";
      sslServerKey = "/etc/nixron/mail/certs/key.pem";
    };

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
