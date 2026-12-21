package database

import "database/sql"

// RunMigrations creates all required tables if they do not already exist.
// It preserves any existing data (uses CREATE TABLE IF NOT EXISTS).
func RunMigrations(db *sql.DB) error {
	migrations := []string{
		`CREATE TABLE IF NOT EXISTS clothing_items (
			id           INTEGER PRIMARY KEY AUTOINCREMENT,
			uid          TEXT    NOT NULL UNIQUE,
			name         TEXT    NOT NULL,
			imagePath    TEXT    NOT NULL,
			category     TEXT    NOT NULL,
			subCategory  TEXT,
			colors       TEXT,
			pattern      TEXT,
			brand        TEXT,
			season       TEXT,
			occasion     TEXT,
			price        REAL,
			purchaseDate TEXT,
			notes        TEXT,
			isFavorite   INTEGER NOT NULL DEFAULT 0,
			isArchived   INTEGER NOT NULL DEFAULT 0,
			timesWorn    INTEGER NOT NULL DEFAULT 0,
			createdAt    TEXT    NOT NULL,
			updatedAt    TEXT    NOT NULL
		)`,
		`CREATE TABLE IF NOT EXISTS outfits (
			id               INTEGER PRIMARY KEY AUTOINCREMENT,
			uid              TEXT    NOT NULL UNIQUE,
			name             TEXT    NOT NULL,
			clothingItemUids TEXT,
			occasion         TEXT,
			season           TEXT,
			notes            TEXT,
			rating           INTEGER NOT NULL DEFAULT 0,
			isFavorite       INTEGER NOT NULL DEFAULT 0,
			timesWorn        INTEGER NOT NULL DEFAULT 0,
			createdAt        TEXT    NOT NULL,
			updatedAt        TEXT    NOT NULL
		)`,
		`CREATE TABLE IF NOT EXISTS calendar_entries (
			id        INTEGER PRIMARY KEY AUTOINCREMENT,
			uid       TEXT    NOT NULL UNIQUE,
			date      TEXT    NOT NULL,
			outfitUid TEXT    NOT NULL,
			notes     TEXT,
			createdAt TEXT    NOT NULL
		)`,
		`CREATE TABLE IF NOT EXISTS custom_tags (
			id    INTEGER PRIMARY KEY AUTOINCREMENT,
			type  TEXT NOT NULL,
			name  TEXT NOT NULL,
			value TEXT,
			UNIQUE(type, name)
		)`,
	}

	for _, m := range migrations {
		if _, err := db.Exec(m); err != nil {
			return err
		}
	}

	return nil
}
