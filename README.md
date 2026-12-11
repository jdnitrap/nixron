# Nixron

**NixOS-native Cloudron-alike** — install web apps on your own NixOS server from one dashboard, with platform TLS, identity, mail, and backups.

This repository is a **full-surface scaffold**: flake, NixOS modules, App Store catalog, dashboard + agent packages, and a demo host. Runtime mail/OIDC/store-install flows are wired as modules and stubs; deepen them in place.

> Not affiliated with [Cloudron](https://cloudron.io). Nixron is an independent NixOS project inspired by the same job.

## Features (platform surface)

| Area | Status in this repo |
|------|---------------------|
| Flake + `nixosModules.nixron` | Ready |
| Dashboard UI + JSON API | ✅ Working (Go + Vue) |
| CLI tool (nixron) | ✅ Working (app/user/backup/status) |
| Deploy/status agent | ✅ Runs; rebuilds not yet wired |
| Catalog (48 apps) | ✅ Loaded + browsable in dashboard |
| App install/remove | ✅ API + UI; runtime apply via agent |
| nginx + ACME proxy | Module |
| Identity / SSO | Module + state dirs (OIDC wiring TODO) |
| Mail (platform) | Module scaffold (Postfix/Dovecot TODO) |
| Backups | Store + UI (restic/borg jobs TODO) |
| Firewall baseline | Module |
| Runtimes | nixos-container / podman / incus (modules added) |
| Nextcloud / Vaultwarden / Gitea | Catalog entries ready; NixOS wiring TODO |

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
