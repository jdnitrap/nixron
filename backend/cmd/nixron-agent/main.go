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

	// Mark rebuild needed after successful apply and trigger rebuild cmd if set
	markNeedsRebuild(dataDir)
	executeRebuildCmd()

	// Also check for explicit API rebuild requests
	handleApplyRequested(dataDir)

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
	// Generate nix module for enabled apps (wraps in { ... }: { ... } format)
	// Uses lib.mkDefault so it doesn't fight with demo config = false
	config := "{ lib, ... }: {\n"
	for appID, app := range state.Apps {
		if app.Enabled {
			config += fmt.Sprintf("  services.nixron.apps.%s.enable = lib.mkDefault true;\n", appID)
			config += fmt.Sprintf("  services.nixron.apps.%s.runtime = lib.mkDefault \"%s\";\n", appID, app.Runtime)
			if app.Subdomain != "" {
				config += fmt.Sprintf("  services.nixron.apps.%s.subdomain = lib.mkDefault \"%s\";\n", appID, app.Subdomain)
			}
		}
	}
	config += "}\n"
	return config
}

func writeAppConfig(path string, config string) error {
	os.MkdirAll(filepath.Dir(path), 0o750)
	file, err := os.OpenFile(path, os.O_WRONLY|os.O_CREATE|os.O_TRUNC, 0o640)
	if err != nil {
		return fmt.Errorf("open: %w", err)
	}
	defer file.Close()

	if _, err := file.WriteString(config); err != nil {
		return fmt.Errorf("write: %w", err)
	}

	// Sync to ensure data is persisted
	if err := file.Sync(); err != nil {
		return fmt.Errorf("sync: %w", err)
	}

	log.Printf("wrote app configuration to %s (size: %d bytes)", path, len(config))
	return nil
}

func markNeedsRebuild(dataDir string) {
	needsRebuildFile := filepath.Join(dataDir, "state", "needs-rebuild")
	if err := os.WriteFile(needsRebuildFile, []byte(time.Now().UTC().Format(time.RFC3339)), 0o640); err != nil {
		log.Printf("write rebuild marker: %v", err)
	}
}

func executeRebuildCmd() {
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
}

func handleApplyRequested(dataDir string) {
	applyReqFile := filepath.Join(dataDir, "state", "apply-requested.json")
	if _, err := os.Stat(applyReqFile); err == nil {
		log.Printf("apply requested via API")
		os.Remove(applyReqFile)
	}
}

func triggerRebuild(dataDir string) {
	// Deprecated: use markNeedsRebuild + executeRebuildCmd instead
	markNeedsRebuild(dataDir)
	executeRebuildCmd()
	handleApplyRequested(dataDir)
}

func triggerBackups(dataDir string) {
	backupReqFile := filepath.Join(dataDir, "state", "backup-requested.json")
	if _, err := os.Stat(backupReqFile); err == nil {
		log.Printf("backup requested; starting backup services")

		// Read backup configuration to get site names
		backupConfigPath := "/etc/nixron/backup.json"
		configData, err := os.ReadFile(backupConfigPath)
		if err != nil {
			log.Printf("failed to read backup config: %v", err)
			os.Remove(backupReqFile)
			return
		}

		var backupConfig map[string]interface{}
		if err := json.Unmarshal(configData, &backupConfig); err != nil {
			log.Printf("failed to parse backup config: %v", err)
			os.Remove(backupReqFile)
			return
		}

		// Extract site names and start corresponding services
		if sites, ok := backupConfig["sites"].(map[string]interface{}); ok {
			for siteName := range sites {
				serviceName := fmt.Sprintf("nixron-backup-%s.service", siteName)
				log.Printf("starting backup service: %s", serviceName)
				startCmd := exec.Command("systemctl", "start", serviceName)
				if output, err := startCmd.CombinedOutput(); err != nil {
					log.Printf("failed to start %s: %v\nOutput: %s", serviceName, err, string(output))
				}
			}
		} else {
			log.Printf("no backup sites found in config")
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
