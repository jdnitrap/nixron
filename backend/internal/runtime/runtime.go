package runtime

import "fmt"

// Kind is how an app instance is isolated.
type Kind string

const (
	NixosContainer Kind = "nixos-container"
	Podman         Kind = "podman"
	Incus          Kind = "incus"
)

func Parse(s string) (Kind, error) {
	switch Kind(s) {
	case NixosContainer, Podman, Incus, "":
		if s == "" {
			return NixosContainer, nil
		}
		return Kind(s), nil
	default:
		return "", fmt.Errorf("unknown runtime %q (want nixos-container|podman|incus)", s)
	}
}

func All() []Kind {
	return []Kind{NixosContainer, Podman, Incus}
}

// Desired describes an app placement for the agent / Nix apply path.
type Desired struct {
	AppID     string `json:"appId"`
	Subdomain string `json:"subdomain"`
	Runtime   Kind   `json:"runtime"`
	Image     string `json:"image,omitempty"` // podman/incus image when applicable
	Enabled   bool   `json:"enabled"`
}

// Driver is implemented per runtime; agent uses these hooks.
type Driver interface {
	Kind() Kind
	Status(appID string) (string, error)
	Apply(d Desired) error
	Remove(appID string) error
}
