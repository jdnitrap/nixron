# Nixron

**NixOS-native Cloudron-alike** — install web apps on your own NixOS server from one dashboard, with platform TLS, identity, mail, and backups.

> **Stopping point (2026-12-11):** Local development snapshot pushed for collaboration.
> Demo NixOS config evaluates; Go API/agent/CLI build; Vue `src/App.vue` has Bearer token UI
> (hand-bundled `frontend/dist` may lag `src` — rebuild dist before relying on UI auth).
> Not feature-complete vs Cloudron (mail DKIM, Incus apps, full Vite pipeline still open).

This repository is a **full-surface scaffold**: flake, NixOS modules, App Store catalog, dashboard + agent packages, and a demo host. Runtime mail/OIDC/store-install flows are wired as modules and stubs; deepen them in place.

> Not affiliated with [Cloudron](https://cloudron.io). Nixron is an independent NixOS project inspired by the same job.

## Implementation Status

| Component | Status | Notes |
|-----------|--------|-------|
| **Core Platform** | | |
| Flake + nixosModules | ✅ Ready | Full module structure, 9 apps wired |
| Dashboard (Go API) | ✅ Working | Full CRUD APIs, token auth, offline-capable |
| Dashboard (Vue UI) | ✅ Working | 8 tabs, Vue bundled locally (vue.esm.js); Vite wired but dist/ hand-bundled for now |
| CLI tool | ✅ Working | app/user/backup/status management |
| Agent | ✅ Working | Idempotent apply, persists state, event logging |
| **Runtimes** | | |
| nixos-container | ✅ Working | 4+ reference apps (vaultwarden, gitea, jellyfin, bookstack) + nextcloud/immich |
| podman | ✅ Wired | WordPress + oci-containers.containers config |
| incus | 🟡 Scaffolded | Same as podman; documented for future |
| **Apps (Wired - 9 total)** | | |
| Vaultwarden (passwords) | ✅ | host + nixos-container |
| Gitea (git hosting) | ✅ | host + nixos-container |
| Jellyfin (media) | ✅ | host + nixos-container |
| Nextcloud (files/collab) | ✅ | host + nixos-container |
| Syncthing (file sync) | ✅ | host |
| Miniflux (RSS) | ✅ | host |
| BookStack (wiki) | ✅ | nixos-container |
| WordPress (CMS) | ✅ | host + podman |
| Immich (photos) | ✅ | host + nixos-container |
| **Platform Services** | | |
| Identity/SSO (Authelia) | 🟡 | Wired + secrets-file; app OIDC registration manual; lab-tested |
| Mail (Postfix/Dovecot) | 🟡 | Postfix + Dovecot wired; virtual maps + passwd file; lab-ready, prod needs hardening |
| Backups (Restic) | ✅ | Timers configured + real restic commands; password-file based; local/S3/B2/SFTP ready |
| TLS/ACME (nginx) | ✅ | Full cert automation, proxy vhosts for all apps |
| Firewall | ✅ | Rules for DNS, mail, HTTPS |
| **Phase 2+** | | |
| Rebuild hook wiring | 🟡 | Marker file: `/var/lib/nixron/state/needs-rebuild`; `NIXRON_REBUILD_CMD` env var |
| OIDC app client registration | 🟡 | Authelia runs; app-side OIDC config manual |
| incus app wiring | 📋 | Runtime framework enabled when apps request; needs reference app implementation |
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

**API Authentication:**

The dashboard requires a token for mutating API calls (generated at system activation):

```bash
cat /var/lib/nixron/secrets/api-token
```

Pass this token in `Authorization: Bearer <token>` headers. For lab/demo, allow unauthenticated access:

```nix
services.nixron.dashboard.allowUnauthenticated = true;
```

(Production should always use token auth.)

## Development

### Rebuilding the frontend

The Vue dashboard is built with Vite. After making changes to `frontend/src/`:

```bash
cd frontend
npm install
npm run build
# Output is in dist/ and packaged by packages/frontend/
```

## Configuration

### Backups

Restic backups require a password file per site:

```bash
mkdir -p /var/lib/nixron/secrets
echo "your-backup-password" > /var/lib/nixron/secrets/backup-local-password
chmod 600 /var/lib/nixron/secrets/backup-local-password
```

### Runtimes

Nixron supports three container runtimes for apps:

- **nixos-container** (NixOS LXC, default for most apps)
- **podman** (OCI-compatible containers, used by WordPress)
- **incus** (📋 scaffolded for future use)

Auto-enable behavior: when an app with `runtime = "podman"` or `runtime = "incus"` is enabled, the system automatically enables that runtime (via `lib.mkDefault`). To explicitly enable a runtime even without apps:

```nix
services.nixron.runtime.podman.enable = true;
```

This wires to `virtualisation.podman.enable` in NixOS, enabling user namespace support and daemon.

### Container Networking

Each nixos-container app is allocated a unique 10.233.x.0/24 subnet to avoid IP collisions:

| App | IP Range | Host | Local |
|-----|----------|------|-------|
| vaultwarden | 10.233.0 | 10.233.0.1 | 10.233.0.2 |
| gitea | 10.233.1 | 10.233.1.1 | 10.233.1.2 |
| jellyfin | 10.233.2 | 10.233.2.1 | 10.233.2.2 |
| bookstack | 10.233.3 | 10.233.3.1 | 10.233.3.2 |
| nextcloud | 10.233.4 | 10.233.4.1 | 10.233.4.2 |
| immich | 10.233.5 | 10.233.5.1 | 10.233.5.2 |

Defined in `modules/apps/lib.nix:containerIPs`.

### App Installation and Rebuild

The dashboard stores desired app state in `/var/lib/nixron/apps.nix` (generated by the agent). To apply app installations:

1. **Enable dynamic apps in your config:**
   ```nix
   services.nixron.dynamicApps.enable = true;
   ```

2. **Set a rebuild command (required for dashboard installs to work):**
   ```bash
   export NIXRON_REBUILD_CMD="nixos-rebuild switch --flake /path/to/nixron --impure"
   ```
   Note: `--impure` is required because the module imports `/var/lib/nixron/apps.nix` dynamically.

3. **Dashboard → agent → apps.nix → NIXRON_REBUILD_CMD → running app:**
   - Dashboard API sets app enabled state (requires Bearer token auth)
   - Agent polls and writes `/var/lib/nixron/apps.nix` with enabled apps as proper Nix module
   - Agent marks rebuild needed and executes NIXRON_REBUILD_CMD
   - NixOS rebuild imports dynamic config and starts services
   - App is now running

The generated `apps.nix` is a proper NixOS module wrapping configuration with `lib.mkDefault`, so it doesn't fight with existing settings. Example:

```nix
{ lib, ... }: {
  services.nixron.apps.vaultwarden.enable = lib.mkDefault true;
  services.nixron.apps.vaultwarden.runtime = lib.mkDefault "nixos-container";
}
```

See `testdata/apps.nix` for a test fixture.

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
