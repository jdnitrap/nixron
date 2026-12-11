{
  version = 1;
  platform = "nixron";
  apps = [
    {
      id = "nextcloud";
      name = "Nextcloud";
      description = "Files, calendar, contacts, collaboration";
      defaultSubdomain = "cloud";
      sso = true;
      backupPaths = [ "apps/nextcloud" ];
      status = "wired";
    }
    {
      id = "vaultwarden";
      name = "Vaultwarden";
      description = "Bitwarden-compatible password manager";
      defaultSubdomain = "vault";
      sso = false;
      backupPaths = [ "apps/vaultwarden" ];
      status = "wired";
    }
    {
      id = "wordpress";
      name = "WordPress";
      description = "Blogging and CMS";
      defaultSubdomain = "blog";
      sso = false;
      backupPaths = [ "apps/wordpress" ];
      status = "scaffold";
    }
    {
      id = "gitea";
      name = "Gitea";
      description = "Git hosting";
      defaultSubdomain = "git";
      sso = true;
      backupPaths = [ "apps/gitea" ];
      status = "wired";
    }
    {
      id = "immich";
      name = "Immich";
      description = "Photo and video backup";
      defaultSubdomain = "photos";
      sso = true;
      backupPaths = [ "apps/immich" ];
      status = "scaffold";
    }
  ];
}
