package main

import (
	"crypto/sha256"
	"encoding/hex"
	"encoding/json"
	"flag"
	"fmt"
	"log"
	"os"
	"os/exec"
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
		triggerBackups(*dataDir)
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

	// Check if we've already applied this config (idempotent)
	lastHash := getLastAppliedHash(dataDir)
	currentHash := hashConfig(appConfig)
	if lastHash == currentHash && lastHash != "" {
		// Config unchanged, skip apply
		return nil
	}

	// Apply via each runtime driver (only if config changed)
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
		app.ID = appID
		if err := s.SetApp(app); err != nil {
			log.Printf("failed to persist app %s: %v", appID, err)
		}
	}

	// Persist applied hash to avoid re-doing work
	saveAppliedHash(dataDir, currentHash)
	triggerRebuild(dataDir)
	return nil
}

func hashConfig(config string) string {
	hash := sha256.Sum256([]byte(config))
	return hex.EncodeToString(hash[:])
}

func getLastAppliedHash(dataDir string) string {
	b, err := os.ReadFile(filepath.Join(dataDir, "state", "applied-hash"))
	if err != nil {
		return ""
	}
	return string(b)
}

func saveAppliedHash(dataDir string, hash string) error {
	return os.WriteFile(filepath.Join(dataDir, "state", "applied-hash"), []byte(hash), 0o640)
}

func generateAppConfig(state store.DesiredState) string {
	// Generate nix config for enabled apps (must match services.nixron.apps.* options)
	config := "{\n"
	for appID, app := range state.Apps {
		if app.Enabled {
			config += fmt.Sprintf("  services.nixron.apps.%s.enable = true;\n", appID)
			config += fmt.Sprintf("  services.nixron.apps.%s.runtime = \"%s\";\n", appID, app.Runtime)
			if app.Subdomain != "" {
				config += fmt.Sprintf("  services.nixron.apps.%s.subdomain = \"%s\";\n", appID, app.Subdomain)
			}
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
	applyReqFile := filepath.Join(dataDir, "state", "apply-requested.json")
	if _, err := os.Stat(applyReqFile); err == nil {
		needsRebuildFile := filepath.Join(dataDir, "state", "needs-rebuild")
		if err := os.WriteFile(needsRebuildFile, []byte(time.Now().UTC().Format(time.RFC3339)), 0o640); err != nil {
			log.Printf("write rebuild marker: %v", err)
		}

		rebuildCmd := os.Getenv("NIXRON_REBUILD_CMD")
		if rebuildCmd != "" {
			log.Printf("executing rebuild command: %s", rebuildCmd)
			cmd := exec.Command("sh", "-c", rebuildCmd)
			if output, err := cmd.CombinedOutput(); err != nil {
				log.Printf("rebuild command failed: %v\nOutput: %s", err, string(output))
			} else {
				log.Printf("rebuild command succeeded: %s", string(output))
			}
		}

		os.Remove(applyReqFile)
	}
}

func triggerBackups(dataDir string) {
	backupReqFile := filepath.Join(dataDir, "state", "backup-requested.json")
	if _, err := os.Stat(backupReqFile); err == nil {
		log.Printf("backup requested; starting backup services")

		// Get list of backup services via systemctl
		cmd := exec.Command("systemctl", "list-units", "--type=service", "--state=inactive", "--no-pager", "--output=json")
		output, err := cmd.Output()
		if err != nil {
			log.Printf("failed to list services: %v", err)
		} else {
			var services []map[string]interface{}
			if err := json.Unmarshal(output, &services); err != nil {
				log.Printf("failed to parse service list: %v", err)
			} else {
				// Start all nixron-backup-* services
				for _, svc := range services {
					if name, ok := svc["unit"].(string); ok && len(name) > 0 {
						// Extract base name and check if it matches nixron-backup-* pattern
						if name[:len(name)-len(".service")] != name && name[len(name)-len(".service"):] == ".service" {
							baseName := name[:len(name)-len(".service")]
							if len(baseName) > len("nixron-backup-") && baseName[:len("nixron-backup-")] == "nixron-backup-" {
								log.Printf("starting backup service: %s", baseName)
								startCmd := exec.Command("systemctl", "start", baseName)
								if err := startCmd.Run(); err != nil {
									log.Printf("failed to start %s: %v", baseName, err)
								}
							}
						}
					}
				}
			}
		}

		os.Remove(backupReqFile)
	}
}

func touchHeartbeat(dataDir string) {
	heartbeatFile := filepath.Join(dataDir, "state", "agent-heartbeat")
	os.MkdirAll(filepath.Dir(heartbeatFile), 0o750)
	timestamp := map[string]string{"at": time.Now().UTC().Format(time.RFC3339)}
	b, _ := json.MarshalIndent(timestamp, "", "  ")
	os.WriteFile(heartbeatFile, append(b, '\n'), 0o640)
}
