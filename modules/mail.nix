{
  config,
  lib,
  pkgs,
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

    # Mail directory structure + virtual mailbox/alias maps
    systemd.tmpfiles.rules = [
      "d ${cfg.dataDir}/mail 0750 postfix postfix -"
      "d ${cfg.dataDir}/mail/vmail 0750 vmail vmail -"
      "f ${cfg.dataDir}/mail/vmailbox 0640 postfix postfix - admin@${cfg.domain} vmail:997:997"
      "f ${cfg.dataDir}/mail/virtual 0640 postfix postfix - postmaster@${cfg.domain} admin@${cfg.domain}"
    ];

    # Generate mail credentials and DKIM key at activation
    system.activationScripts.mail-secrets = mkIf mcfg.enable ''
      mkdir -p ${cfg.dataDir}/mail
      mkdir -p ${cfg.dataDir}/mail/dkim
      chmod 0700 ${cfg.dataDir}/mail/dkim

      if [ ! -f ${cfg.dataDir}/mail/passwd ]; then
        # Create initial passwd file with admin user (password: "changeme")
        # Generate hash using doveadm, store with format: user:hash
        HASH=$(${pkgs.dovecot}/bin/doveadm pw -s sha512-crypt -p changeme)
        echo "admin:$HASH" > ${cfg.dataDir}/mail/passwd
        chmod 0600 ${cfg.dataDir}/mail/passwd
        chown vmail:vmail ${cfg.dataDir}/mail/passwd
      fi

      # Generate DKIM key if not present (for postfix/opendkim)
      if [ ! -f ${cfg.dataDir}/mail/dkim/${cfg.domain}.private ]; then
        ${pkgs.openssl}/bin/openssl genrsa -out ${cfg.dataDir}/mail/dkim/${cfg.domain}.private.tmp 2048 2>/dev/null
        mv ${cfg.dataDir}/mail/dkim/${cfg.domain}.private.tmp ${cfg.dataDir}/mail/dkim/${cfg.domain}.private
        chmod 0600 ${cfg.dataDir}/mail/dkim/${cfg.domain}.private
        ${pkgs.openssl}/bin/openssl rsa -in ${cfg.dataDir}/mail/dkim/${cfg.domain}.private -pubout -out ${cfg.dataDir}/mail/dkim/${cfg.domain}.public
        chmod 0644 ${cfg.dataDir}/mail/dkim/${cfg.domain}.public
      fi
    '';

    # Create postfix virtual map hashes on startup
    systemd.services.postfix = {
      preStart = ''
        # Generate postfix virtual mailbox and alias map hashes
        if [ -f "${cfg.dataDir}/mail/vmailbox" ]; then
          ${pkgs.postfix}/sbin/postmap "${cfg.dataDir}/mail/vmailbox" || true
        fi
        if [ -f "${cfg.dataDir}/mail/virtual" ]; then
          ${pkgs.postfix}/sbin/postmap "${cfg.dataDir}/mail/virtual" || true
        fi
      '';
    };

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
        # Submission (587) for authenticated clients
        submission = "inet n - y - - smtpd -o syslog_name=postfix/submission -o smtpd_tls_security_level=encrypt";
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
          driver = passwd-file
          args = ${cfg.dataDir}/mail/passwd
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
      status = "wired-dkim-generated";
      dns = {
        mx = "mail.${cfg.domain}";
        spf = "v=spf1 mx -all";
        dkim_public_key_path = "${cfg.dataDir}/mail/dkim/${cfg.domain}.public";
        dkim_note = "Public key generated at activation; add to DNS as TXT record for DKIM signing";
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
