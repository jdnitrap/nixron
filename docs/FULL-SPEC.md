# Nixron — full product surface

Independent NixOS implementation of a Cloudron-class platform.

## Delivered in-repo (scaffold)

- Install path via flake module + demo host
- Domain → `my.<domain>` dashboard
- App modules: Nextcloud, Vaultwarden, Gitea (wired); WordPress, Immich (reserved)
- TLS/ACME hooks, identity state, mail module, multi-site backup config, firewall baseline
- Dashboard + agent packages
- Public catalog metadata

## Roadmap to runtime-complete

1. **Store install API** — dashboard writes desired apps → agent updates config → rebuild/switch
2. **OIDC** — real issuer + app clients
3. **Mail** — Postfix/Dovecot/Rspamd or `nixos-mailserver` integration + DNS checks UI
4. **Backups** — restic/borg jobs per site + restore wizard
5. **Catalog growth** — package SDK, CI smoke tests, community channel
6. **Migrate server** — full backup set restore onto new NixOS box

## Effort honesty

Scaffold ≠ finished product. Mail + SSO + polished store UX are multi-month work.
