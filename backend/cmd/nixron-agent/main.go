package main

import (
	"encoding/json"
	"flag"
	"fmt"
	"log"
	"os"
	"path/filepath"
	"time"

	"github.com/jdnitrap/nixron/internal/platform"
	"github.com/jdnitrap/nixron/internal/runtime"
	"github.com/jdnitrap/nixron/internal/store"
)

var (
	dataDir = flag.String("data-dir", "/var/lib/nixron", "data directory")
)

func main() {
	flag.Parse()

	if err := platform.EnsureDirs(*dataDir); err != nil {
		log.Fatalf("setup dirs: %v", err)
	}

	s, err := store.New(*dataDir)
	if err != nil {
		log.Fatalf("store: %v", err)
	}

	log.Printf("nixron-agent starting with data-dir=%s", *dataDir)
	s.AppendEvent("info", "agent started")

	tick := time.NewTicker(30 * time.Second)
	defer tick.Stop()
	for range tick.C {
		if err := processDesiredState(s, *dataDir); err != nil {
			log.Printf("apply error: %v", err)
			s.AppendEvent("error", fmt.Sprintf("apply failed: %v", err))
		}
		touchHeartbeat(*dataDir)
	}
}

func processDesiredState(s *store.Store, dataDir string) error {
	state := s.Snapshot()
	appConfig := generateAppConfig(state)

	// Write desired app config for NixOS modules to consume
	configPath := filepath.Join(dataDir, "apps.nix")
	if err := writeAppConfig(configPath, appConfig); err != nil {
		s.AppendEvent("error", fmt.Sprintf("write app config: %v", err))
	}

	// Apply via each runtime driver
	for appID, app := range state.Apps {
		if !app.Enabled {
			continue
		}

		driver := runtime.DriverFor(app.Runtime, dataDir)
		if err := driver.Apply(runtime.Desired{
			AppID:     appID,
			Subdomain: app.Subdomain,
			Runtime:   app.Runtime,
			Image:     app.Image,
			Enabled:   true,
		}); err != nil {
			return fmt.Errorf("apply %s: %w", appID, err)
		}

		status, _ := driver.Status(appID)
		app.Status = status
		app.Enabled = true
	}

	triggerRebuild(dataDir)
	return nil
}

func generateAppConfig(state store.DesiredState) string {
	// Generate nix config for enabled apps
	config := "{\n"
	for appID, app := range state.Apps {
		if app.Enabled {
			config += fmt.Sprintf("  services.nixron.apps.%s.enable = true;\n", appID)
			config += fmt.Sprintf("  services.nixron.apps.%s.runtime = \"%s\";\n", appID, app.Runtime)
		}
	}
	config += "}\n"
	return config
}

func writeAppConfig(path string, config string) error {
	os.MkdirAll(filepath.Dir(path), 0o750)
	return os.WriteFile(path, []byte(config), 0o640)
}

func triggerRebuild(dataDir string) {
	// Check if rebuild was requested
	applyReqFile := filepath.Join(dataDir, "state", "apply-requested.json")
	if _, err := os.Stat(applyReqFile); err == nil {
		log.Printf("rebuild requested; would trigger nixos-rebuild here")
		// In production, call nixos-rebuild. For now, just record it.
		os.Remove(applyReqFile)
	}
}

func touchHeartbeat(dataDir string) {
	heartbeatFile := filepath.Join(dataDir, "state", "agent-heartbeat")
	os.MkdirAll(filepath.Dir(heartbeatFile), 0o750)
	timestamp := map[string]string{"at": time.Now().UTC().Format(time.RFC3339)}
	b, _ := json.MarshalIndent(timestamp, "", "  ")
	os.WriteFile(heartbeatFile, append(b, '\n'), 0o640)
}
