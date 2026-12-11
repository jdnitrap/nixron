package store

import (
	"encoding/json"
	"os"
	"path/filepath"
	"sync"
	"time"

	"github.com/jdnitrap/nixron/internal/runtime"
)

type User struct {
	ID      string   `json:"id"`
	Email   string   `json:"email"`
	Name    string   `json:"name"`
	Role    string   `json:"role"`
	Apps    []string `json:"apps"`
	Enabled bool     `json:"enabled"`
	Created string   `json:"created"`
}

type AppInstance struct {
	ID         string       `json:"id"`
	Subdomain  string       `json:"subdomain"`
	Runtime    runtime.Kind `json:"runtime"`
	Image      string       `json:"image,omitempty"`
	Enabled    bool         `json:"enabled"`
	Status     string       `json:"status"`
	AutoUpdate bool         `json:"autoUpdate"`
}

type BackupSite struct {
	Name     string   `json:"name"`
	Type     string   `json:"type"`
	Path     string   `json:"path"`
	Schedule string   `json:"schedule"`
	Include  []string `json:"includeApps"`
}

type MailConfig struct {
	Enabled bool     `json:"enabled"`
	Domains []string `json:"domains"`
	Status  string   `json:"status"`
}

type IdentityConfig struct {
	Enabled    bool   `json:"enabled"`
	Require2FA bool   `json:"require2FA"`
	OIDCIssuer string `json:"oidcIssuer"`
	Status     string `json:"status"`
}

type DesiredState struct {
	Apps     map[string]AppInstance `json:"apps"`
	Users    []User                 `json:"users"`
	Backup   []BackupSite           `json:"backupSites"`
	Mail     MailConfig             `json:"mail"`
	Identity IdentityConfig         `json:"identity"`
	VPNOnly  map[string]bool        `json:"vpnOnly"`
}

type Store struct {
	mu      sync.RWMutex
	dataDir string
	path    string
	state   DesiredState
}

func New(dataDir string) (*Store, error) {
	s := &Store{
		dataDir: dataDir,
		path:    filepath.Join(dataDir, "state", "desired.json"),
		state: DesiredState{
			Apps:    map[string]AppInstance{},
			Users:   nil,
			Backup:  nil,
			VPNOnly: map[string]bool{},
			Mail:    MailConfig{Status: "module"},
			Identity: IdentityConfig{
				Enabled:    true,
				OIDCIssuer: "https://auth.local/oidc",
				Status:     "module",
			},
		},
	}
	_ = s.load()
	if len(s.state.Users) == 0 {
		s.state.Users = []User{{
			ID: "admin", Email: "admin@localhost", Name: "Admin",
			Role: "admin", Apps: []string{"*"}, Enabled: true,
			Created: time.Now().UTC().Format(time.RFC3339),
		}}
		_ = s.save()
	}
	if s.state.Apps == nil {
		s.state.Apps = map[string]AppInstance{}
	}
	return s, nil
}

func (s *Store) load() error {
	b, err := os.ReadFile(s.path)
	if err != nil {
		return err
	}
	return json.Unmarshal(b, &s.state)
}

func (s *Store) save() error {
	if err := os.MkdirAll(filepath.Dir(s.path), 0o750); err != nil {
		return err
	}
	b, err := json.MarshalIndent(s.state, "", "  ")
	if err != nil {
		return err
	}
	return os.WriteFile(s.path, append(b, '\n'), 0o640)
}

func (s *Store) Snapshot() DesiredState {
	s.mu.RLock()
	defer s.mu.RUnlock()
	cp := s.state
	apps := map[string]AppInstance{}
	for k, v := range s.state.Apps {
		apps[k] = v
	}
	cp.Apps = apps
	return cp
}

func (s *Store) SetApp(app AppInstance) error {
	s.mu.Lock()
	defer s.mu.Unlock()
	if app.Runtime == "" {
		app.Runtime = runtime.NixosContainer
	}
	s.state.Apps[app.ID] = app
	if err := s.save(); err != nil {
		return err
	}
	s.appendEventLocked("info", "app desired: "+app.ID+" via "+string(app.Runtime))
	return s.touch("apply-requested.json")
}

func (s *Store) DeleteApp(id string) error {
	s.mu.Lock()
	defer s.mu.Unlock()
	delete(s.state.Apps, id)
	if err := s.save(); err != nil {
		return err
	}
	s.appendEventLocked("info", "app removed: "+id)
	return s.touch("apply-requested.json")
}

func (s *Store) UpsertUser(u User) error {
	s.mu.Lock()
	defer s.mu.Unlock()
	found := false
	for i := range s.state.Users {
		if s.state.Users[i].ID == u.ID || s.state.Users[i].Email == u.Email {
			s.state.Users[i] = u
			found = true
			break
		}
	}
	if !found {
		if u.Created == "" {
			u.Created = time.Now().UTC().Format(time.RFC3339)
		}
		s.state.Users = append(s.state.Users, u)
	}
	return s.save()
}

func (s *Store) SetMail(m MailConfig) error {
	s.mu.Lock()
	defer s.mu.Unlock()
	s.state.Mail = m
	return s.save()
}

func (s *Store) SetIdentity(i IdentityConfig) error {
	s.mu.Lock()
	defer s.mu.Unlock()
	s.state.Identity = i
	return s.save()
}

func (s *Store) SetBackupSites(sites []BackupSite) error {
	s.mu.Lock()
	defer s.mu.Unlock()
	s.state.Backup = sites
	return s.save()
}

func (s *Store) RequestBackup() error {
	s.mu.Lock()
	defer s.mu.Unlock()
	s.appendEventLocked("info", "backup requested")
	return s.touch("backup-requested.json")
}

func (s *Store) touch(name string) error {
	p := filepath.Join(s.dataDir, "state", name)
	b, _ := json.MarshalIndent(map[string]string{"at": time.Now().UTC().Format(time.RFC3339)}, "", "  ")
	return os.WriteFile(p, append(b, '\n'), 0o640)
}

func (s *Store) AppendEvent(level, msg string) error {
	s.mu.Lock()
	defer s.mu.Unlock()
	return s.appendEventLocked(level, msg)
}

func (s *Store) appendEventLocked(level, msg string) error {
	p := filepath.Join(s.dataDir, "events", "events.jsonl")
	if err := os.MkdirAll(filepath.Dir(p), 0o750); err != nil {
		return err
	}
	b, _ := json.Marshal(map[string]string{
		"time": time.Now().UTC().Format(time.RFC3339), "level": level, "message": msg,
	})
	f, err := os.OpenFile(p, os.O_APPEND|os.O_CREATE|os.O_WRONLY, 0o640)
	if err != nil {
		return err
	}
	defer f.Close()
	_, err = f.Write(append(b, '\n'))
	return err
}

func (s *Store) RecentEvents(limit int) ([]map[string]string, error) {
	p := filepath.Join(s.dataDir, "events", "events.jsonl")
	b, err := os.ReadFile(p)
	if err != nil {
		if os.IsNotExist(err) {
			return []map[string]string{}, nil
		}
		return nil, err
	}
	var out []map[string]string
	start := 0
	for i, c := range b {
		if c != '\n' {
			continue
		}
		line := b[start:i]
		start = i + 1
		if len(line) == 0 {
			continue
		}
		var m map[string]string
		if json.Unmarshal(line, &m) == nil {
			out = append(out, m)
		}
	}
	if limit > 0 && len(out) > limit {
		out = out[len(out)-limit:]
	}
	return out, nil
}
