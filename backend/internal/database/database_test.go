package database

import (
	"os"
	"path/filepath"
	"testing"
)

func TestOpen_DefaultPath(t *testing.T) {
	// Use a temp directory to avoid polluting the working directory
	tmpDir := t.TempDir()
	dbPath := filepath.Join(tmpDir, "test.db")
	os.Setenv("DB_PATH", dbPath)
	defer os.Unsetenv("DB_PATH")

	db, err := Open()
	if err != nil {
		t.Fatalf("Open() returned error: %v", err)
	}
	defer db.Close()

	// Verify WAL mode is active
	var journalMode string
	err = db.QueryRow("PRAGMA journal_mode").Scan(&journalMode)
	if err != nil {
		t.Fatalf("failed to query journal_mode: %v", err)
	}
	if journalMode != "wal" {
		t.Errorf("expected journal_mode=wal, got %q", journalMode)
	}

	// Verify busy_timeout is set
	var busyTimeout int
	err = db.QueryRow("PRAGMA busy_timeout").Scan(&busyTimeout)
	if err != nil {
		t.Fatalf("failed to query busy_timeout: %v", err)
	}
	if busyTimeout != 5000 {
		t.Errorf("expected busy_timeout=5000, got %d", busyTimeout)
	}
}

func TestOpen_EnvVarOverride(t *testing.T) {
	tmpDir := t.TempDir()
	customPath := filepath.Join(tmpDir, "custom.db")
	os.Setenv("DB_PATH", customPath)
	defer os.Unsetenv("DB_PATH")

	db, err := Open()
	if err != nil {
		t.Fatalf("Open() returned error: %v", err)
	}
	defer db.Close()

	// Verify the database file was created at the custom path
	if _, err := os.Stat(customPath); os.IsNotExist(err) {
		t.Errorf("expected database file at %s, but it does not exist", customPath)
	}
}

func TestOpen_EmptyEnvUsesDefault(t *testing.T) {
	// Ensure DB_PATH is unset
	os.Unsetenv("DB_PATH")

	// We can't easily test the default path without creating a file in the
	// working directory, so we just verify the function uses the default
	// by setting it to a temp path and checking behavior
	tmpDir := t.TempDir()
	originalDir, _ := os.Getwd()
	os.Chdir(tmpDir)
	defer os.Chdir(originalDir)

	db, err := Open()
	if err != nil {
		t.Fatalf("Open() returned error: %v", err)
	}
	defer db.Close()

	// Verify the default file was created
	defaultPath := filepath.Join(tmpDir, "gardrop.db")
	if _, err := os.Stat(defaultPath); os.IsNotExist(err) {
		t.Errorf("expected default database file at %s", defaultPath)
	}
}
