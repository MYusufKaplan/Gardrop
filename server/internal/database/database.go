package database

import (
	"database/sql"
	"fmt"

	_ "modernc.org/sqlite"
)

func Init(dbPath string) (*sql.DB, error) {
	db, err := sql.Open("sqlite", dbPath)
	if err != nil {
		return nil, fmt.Errorf("opening database: %w", err)
	}

	// Enable WAL mode for better concurrent read performance
	db.Exec("PRAGMA journal_mode=WAL")
	db.Exec("PRAGMA foreign_keys=ON")

	if err := createTables(db); err != nil {
		return nil, fmt.Errorf("creating tables: %w", err)
	}

	return db, nil
}

func createTables(db *sql.DB) error {
	statements := []string{
		`CREATE TABLE IF NOT EXISTS clothing_items (
			id INTEGER PRIMARY KEY AUTOINCREMENT,
			uid TEXT NOT NULL UNIQUE,
			owner TEXT NOT NULL DEFAULT '',
			name TEXT NOT NULL,
			imagePath TEXT NOT NULL,
			category TEXT NOT NULL,
			subCategory TEXT,
			fit TEXT,
			fabric TEXT,
			colors TEXT,
			pattern TEXT,
			brand TEXT,
			season TEXT,
			occasion TEXT,
			price REAL,
			purchaseDate TEXT,
			notes TEXT,
			isFavorite INTEGER DEFAULT 0,
			isArchived INTEGER DEFAULT 0,
			isWishlist INTEGER DEFAULT 0,
			timesWorn INTEGER DEFAULT 0,
			createdAt TEXT NOT NULL,
			updatedAt TEXT NOT NULL
		)`,
		`CREATE TABLE IF NOT EXISTS outfits (
			id INTEGER PRIMARY KEY AUTOINCREMENT,
			uid TEXT NOT NULL UNIQUE,
			owner TEXT NOT NULL DEFAULT '',
			name TEXT NOT NULL,
			clothingItemUids TEXT NOT NULL,
			occasion TEXT,
			season TEXT,
			notes TEXT,
			folder TEXT,
			mannequinImagePath TEXT,
			rating INTEGER DEFAULT 0,
			isFavorite INTEGER DEFAULT 0,
			timesWorn INTEGER DEFAULT 0,
			createdAt TEXT NOT NULL,
			updatedAt TEXT NOT NULL
		)`,
		`CREATE TABLE IF NOT EXISTS calendar_entries (
			id INTEGER PRIMARY KEY AUTOINCREMENT,
			uid TEXT NOT NULL UNIQUE,
			owner TEXT NOT NULL DEFAULT '',
			date TEXT NOT NULL,
			outfitUid TEXT NOT NULL,
			notes TEXT,
			createdAt TEXT NOT NULL
		)`,
		`CREATE TABLE IF NOT EXISTS custom_colors (
			id INTEGER PRIMARY KEY AUTOINCREMENT,
			owner TEXT NOT NULL DEFAULT '',
			name TEXT NOT NULL,
			hex TEXT NOT NULL,
			UNIQUE(owner, name)
		)`,
		`CREATE TABLE IF NOT EXISTS custom_patterns (
			id INTEGER PRIMARY KEY AUTOINCREMENT,
			owner TEXT NOT NULL DEFAULT '',
			name TEXT NOT NULL,
			UNIQUE(owner, name)
		)`,
		`CREATE TABLE IF NOT EXISTS custom_categories (
			id INTEGER PRIMARY KEY AUTOINCREMENT,
			owner TEXT NOT NULL DEFAULT '',
			name TEXT NOT NULL,
			UNIQUE(owner, name)
		)`,
		`CREATE TABLE IF NOT EXISTS user_settings (
			owner TEXT PRIMARY KEY,
			gender TEXT NOT NULL DEFAULT 'women',
			updatedAt TEXT NOT NULL
		)`,
		`CREATE TABLE IF NOT EXISTS ai_usage_events (
			id INTEGER PRIMARY KEY AUTOINCREMENT,
			owner TEXT NOT NULL,
			feature TEXT NOT NULL,
			model TEXT NOT NULL,
			status TEXT NOT NULL DEFAULT 'ok',
			attempts INTEGER NOT NULL DEFAULT 1,
			prompt_text_tokens INTEGER NOT NULL DEFAULT 0,
			prompt_image_tokens INTEGER NOT NULL DEFAULT 0,
			output_text_tokens INTEGER NOT NULL DEFAULT 0,
			output_image_tokens INTEGER NOT NULL DEFAULT 0,
			thought_tokens INTEGER NOT NULL DEFAULT 0,
			cached_tokens INTEGER NOT NULL DEFAULT 0,
			images_generated INTEGER NOT NULL DEFAULT 0,
			cost_micros_usd INTEGER NOT NULL DEFAULT 0,
			pricing_version TEXT NOT NULL DEFAULT '',
			latency_ms INTEGER NOT NULL DEFAULT 0,
			created_at TEXT NOT NULL
		)`,
		`CREATE INDEX IF NOT EXISTS idx_ai_usage_owner_time ON ai_usage_events(owner, created_at)`,
		`CREATE INDEX IF NOT EXISTS idx_ai_usage_feature_time ON ai_usage_events(feature, created_at)`,
	}

	for _, stmt := range statements {
		if _, err := db.Exec(stmt); err != nil {
			return fmt.Errorf("executing %q: %w", stmt[:50], err)
		}
	}

	// Migrations: add owner, fit, fabric, and isWishlist columns if missing
	migrations := []string{
		`ALTER TABLE clothing_items ADD COLUMN owner TEXT NOT NULL DEFAULT ''`,
		`ALTER TABLE clothing_items ADD COLUMN fit TEXT`,
		`ALTER TABLE clothing_items ADD COLUMN fabric TEXT`,
		`ALTER TABLE clothing_items ADD COLUMN isWishlist INTEGER DEFAULT 0`,
		`ALTER TABLE outfits ADD COLUMN owner TEXT NOT NULL DEFAULT ''`,
		`ALTER TABLE outfits ADD COLUMN folder TEXT`,
		`ALTER TABLE outfits ADD COLUMN mannequinImagePath TEXT`,
		`ALTER TABLE calendar_entries ADD COLUMN owner TEXT NOT NULL DEFAULT ''`,
		`ALTER TABLE custom_colors ADD COLUMN owner TEXT NOT NULL DEFAULT ''`,
		`ALTER TABLE custom_patterns ADD COLUMN owner TEXT NOT NULL DEFAULT ''`,
		`ALTER TABLE custom_categories ADD COLUMN owner TEXT NOT NULL DEFAULT ''`,
	}
	for _, m := range migrations {
		db.Exec(m) // ignore "duplicate column" errors
	}

	// Assign unowned data to 'yusuf' (seed data migration)
	db.Exec("UPDATE clothing_items SET owner = 'yusuf' WHERE owner = ''")
	db.Exec("UPDATE outfits SET owner = 'yusuf' WHERE owner = ''")
	db.Exec("UPDATE calendar_entries SET owner = 'yusuf' WHERE owner = ''")
	db.Exec("UPDATE custom_colors SET owner = 'yusuf' WHERE owner = ''")
	db.Exec("UPDATE custom_patterns SET owner = 'yusuf' WHERE owner = ''")
	db.Exec("UPDATE custom_categories SET owner = 'yusuf' WHERE owner = ''")

	return nil
}
