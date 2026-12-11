package runtime

import (
	"encoding/json"
	"fmt"
	"os"
	"os/exec"
	"path/filepath"
)

// FileDriver records desired runtime actions under dataDir for Nix/activation.
// Real container lifecycle is applied by NixOS modules + optional host tools.
type FileDriver struct {
	kind    Kind
	dataDir string
}

func NewFileDriver(kind Kind, dataDir string) *FileDriver {
	return &FileDriver{kind: kind, dataDir: dataDir}
}

func (d *FileDriver) Kind() Kind { return d.kind }

func (d *FileDriver) path(appID string) string {
	return filepath.Join(d.dataDir, "runtimes", string(d.kind), appID+".json")
}

func (d *FileDriver) Status(appID string) (string, error) {
	b, err := os.ReadFile(d.path(appID))
	if err != nil {
		if os.IsNotExist(err) {
			return "absent", nil
		}
		return "", err
	}
	var m map[string]any
	if err := json.Unmarshal(b, &m); err != nil {
		return "unknown", err
	}
	if s, ok := m["status"].(string); ok {
		return s, nil
	}
	return "recorded", nil
}

func (d *FileDriver) Apply(des Desired) error {
	des.Runtime = d.kind
	if err := os.MkdirAll(filepath.Dir(d.path(des.AppID)), 0o750); err != nil {
		return err
	}
	payload := map[string]any{
		"appId":     des.AppID,
		"subdomain": des.Subdomain,
		"runtime":   des.Runtime,
		"image":     des.Image,
		"enabled":   des.Enabled,
		"status":    "desired",
	}
	b, _ := json.MarshalIndent(payload, "", "  ")
	if err := os.WriteFile(d.path(des.AppID), append(b, '\n'), 0o640); err != nil {
		return err
	}
	switch d.kind {
	case Podman:
		return d.tryPodman(des)
	case Incus:
		return d.tryIncus(des)
	default:
		// nixos-container: Nix module reads desired state / declarative containers.*
		return nil
	}
}

func (d *FileDriver) Remove(appID string) error {
	_ = os.Remove(d.path(appID))
	switch d.kind {
	case Podman:
		_ = exec.Command("podman", "rm", "-f", "nixron-"+appID).Run()
	case Incus:
		_ = exec.Command("incus", "delete", "--force", "nixron-"+appID).Run()
	}
	return nil
}

func (d *FileDriver) tryPodman(des Desired) error {
	if _, err := exec.LookPath("podman"); err != nil {
		return nil // record-only until podman present
	}
	name := "nixron-" + des.AppID
	if des.Image == "" {
		return fmt.Errorf("podman runtime needs image for %s", des.AppID)
	}
	_ = exec.Command("podman", "rm", "-f", name).Run()
	cmd := exec.Command("podman", "run", "-d", "--name", name, "--label", "nixron.app="+des.AppID, des.Image)
	if out, err := cmd.CombinedOutput(); err != nil {
		return fmt.Errorf("podman run: %w (%s)", err, string(out))
	}
	return nil
}

func (d *FileDriver) tryIncus(des Desired) error {
	if _, err := exec.LookPath("incus"); err != nil {
		return nil
	}
	name := "nixron-" + des.AppID
	if des.Image == "" {
		return fmt.Errorf("incus runtime needs image for %s", des.AppID)
	}
	_ = exec.Command("incus", "delete", "--force", name).Run()
	cmd := exec.Command("incus", "launch", des.Image, name, "-c", "user.nixron.app="+des.AppID)
	if out, err := cmd.CombinedOutput(); err != nil {
		return fmt.Errorf("incus launch: %w (%s)", err, string(out))
	}
	return nil
}

func DriverFor(kind Kind, dataDir string) Driver {
	return NewFileDriver(kind, dataDir)
}
