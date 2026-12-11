package platform

import (
	"encoding/json"
	"os"
	"path/filepath"
)

const Version = "0.3.0"

type Info struct {
	Domain    string `json:"domain"`
	Dashboard string `json:"dashboard"`
	DataDir   string `json:"dataDir"`
	Version   string `json:"version"`
	Runtime   string `json:"defaultRuntime"`
	Backend   string `json:"backend"`
}

func Env(key, fallback string) string {
	if v := os.Getenv(key); v != "" {
		return v
	}
	return fallback
}

func LoadInfo(dataDir string) Info {
	info := Info{
		Domain:    Env("NIXRON_DOMAIN", "example.com"),
		Dashboard: Env("NIXRON_DASHBOARD_HOST", ""),
		DataDir:   dataDir,
		Version:   Version,
		Runtime:   Env("NIXRON_DEFAULT_RUNTIME", "nixos-container"),
		Backend:   "go",
	}
	if info.Dashboard == "" {
		info.Dashboard = "my." + info.Domain
	}
	if b, err := os.ReadFile("/etc/nixron/platform.json"); err == nil {
		_ = json.Unmarshal(b, &info)
		info.Version = Version
		info.Backend = "go"
		if info.DataDir == "" {
			info.DataDir = dataDir
		}
	}
	return info
}

func EnsureDirs(dataDir string) error {
	subs := []string{
		"", "apps", "secrets", "backups", "state", "identity",
		"identity/users", "identity/groups", "mail", "events", "runtimes",
	}
	for _, s := range subs {
		if err := os.MkdirAll(filepath.Join(dataDir, s), 0o750); err != nil {
			return err
		}
	}
	return nil
}
