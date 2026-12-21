package database

import (
	"database/sql"
	"os"

	_ "github.com/mattn/go-sqlite3"
)

// Open opens a SQLite database connection using the DB_PATH environment variable
// (defaulting to "./gardrop.db") with WAL journal mode and a 5000ms busy timeout.
func Open() (*sql.DB, error) {
	dbPath := os.Getenv("DB_PATH")
	if dbPath == "" {
		dbPath = "./gardrop.db"
	}

	dsn := dbPath + "?_journal_mode=WAL&_busy_timeout=5000"
	db, err := sql.Open("sqlite3", dsn)
	if err != nil {
		return nil, err
	}

	// Verify the connection is working
	if err := db.Ping(); err != nil {
		db.Close()
		return nil, err
	}

	return db, nil
}
