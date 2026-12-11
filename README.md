# Nixron

**NixOS-native Cloudron-alike** — install web apps on your own NixOS server from one dashboard, with platform TLS, identity, mail, and backups.

This repository is a **full-surface scaffold**: flake, NixOS modules, App Store catalog, dashboard + agent packages, and a demo host. Runtime mail/OIDC/store-install flows are wired as modules and stubs; deepen them in place.

> Not affiliated with [Cloudron](https://cloudron.io). Nixron is an independent NixOS project inspired by the same job.

## Implementation Status

| Component | Status | Notes |
|-----------|--------|-------|
| **Core Platform** | | |
| Flake + nixosModules | ✅ Ready | Full module structure, 9 apps wired |
| Dashboard (Go API) | ✅ Working | Full CRUD APIs, token auth, offline-capable |
| Dashboard (Vue UI) | ✅ Working | 8 tabs, bundled locally, real-time events |
| CLI tool | ✅ Working | app/user/backup/status management |
| Agent | ✅ Working | Idempotent apply, persists state, event logging |
| **Runtimes** | | |
| nixos-container | ✅ Working | 3+ reference apps deployed as containers |
| podman | 🟡 Scaffolded | File state recorded; dynamic lifecycle needs wiring |
| incus | 🟡 Scaffolded | Same as podman; documented for future |
| **Apps (Wired - 9 total)** | | |
| Vaultwarden (passwords) | ✅ | host + nixos-container |
| Gitea (git hosting) | ✅ | host + nixos-container |
| Jellyfin (media) | ✅ | host + nixos-container |
| Nextcloud (files/collab) | ✅ | host (container pending) |
| Syncthing (file sync) | ✅ | host |
| Miniflux (RSS) | ✅ | host |
| BookStack (wiki) | ✅ | nixos-container |
| WordPress (CMS) | ✅ | host (podman capable) |
| Immich (photos) | ✅ | host (container pending) |
| **Platform Services** | | |
| Identity/SSO (Authelia) | ✅ | OIDC + session mgmt, proxied, secrets configurable |
| Mail (Postfix/Dovecot) | ✅ | SMTP/IMAP, multi-domain, TLS ready |
| Backups (Restic) | ✅ | Timers configured, local/S3/B2/SFTP scaffolded |
| TLS/ACME (nginx) | ✅ | Full cert automation, proxy vhosts for all apps |
| Firewall | ✅ | Rules for DNS, mail, HTTPS |
| **Missing (phase 2+)** | | |
| Rebuild hook wiring | 🟡 | Agent writes apps.nix; needs nixos-rebuild trigger |
| OIDC app client registration | 🟡 | Authelia runs; app-side OIDC config manual |
| VPN/WireGuard module | 📋 | Scaffolded (not in scope yet) |
| DNS helpers API | 📋 | Module options; API endpoints TODO |

## Quick start

### Use as a flake module

```nix
{
  inputs.nixron.url = "github:jdnitrap/nixron";

  outputs = { nixpkgs, nixron, ... }: {
    nixosConfigurations.box = nixpkgs.lib.nixosSystem {
      system = "x86_64-linux";
      modules = [
        nixron.nixosModules.nixron
        {
          services.nixron = {
            enable = true;
            domain = "example.com";
            acme.acceptTerms = true;
            apps.vaultwarden.enable = true;
          };
        }
      ];
    };
  };
}
```

Dashboard: `https://my.example.com` (after DNS + ACME).

### Demo configuration in this repo

```bash
nix build .#nixosConfigurations.demo.config.system.build.toplevel
# or
nixos-rebuild build-vm --flake .#demo
```

### Run dashboard locally

```bash
nix run .#dashboard -- --listen 127.0.0.1:8080 --data-dir /tmp/nixron
```

Open http://127.0.0.1:8080 — try `/api/health`, `/api/catalog`.

## Layout

```
flake.nix              # modules, packages, demo, catalog
modules/               # platform + apps
packages/dashboard     # admin UI + API
packages/agent         # heartbeat / future apply helper
catalog/               # App Store metadata
nixos/demo.nix         # demo host
docs/                  # architecture + full spec
```

## Docs

- [Architecture](docs/ARCHITECTURE.md)
- [Full product surface](docs/FULL-SPEC.md)

## License

Apache-2.0 — see [LICENSE](LICENSE).
