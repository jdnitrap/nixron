package main

import (
	"context"
	"encoding/json"
	"flag"
	"fmt"
	"log"
	"net/http"
	"os"
	"os/signal"
	"path/filepath"
	"syscall"
	"time"

	"github.com/jdnitrap/nixron/internal/platform"
	"github.com/jdnitrap/nixron/internal/store"
)

var (
	listen                   = flag.String("listen", "127.0.0.1:8080", "HTTP listen address")
	dataDir                  = flag.String("data-dir", "/var/lib/nixron", "data directory")
	domain                   = flag.String("domain", "", "platform domain (from env NIXRON_DOMAIN)")
	apiToken                 = flag.String("api-token", "", "API token for auth (from env NIXRON_API_TOKEN)")
	allowUnauthenticatedMode bool
)

func getFrontendDir() string {
	if dir := os.Getenv("NIXRON_FRONTEND_DIR"); dir != "" {
		return dir
	}
	if dir := os.Getenv("FRONTEND_DIR"); dir != "" {
		return dir
	}
	return ""
}

func main() {
	frontend := flag.String("frontend-dir", "", "frontend build dir (from env NIXRON_FRONTEND_DIR)")
	flag.Parse()

	if *domain == "" {
		*domain = os.Getenv("NIXRON_DOMAIN")
		if *domain == "" {
			*domain = "example.com"
		}
	}

	if *apiToken == "" {
		*apiToken = os.Getenv("NIXRON_API_TOKEN")
	}

	if *frontend == "" {
		*frontend = getFrontendDir()
	}

	// Lab mode: allow unauthenticated access if explicitly enabled
	allowUnauthenticatedMode = os.Getenv("NIXRON_ALLOW_UNAUTHENTICATED") == "true"

	// Auth middleware for API endpoints
	requireAuth := func(next http.HandlerFunc) http.HandlerFunc {
		return func(w http.ResponseWriter, r *http.Request) {
			// Lab mode: bypass auth if explicitly enabled
			if allowUnauthenticatedMode {
				next(w, r)
				return
			}
			// Production: fail closed if no token set
			if *apiToken == "" {
				http.Error(w, "Unauthorized: API token required", http.StatusUnauthorized)
				return
			}
			token := r.Header.Get("Authorization")
			if token != "Bearer "+*apiToken {
				http.Error(w, "Unauthorized", http.StatusUnauthorized)
				return
			}
			next(w, r)
		}
	}

	if err := platform.EnsureDirs(*dataDir); err != nil {
		log.Fatalf("setup dirs: %v", err)
	}

	s, err := store.New(*dataDir)
	if err != nil {
		log.Fatalf("store: %v", err)
	}

	info := platform.LoadInfo(*dataDir)
	info.Domain = *domain

	mux := http.NewServeMux()

	// API endpoints
	mux.HandleFunc("GET /api/health", func(w http.ResponseWriter, r *http.Request) {
		w.Header().Set("Content-Type", "application/json")
		json.NewEncoder(w).Encode(map[string]string{"status": "ok"})
	})

	mux.HandleFunc("GET /api/info", func(w http.ResponseWriter, r *http.Request) {
		w.Header().Set("Content-Type", "application/json")
		json.NewEncoder(w).Encode(info)
	})

	mux.HandleFunc("GET /api/catalog", func(w http.ResponseWriter, r *http.Request) {
		w.Header().Set("Content-Type", "application/json")
		json.NewEncoder(w).Encode(map[string]interface{}{
			"apps": store.BuiltinCatalog,
		})
	})

	mux.HandleFunc("GET /api/state", func(w http.ResponseWriter, r *http.Request) {
		w.Header().Set("Content-Type", "application/json")
		json.NewEncoder(w).Encode(s.Snapshot())
	})

	mux.HandleFunc("POST /api/apps", requireAuth(func(w http.ResponseWriter, r *http.Request) {
		var app store.AppInstance
		if err := json.NewDecoder(r.Body).Decode(&app); err != nil {
			http.Error(w, err.Error(), http.StatusBadRequest)
			return
		}
		// Validate app ID is in catalog
		found := false
		for _, cat := range store.BuiltinCatalog {
			if cat.ID == app.ID {
				found = true
				break
			}
		}
		if !found {
			http.Error(w, fmt.Sprintf("app %q not in catalog", app.ID), http.StatusBadRequest)
			return
		}
		// Validate runtime
		validRuntimes := map[string]bool{"nixos-container": true, "podman": true, "incus": true}
		if app.Runtime == "" {
			app.Runtime = "nixos-container"
		}
		if !validRuntimes[string(app.Runtime)] {
			http.Error(w, fmt.Sprintf("invalid runtime %q", app.Runtime), http.StatusBadRequest)
			return
		}
		if err := s.SetApp(app); err != nil {
			http.Error(w, err.Error(), http.StatusInternalServerError)
			return
		}
		w.Header().Set("Content-Type", "application/json")
		json.NewEncoder(w).Encode(map[string]string{"status": "installed"})
	}))

	mux.HandleFunc("DELETE /api/apps/{id}", requireAuth(func(w http.ResponseWriter, r *http.Request) {
		id := r.PathValue("id")
		if err := s.DeleteApp(id); err != nil {
			http.Error(w, err.Error(), http.StatusInternalServerError)
			return
		}
		w.Header().Set("Content-Type", "application/json")
		json.NewEncoder(w).Encode(map[string]string{"status": "removed"})
	}))

	mux.HandleFunc("GET /api/users", func(w http.ResponseWriter, r *http.Request) {
		w.Header().Set("Content-Type", "application/json")
		state := s.Snapshot()
		json.NewEncoder(w).Encode(state.Users)
	})

	mux.HandleFunc("POST /api/users", requireAuth(func(w http.ResponseWriter, r *http.Request) {
		var u store.User
		if err := json.NewDecoder(r.Body).Decode(&u); err != nil {
			http.Error(w, err.Error(), http.StatusBadRequest)
			return
		}
		if err := s.UpsertUser(u); err != nil {
			http.Error(w, err.Error(), http.StatusInternalServerError)
			return
		}
		w.Header().Set("Content-Type", "application/json")
		json.NewEncoder(w).Encode(map[string]string{"status": "ok"})
	}))

	mux.HandleFunc("GET /api/mail", func(w http.ResponseWriter, r *http.Request) {
		w.Header().Set("Content-Type", "application/json")
		state := s.Snapshot()
		json.NewEncoder(w).Encode(state.Mail)
	})

	mux.HandleFunc("POST /api/mail", requireAuth(func(w http.ResponseWriter, r *http.Request) {
		var m store.MailConfig
		if err := json.NewDecoder(r.Body).Decode(&m); err != nil {
			http.Error(w, err.Error(), http.StatusBadRequest)
			return
		}
		if err := s.SetMail(m); err != nil {
			http.Error(w, err.Error(), http.StatusInternalServerError)
			return
		}
		w.Header().Set("Content-Type", "application/json")
		json.NewEncoder(w).Encode(map[string]string{"status": "ok"})
	}))

	mux.HandleFunc("GET /api/identity", func(w http.ResponseWriter, r *http.Request) {
		w.Header().Set("Content-Type", "application/json")
		state := s.Snapshot()
		json.NewEncoder(w).Encode(state.Identity)
	})

	mux.HandleFunc("POST /api/identity", requireAuth(func(w http.ResponseWriter, r *http.Request) {
		var i store.IdentityConfig
		if err := json.NewDecoder(r.Body).Decode(&i); err != nil {
			http.Error(w, err.Error(), http.StatusBadRequest)
			return
		}
		if err := s.SetIdentity(i); err != nil {
			http.Error(w, err.Error(), http.StatusInternalServerError)
			return
		}
		w.Header().Set("Content-Type", "application/json")
		json.NewEncoder(w).Encode(map[string]string{"status": "ok"})
	}))

	mux.HandleFunc("GET /api/backups", func(w http.ResponseWriter, r *http.Request) {
		w.Header().Set("Content-Type", "application/json")
		state := s.Snapshot()
		json.NewEncoder(w).Encode(state.Backup)
	})

	mux.HandleFunc("POST /api/backups", requireAuth(func(w http.ResponseWriter, r *http.Request) {
		var sites []store.BackupSite
		if err := json.NewDecoder(r.Body).Decode(&sites); err != nil {
			http.Error(w, err.Error(), http.StatusBadRequest)
			return
		}
		if err := s.SetBackupSites(sites); err != nil {
			http.Error(w, err.Error(), http.StatusInternalServerError)
			return
		}
		w.Header().Set("Content-Type", "application/json")
		json.NewEncoder(w).Encode(map[string]string{"status": "ok"})
	}))

	mux.HandleFunc("POST /api/backups/request", requireAuth(func(w http.ResponseWriter, r *http.Request) {
		if err := s.RequestBackup(); err != nil {
			http.Error(w, err.Error(), http.StatusInternalServerError)
			return
		}
		w.Header().Set("Content-Type", "application/json")
		json.NewEncoder(w).Encode(map[string]string{"status": "backup requested"})
	}))

	mux.HandleFunc("GET /api/events", func(w http.ResponseWriter, r *http.Request) {
		w.Header().Set("Content-Type", "application/json")
		events, err := s.RecentEvents(100)
		if err != nil {
			http.Error(w, err.Error(), http.StatusInternalServerError)
			return
		}
		json.NewEncoder(w).Encode(events)
	})

	// Frontend: serve static assets or built frontend
	if *frontend != "" {
		// Serve from explicit frontend build dir
		fs := http.FileServer(http.Dir(*frontend))
		mux.HandleFunc("GET /assets/{path...}", func(w http.ResponseWriter, r *http.Request) {
			path := r.PathValue("path")
			http.ServeFile(w, r, filepath.Join(*frontend, "assets", path))
		})
		mux.HandleFunc("GET /", func(w http.ResponseWriter, r *http.Request) {
			if r.URL.Path == "/" {
				http.ServeFile(w, r, filepath.Join(*frontend, "index.html"))
			} else {
				fs.ServeHTTP(w, r)
			}
		})
	} else {
		// Fallback SPA page
		mux.HandleFunc("GET /", func(w http.ResponseWriter, r *http.Request) {
			w.Header().Set("Content-Type", "text/html")
			fmt.Fprintf(w, `<!DOCTYPE html>
<html>
<head>
  <meta charset="utf-8">
  <meta name="viewport" content="width=device-width,initial-scale=1">
  <title>Nixron</title>
  <style>
    body { font-family: sans-serif; margin: 40px; }
    .error { color: #d32f2f; }
  </style>
</head>
<body>
  <h1>Nixron Dashboard</h1>
  <p class="error">Frontend not bundled. Set --frontend-dir or build with frontend package.</p>
  <p><a href="/api/catalog">View API → /api/catalog</a></p>
</body>
</html>`)
		})
	}

	server := &http.Server{
		Addr:    *listen,
		Handler: mux,
	}

	go func() {
		log.Printf("nixron-dashboard listening on %s", *listen)
		if err := server.ListenAndServe(); err != nil && err != http.ErrServerClosed {
			log.Fatalf("listen: %v", err)
		}
	}()

	sigChan := make(chan os.Signal, 1)
	signal.Notify(sigChan, syscall.SIGINT, syscall.SIGTERM)
	<-sigChan

	ctx, cancel := context.WithTimeout(context.Background(), 5*time.Second)
	defer cancel()
	server.Shutdown(ctx)
}
