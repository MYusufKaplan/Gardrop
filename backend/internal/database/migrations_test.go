package database

import (
	"database/sql"
	"testing"

	_ "github.com/mattn/go-sqlite3"
)

func openTestDB(t *testing.T) *sql.DB {
	t.Helper()
	db, err := sql.Open("sqlite3", ":memory:")
	if err != nil {
		t.Fatalf("failed to open in-memory db: %v", err)
	}
	t.Cleanup(func() { db.Close() })
	return db
}

func TestRunMigrations_CreatesAllTables(t *testing.T) {
	db := openTestDB(t)

	if err := RunMigrations(db); err != nil {
		t.Fatalf("RunMigrations() returned error: %v", err)
	}

	expectedTables := []string{"clothing_items", "outfits", "calendar_entries", "custom_tags"}
	for _, table := range expectedTables {
		var name string
		err := db.QueryRow(
			"SELECT name FROM sqlite_master WHERE type='table' AND name=?", table,
		).Scan(&name)
		if err != nil {
			t.Errorf("table %q not found: %v", table, err)
		}
	}
}

func TestRunMigrations_Idempotent(t *testing.T) {
	db := openTestDB(t)

	// Run migrations twice — should not error
	if err := RunMigrations(db); err != nil {
		t.Fatalf("first RunMigrations() returned error: %v", err)
	}
	if err := RunMigrations(db); err != nil {
		t.Fatalf("second RunMigrations() returned error: %v", err)
	}
}

func TestRunMigrations_PreservesExistingData(t *testing.T) {
	db := openTestDB(t)

	if err := RunMigrations(db); err != nil {
		t.Fatalf("RunMigrations() returned error: %v", err)
	}

	// Insert a row
	_, err := db.Exec(
		`INSERT INTO clothing_items (uid, name, imagePath, category, createdAt, updatedAt)
		 VALUES (?, ?, ?, ?, ?, ?)`,
		"test-uid-123", "Test Item", "img.jpg", "Tops", "2024-01-01T00:00:00", "2024-01-01T00:00:00",
	)
	if err != nil {
		t.Fatalf("failed to insert test row: %v", err)
	}

	// Run migrations again
	if err := RunMigrations(db); err != nil {
		t.Fatalf("RunMigrations() after insert returned error: %v", err)
	}

	// Verify data is still there
	var uid string
	err = db.QueryRow("SELECT uid FROM clothing_items WHERE uid=?", "test-uid-123").Scan(&uid)
	if err != nil {
		t.Fatalf("data was lost after re-running migrations: %v", err)
	}
	if uid != "test-uid-123" {
		t.Errorf("expected uid %q, got %q", "test-uid-123", uid)
	}
}

func TestRunMigrations_UIDUniqueness(t *testing.T) {
	db := openTestDB(t)

	if err := RunMigrations(db); err != nil {
		t.Fatalf("RunMigrations() returned error: %v", err)
	}

	// Insert a clothing item
	_, err := db.Exec(
		`INSERT INTO clothing_items (uid, name, imagePath, category, createdAt, updatedAt)
		 VALUES (?, ?, ?, ?, ?, ?)`,
		"dup-uid", "Item 1", "img1.jpg", "Tops", "2024-01-01T00:00:00", "2024-01-01T00:00:00",
	)
	if err != nil {
		t.Fatalf("first insert failed: %v", err)
	}

	// Attempt duplicate uid — should fail
	_, err = db.Exec(
		`INSERT INTO clothing_items (uid, name, imagePath, category, createdAt, updatedAt)
		 VALUES (?, ?, ?, ?, ?, ?)`,
		"dup-uid", "Item 2", "img2.jpg", "Bottoms", "2024-01-01T00:00:00", "2024-01-01T00:00:00",
	)
	if err == nil {
		t.Error("expected UNIQUE constraint error on duplicate uid in clothing_items, got nil")
	}

	// Insert an outfit with duplicate uid
	_, err = db.Exec(
		`INSERT INTO outfits (uid, name, createdAt, updatedAt) VALUES (?, ?, ?, ?)`,
		"outfit-uid", "Outfit 1", "2024-01-01T00:00:00", "2024-01-01T00:00:00",
	)
	if err != nil {
		t.Fatalf("first outfit insert failed: %v", err)
	}
	_, err = db.Exec(
		`INSERT INTO outfits (uid, name, createdAt, updatedAt) VALUES (?, ?, ?, ?)`,
		"outfit-uid", "Outfit 2", "2024-01-01T00:00:00", "2024-01-01T00:00:00",
	)
	if err == nil {
		t.Error("expected UNIQUE constraint error on duplicate uid in outfits, got nil")
	}

	// Insert a calendar entry with duplicate uid
	_, err = db.Exec(
		`INSERT INTO calendar_entries (uid, date, outfitUid, createdAt) VALUES (?, ?, ?, ?)`,
		"cal-uid", "2024-01-01", "outfit-uid", "2024-01-01T00:00:00",
	)
	if err != nil {
		t.Fatalf("first calendar entry insert failed: %v", err)
	}
	_, err = db.Exec(
		`INSERT INTO calendar_entries (uid, date, outfitUid, createdAt) VALUES (?, ?, ?, ?)`,
		"cal-uid", "2024-01-02", "outfit-uid", "2024-01-01T00:00:00",
	)
	if err == nil {
		t.Error("expected UNIQUE constraint error on duplicate uid in calendar_entries, got nil")
	}
}

func TestRunMigrations_CustomTagsUniqueTypeName(t *testing.T) {
	db := openTestDB(t)

	if err := RunMigrations(db); err != nil {
		t.Fatalf("RunMigrations() returned error: %v", err)
	}

	// Insert a custom tag
	_, err := db.Exec(
		`INSERT INTO custom_tags (type, name, value) VALUES (?, ?, ?)`,
		"color", "Red", "FF0000",
	)
	if err != nil {
		t.Fatalf("first custom tag insert failed: %v", err)
	}

	// Attempt duplicate (type, name) — should fail
	_, err = db.Exec(
		`INSERT INTO custom_tags (type, name, value) VALUES (?, ?, ?)`,
		"color", "Red", "CC0000",
	)
	if err == nil {
		t.Error("expected UNIQUE constraint error on duplicate (type, name) in custom_tags, got nil")
	}

	// Same name but different type — should succeed
	_, err = db.Exec(
		`INSERT INTO custom_tags (type, name, value) VALUES (?, ?, ?)`,
		"pattern", "Red", nil,
	)
	if err != nil {
		t.Errorf("inserting same name with different type should succeed, got: %v", err)
	}
}
