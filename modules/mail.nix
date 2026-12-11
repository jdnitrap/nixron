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
      25
      465
      587
      993
    ];

    # Full Postfix/Dovecot/Rspamd stack is phase-complete work.
    # Scaffold reserves state and documents intent for operators.
    systemd.tmpfiles.rules = [
      "d ${cfg.dataDir}/mail 0750 nixron nixron -"
      "d ${cfg.dataDir}/mail/vmail 0750 nixron nixron -"
    ];

    environment.etc."nixron/mail.json".text = builtins.toJSON {
      enabled = true;
      domains = mcfg.domains;
      status = "scaffold-wire-nixos-mailserver-or-native-stack";
      dns = [
        "MX"
        "SPF"
        "DKIM"
        "DMARC"
      ];
    };
  };
}
