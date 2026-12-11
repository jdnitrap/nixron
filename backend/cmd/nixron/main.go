package main

import (
	"flag"
	"fmt"
	"log"
	"os"

	"github.com/jdnitrap/nixron/internal/platform"
	"github.com/jdnitrap/nixron/internal/store"
)

func main() {
	if len(os.Args) < 2 {
		usage()
		os.Exit(1)
	}

	cmd := os.Args[1]
	args := os.Args[2:]

	switch cmd {
	case "app":
		cmdApp(args)
	case "user":
		cmdUser(args)
	case "backup":
		cmdBackup(args)
	case "status":
		cmdStatus(args)
	case "version":
		fmt.Printf("nixron %s\n", platform.Version)
	default:
		fmt.Fprintf(os.Stderr, "unknown command: %s\n", cmd)
		os.Exit(1)
	}
}

func usage() {
	fmt.Fprintf(os.Stderr, `nixron — NixOS app platform CLI

Usage:
  nixron app list              List installed apps
  nixron app install <id>      Install app from catalog
  nixron app remove <id>       Remove app
  nixron user list             List users
  nixron user add <email>      Add user
  nixron backup status         Backup configuration
  nixron backup request        Trigger backup
  nixron status                Show platform status
  nixron version               Show version

`)
}

func cmdApp(args []string) {
	if len(args) == 0 {
		fmt.Fprintf(os.Stderr, "usage: nixron app [list|install|remove] ...\n")
		os.Exit(1)
	}

	dataDir := getDataDir()
	s, err := store.New(dataDir)
	if err != nil {
		log.Fatalf("store: %v", err)
	}

	switch args[0] {
	case "list":
		state := s.Snapshot()
		for id, app := range state.Apps {
			fmt.Printf("%s: %s (%s)\n", id, app.Subdomain, app.Status)
		}
	case "install":
		if len(args) < 2 {
			fmt.Fprintf(os.Stderr, "usage: nixron app install <id>\n")
			os.Exit(1)
		}
		appID := args[1]
		found := false
		for _, cat := range store.BuiltinCatalog {
			if cat.ID == appID {
				found = true
				break
			}
		}
		if !found {
			fmt.Fprintf(os.Stderr, "app %s not in catalog\n", appID)
			os.Exit(1)
		}
		app := store.AppInstance{
			ID:        appID,
			Subdomain: appID,
			Enabled:   true,
			Status:    "desired",
		}
		if err := s.SetApp(app); err != nil {
			log.Fatalf("install: %v", err)
		}
		fmt.Printf("app %s installed\n", appID)
	case "remove":
		if len(args) < 2 {
			fmt.Fprintf(os.Stderr, "usage: nixron app remove <id>\n")
			os.Exit(1)
		}
		if err := s.DeleteApp(args[1]); err != nil {
			log.Fatalf("remove: %v", err)
		}
		fmt.Printf("app %s removed\n", args[1])
	default:
		fmt.Fprintf(os.Stderr, "unknown app subcommand: %s\n", args[0])
		os.Exit(1)
	}
}

func cmdUser(args []string) {
	if len(args) == 0 {
		fmt.Fprintf(os.Stderr, "usage: nixron user [list|add] ...\n")
		os.Exit(1)
	}

	dataDir := getDataDir()
	s, err := store.New(dataDir)
	if err != nil {
		log.Fatalf("store: %v", err)
	}

	switch args[0] {
	case "list":
		state := s.Snapshot()
		for _, u := range state.Users {
			role := "user"
			if u.Role == "admin" {
				role = "admin"
			}
			fmt.Printf("%s: %s <%s> [%s]\n", u.ID, u.Name, u.Email, role)
		}
	case "add":
		if len(args) < 2 {
			fmt.Fprintf(os.Stderr, "usage: nixron user add <email>\n")
			os.Exit(1)
		}
		u := store.User{
			ID:       args[1],
			Email:    args[1],
			Name:     args[1],
			Role:     "user",
			Enabled:  true,
			Apps:     []string{},
			Created:  "",
		}
		if err := s.UpsertUser(u); err != nil {
			log.Fatalf("user add: %v", err)
		}
		fmt.Printf("user %s added\n", args[1])
	default:
		fmt.Fprintf(os.Stderr, "unknown user subcommand: %s\n", args[0])
		os.Exit(1)
	}
}

func cmdBackup(args []string) {
	if len(args) == 0 {
		fmt.Fprintf(os.Stderr, "usage: nixron backup [status|request] ...\n")
		os.Exit(1)
	}

	dataDir := getDataDir()
	s, err := store.New(dataDir)
	if err != nil {
		log.Fatalf("store: %v", err)
	}

	switch args[0] {
	case "status":
		state := s.Snapshot()
		for _, site := range state.Backup {
			fmt.Printf("%s: %s (%s) schedule=%s\n", site.Name, site.Type, site.Path, site.Schedule)
		}
	case "request":
		if err := s.RequestBackup(); err != nil {
			log.Fatalf("backup request: %v", err)
		}
		fmt.Println("backup requested")
	default:
		fmt.Fprintf(os.Stderr, "unknown backup subcommand: %s\n", args[0])
		os.Exit(1)
	}
}

func cmdStatus(args []string) {
	dataDir := getDataDir()
	s, err := store.New(dataDir)
	if err != nil {
		log.Fatalf("store: %v", err)
	}

	state := s.Snapshot()
	fmt.Printf("Nixron status:\n")
	fmt.Printf("  Apps: %d\n", len(state.Apps))
	fmt.Printf("  Users: %d\n", len(state.Users))
	fmt.Printf("  Mail: %v\n", state.Mail.Enabled)
	fmt.Printf("  Identity: %v (issuer=%s)\n", state.Identity.Enabled, state.Identity.OIDCIssuer)
	fmt.Printf("  Backups: %d sites\n", len(state.Backup))
}

func getDataDir() string {
	fs := flag.NewFlagSet("", flag.ContinueOnError)
	dataDir := fs.String("data-dir", "/var/lib/nixron", "data directory")
	fs.Parse(os.Args[2:])
	return *dataDir
}
