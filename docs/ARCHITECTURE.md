# Nixron architecture

## Goal

Turn one NixOS machine into an app platform: curated apps, dashboard, users/SSO, mail, TLS/DNS, backups — Cloudron-shaped, NixOS-native.

## Truth model

1. Operator (or dashboard later) sets `services.nixron.*` in NixOS config.
2. Modules materialize nginx vhosts, app services, state under `/var/lib/nixron`.
3. `nixron-dashboard` serves UI/API on localhost; nginx terminates TLS for `my.<domain>`.
4. `nixron-agent` will apply store installs / rebuilds (scaffold: heartbeat only).

## App contract

Each App Store package:

- NixOS module under `modules/apps/`
- Catalog entry in `catalog/default.nix`
- Subdomain, optional SSO flag, backup paths
- Prefer existing `services.*` in nixpkgs when available

## Trust boundary

- Dashboard runs as user `nixron`.
- Agent is privileged (root) for future `nixos-rebuild` / activation — narrow this with a polkit/helper before production.
- Secrets live in `${dataDir}/secrets` (mode 0700).

## Non-goals

- Running upstream Cloudron binaries
- Copying Cloudron UI/assets/packages
- Multi-host fleet / MicroVM product (separate concerns)
