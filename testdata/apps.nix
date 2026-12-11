{ lib, ... }: {
  services.nixron.apps.vaultwarden.enable = lib.mkDefault true;
  services.nixron.apps.vaultwarden.runtime = lib.mkDefault "nixos-container";
  services.nixron.apps.vaultwarden.subdomain = lib.mkDefault "vault";
  services.nixron.apps.gitea.enable = lib.mkDefault true;
  services.nixron.apps.gitea.runtime = lib.mkDefault "nixos-container";
  services.nixron.apps.gitea.subdomain = lib.mkDefault "git";
}
