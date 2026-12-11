package store

type CatalogApp struct {
	ID               string `json:"id"`
	Name             string `json:"name"`
	Category         string `json:"category"`
	DefaultSubdomain string `json:"defaultSubdomain"`
	SSO              bool   `json:"sso"`
	Status           string `json:"status"`
	DefaultRuntime   string `json:"defaultRuntime"`
	PodmanImage      string `json:"podmanImage,omitempty"`
	IncusImage       string `json:"incusImage,omitempty"`
}

var BuiltinCatalog = []CatalogApp{
	{ID: "nextcloud", Name: "Nextcloud", Category: "files", DefaultSubdomain: "cloud", SSO: true, Status: "wired", DefaultRuntime: "nixos-container"},
	{ID: "vaultwarden", Name: "Vaultwarden", Category: "security", DefaultSubdomain: "vault", SSO: false, Status: "wired", DefaultRuntime: "nixos-container"},
	{ID: "gitea", Name: "Gitea", Category: "dev", DefaultSubdomain: "git", SSO: true, Status: "wired", DefaultRuntime: "nixos-container"},
	{ID: "forgejo", Name: "Forgejo", Category: "dev", DefaultSubdomain: "forge", SSO: true, Status: "wired", DefaultRuntime: "nixos-container"},
	{ID: "jellyfin", Name: "Jellyfin", Category: "media", DefaultSubdomain: "media", SSO: false, Status: "wired", DefaultRuntime: "nixos-container"},
	{ID: "immich", Name: "Immich", Category: "media", DefaultSubdomain: "photos", SSO: true, Status: "wired", DefaultRuntime: "nixos-container"},
	{ID: "navidrome", Name: "Navidrome", Category: "media", DefaultSubdomain: "music", SSO: false, Status: "wired", DefaultRuntime: "nixos-container"},
	{ID: "audiobookshelf", Name: "Audiobookshelf", Category: "media", DefaultSubdomain: "audiobooks", SSO: false, Status: "wired", DefaultRuntime: "nixos-container"},
	{ID: "syncthing", Name: "Syncthing", Category: "files", DefaultSubdomain: "sync", SSO: false, Status: "wired", DefaultRuntime: "nixos-container"},
	{ID: "paperless-ngx", Name: "Paperless-ngx", Category: "files", DefaultSubdomain: "paperless", SSO: true, Status: "wired", DefaultRuntime: "nixos-container"},
	{ID: "freshrss", Name: "FreshRSS", Category: "productivity", DefaultSubdomain: "rss", SSO: false, Status: "wired", DefaultRuntime: "nixos-container"},
	{ID: "miniflux", Name: "Miniflux", Category: "productivity", DefaultSubdomain: "feeds", SSO: true, Status: "wired", DefaultRuntime: "nixos-container"},
	{ID: "bookstack", Name: "BookStack", Category: "productivity", DefaultSubdomain: "wiki", SSO: true, Status: "wired", DefaultRuntime: "nixos-container"},
	{ID: "stirling-pdf", Name: "Stirling PDF", Category: "productivity", DefaultSubdomain: "pdf", SSO: false, Status: "wired", DefaultRuntime: "nixos-container"},
	{ID: "adguardhome", Name: "AdGuard Home", Category: "network", DefaultSubdomain: "adguard", SSO: false, Status: "wired", DefaultRuntime: "nixos-container"},
	{ID: "uptime-kuma", Name: "Uptime Kuma", Category: "ops", DefaultSubdomain: "status", SSO: false, Status: "wired", DefaultRuntime: "nixos-container"},
	{ID: "grafana", Name: "Grafana", Category: "ops", DefaultSubdomain: "grafana", SSO: true, Status: "wired", DefaultRuntime: "nixos-container"},
	{ID: "prometheus", Name: "Prometheus", Category: "ops", DefaultSubdomain: "prom", SSO: false, Status: "wired", DefaultRuntime: "nixos-container"},
	{ID: "gotify", Name: "Gotify", Category: "ops", DefaultSubdomain: "push", SSO: false, Status: "wired", DefaultRuntime: "nixos-container"},
	{ID: "matrix-synapse", Name: "Matrix Synapse", Category: "chat", DefaultSubdomain: "matrix", SSO: false, Status: "wired", DefaultRuntime: "nixos-container"},
	{ID: "element", Name: "Element Web", Category: "chat", DefaultSubdomain: "chat", SSO: false, Status: "wired", DefaultRuntime: "nixos-container"},
	{ID: "home-assistant", Name: "Home Assistant", Category: "iot", DefaultSubdomain: "hass", SSO: false, Status: "wired", DefaultRuntime: "nixos-container"},
	{ID: "firefly-iii", Name: "Firefly III", Category: "finance", DefaultSubdomain: "money", SSO: true, Status: "wired", DefaultRuntime: "nixos-container"},
	{ID: "actual", Name: "Actual Budget", Category: "finance", DefaultSubdomain: "budget", SSO: false, Status: "wired", DefaultRuntime: "nixos-container"},
	{ID: "mediawiki", Name: "MediaWiki", Category: "web", DefaultSubdomain: "mediawiki", SSO: false, Status: "wired", DefaultRuntime: "nixos-container"},
	{ID: "writefreely", Name: "WriteFreely", Category: "web", DefaultSubdomain: "write", SSO: false, Status: "wired", DefaultRuntime: "nixos-container"},
	{ID: "wordpress", Name: "WordPress", Category: "web", DefaultSubdomain: "blog", SSO: false, Status: "wired", DefaultRuntime: "podman", PodmanImage: "docker.io/library/wordpress:latest", IncusImage: "images:ubuntu/24.04"},
	{ID: "umami", Name: "Umami", Category: "analytics", DefaultSubdomain: "umami", SSO: false, Status: "wired", DefaultRuntime: "nixos-container"},
	{ID: "mealie", Name: "Mealie", Category: "home", DefaultSubdomain: "recipes", SSO: true, Status: "wired", DefaultRuntime: "nixos-container"},
	{ID: "grocy", Name: "Grocy", Category: "home", DefaultSubdomain: "grocy", SSO: false, Status: "wired", DefaultRuntime: "nixos-container"},
	{ID: "collabora", Name: "Collabora Online", Category: "office", DefaultSubdomain: "office", SSO: false, Status: "wired", DefaultRuntime: "nixos-container"},
	{ID: "roundcube", Name: "Roundcube", Category: "mail", DefaultSubdomain: "webmail", SSO: false, Status: "wired", DefaultRuntime: "nixos-container"},
	{ID: "gitlab", Name: "GitLab", Category: "dev", DefaultSubdomain: "gitlab", SSO: true, Status: "module", DefaultRuntime: "incus", IncusImage: "images:ubuntu/24.04"},
	{ID: "jitsi", Name: "Jitsi Meet", Category: "chat", DefaultSubdomain: "meet", SSO: false, Status: "module", DefaultRuntime: "podman", PodmanImage: "docker.io/jitsi/web:latest"},
	{ID: "outline", Name: "Outline", Category: "productivity", DefaultSubdomain: "notes", SSO: true, Status: "module", DefaultRuntime: "podman", PodmanImage: "docker.io/outlinewiki/outline:latest"},
	{ID: "photoprism", Name: "PhotoPrism", Category: "media", DefaultSubdomain: "photoprism", SSO: false, Status: "module", DefaultRuntime: "podman", PodmanImage: "docker.io/photoprism/photoprism:latest"},
	{ID: "plausible", Name: "Plausible", Category: "analytics", DefaultSubdomain: "analytics", SSO: false, Status: "module", DefaultRuntime: "podman"},
	{ID: "mattermost", Name: "Mattermost", Category: "chat", DefaultSubdomain: "team", SSO: true, Status: "module", DefaultRuntime: "podman"},
	{ID: "onlyoffice", Name: "ONLYOFFICE", Category: "office", DefaultSubdomain: "onlyoffice", SSO: false, Status: "module", DefaultRuntime: "podman"},
	{ID: "harbor", Name: "Harbor", Category: "dev", DefaultSubdomain: "registry", SSO: true, Status: "module", DefaultRuntime: "incus"},
	{ID: "woodpecker", Name: "Woodpecker CI", Category: "dev", DefaultSubdomain: "ci", SSO: true, Status: "module", DefaultRuntime: "nixos-container"},
	{ID: "wallabag", Name: "Wallabag", Category: "productivity", DefaultSubdomain: "read", SSO: true, Status: "wired", DefaultRuntime: "nixos-container"},
	{ID: "linkding", Name: "Linkding", Category: "productivity", DefaultSubdomain: "links", SSO: false, Status: "wired", DefaultRuntime: "nixos-container"},
	{ID: "changedetection", Name: "Changedetection", Category: "productivity", DefaultSubdomain: "watch", SSO: false, Status: "wired", DefaultRuntime: "nixos-container"},
	{ID: "healthchecks", Name: "Healthchecks", Category: "ops", DefaultSubdomain: "health", SSO: false, Status: "wired", DefaultRuntime: "nixos-container"},
	{ID: "filebrowser", Name: "File Browser", Category: "files", DefaultSubdomain: "files", SSO: false, Status: "wired", DefaultRuntime: "nixos-container"},
	{ID: "calibre-web", Name: "Calibre-Web", Category: "media", DefaultSubdomain: "library", SSO: false, Status: "wired", DefaultRuntime: "nixos-container"},
}
