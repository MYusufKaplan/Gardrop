package database

import (
	"database/sql"
	"fmt"
	"os"
	"strings"
	"time"

	_ "modernc.org/sqlite"
)

func Init(dbPath string) (*sql.DB, error) {
	db, err := sql.Open("sqlite", dbPath)
	if err != nil {
		return nil, fmt.Errorf("opening database: %w", err)
	}

	// Enable WAL mode for better concurrent read performance and busy timeout for bursts
	db.Exec("PRAGMA journal_mode=WAL")
	db.Exec("PRAGMA busy_timeout=5000")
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
		`CREATE TABLE IF NOT EXISTS users (
			uid TEXT PRIMARY KEY,
			email TEXT NOT NULL DEFAULT '',
			display_name TEXT NOT NULL DEFAULT '',
			provider TEXT NOT NULL DEFAULT '',
			role TEXT NOT NULL DEFAULT 'user',
			plan TEXT NOT NULL DEFAULT 'free',
			created_at TEXT NOT NULL,
			last_seen_at TEXT NOT NULL
		)`,
		`CREATE TABLE IF NOT EXISTS legacy_owner_migrations (
			legacy_owner TEXT PRIMARY KEY,
			new_uid TEXT NOT NULL,
			migrated_at TEXT NOT NULL
		)`,
		`CREATE TABLE IF NOT EXISTS credit_balances (
			owner TEXT PRIMARY KEY,
			monthly_credits INTEGER NOT NULL DEFAULT 0,
			monthly_cycle_end TEXT NOT NULL DEFAULT '',
			pack_credits INTEGER NOT NULL DEFAULT 0,
			welcome_stage INTEGER NOT NULL DEFAULT 0,
			is_complimentary_plus INTEGER NOT NULL DEFAULT 0,
			is_unlimited INTEGER NOT NULL DEFAULT 0,
			billing_account_token TEXT NOT NULL DEFAULT '',
			updated_at TEXT NOT NULL
		)`,
		`CREATE TABLE IF NOT EXISTS credit_ledger (
			id INTEGER PRIMARY KEY AUTOINCREMENT,
			owner TEXT NOT NULL,
			delta INTEGER NOT NULL,
			bucket TEXT NOT NULL,
			reason TEXT NOT NULL,
			status TEXT NOT NULL DEFAULT 'committed',
			idempotency_key TEXT NOT NULL UNIQUE,
			ref_id TEXT NOT NULL DEFAULT '',
			created_at TEXT NOT NULL
		)`,
		`CREATE INDEX IF NOT EXISTS idx_credit_ledger_owner_time ON credit_ledger(owner, created_at)`,
		`CREATE TABLE IF NOT EXISTS welcome_grant_claims (
			claim_hash TEXT PRIMARY KEY,
			claim_type TEXT NOT NULL,
			claimed_at TEXT NOT NULL
		)`,
		`CREATE TABLE IF NOT EXISTS feature_usage_counters (
			owner TEXT NOT NULL,
			bucket TEXT NOT NULL,
			period_key TEXT NOT NULL,
			count INTEGER NOT NULL DEFAULT 0,
			PRIMARY KEY(owner, bucket, period_key)
		)`,
		`CREATE TABLE IF NOT EXISTS subscription_entitlements (
			owner TEXT PRIMARY KEY,
			plan TEXT NOT NULL DEFAULT 'free',
			store TEXT NOT NULL DEFAULT '',
			product_id TEXT NOT NULL DEFAULT '',
			status TEXT NOT NULL DEFAULT 'expired',
			current_period_start TEXT NOT NULL DEFAULT '',
			current_period_end TEXT NOT NULL DEFAULT '',
			rc_original_app_user_id TEXT NOT NULL DEFAULT '',
			updated_at TEXT NOT NULL
		)`,
		`CREATE TABLE IF NOT EXISTS billing_webhook_events (
			event_id TEXT PRIMARY KEY,
			event_type TEXT NOT NULL,
			owner TEXT NOT NULL DEFAULT '',
			processed_at TEXT NOT NULL,
			payload_json TEXT NOT NULL
		)`,
		`CREATE TABLE IF NOT EXISTS store_purchases (
			id INTEGER PRIMARY KEY AUTOINCREMENT,
			owner TEXT NOT NULL,
			store TEXT NOT NULL,
			purchase_type TEXT NOT NULL,
			product_id TEXT NOT NULL,
			store_token TEXT NOT NULL,
			latest_tx_id TEXT NOT NULL DEFAULT '',
			state TEXT NOT NULL DEFAULT 'active',
			auto_renew INTEGER NOT NULL DEFAULT 0,
			acknowledged INTEGER NOT NULL DEFAULT 0,
			consumed INTEGER NOT NULL DEFAULT 0,
			credits_granted INTEGER NOT NULL DEFAULT 0,
			is_test INTEGER NOT NULL DEFAULT 0,
			period_start TEXT NOT NULL DEFAULT '',
			period_end TEXT NOT NULL DEFAULT '',
			created_at TEXT NOT NULL,
			updated_at TEXT NOT NULL,
			UNIQUE(store, store_token)
		)`,
		`CREATE INDEX IF NOT EXISTS idx_store_purchases_owner ON store_purchases(owner, store, purchase_type)`,
		`CREATE INDEX IF NOT EXISTS idx_store_purchases_tx ON store_purchases(store, latest_tx_id)`,
		`CREATE TABLE IF NOT EXISTS ai_content_reports (
			id INTEGER PRIMARY KEY AUTOINCREMENT,
			owner TEXT NOT NULL,
			feature TEXT NOT NULL,
			reason TEXT NOT NULL,
			details TEXT NOT NULL DEFAULT '',
			content_snippet TEXT NOT NULL DEFAULT '',
			created_at TEXT NOT NULL
		)`,
		`CREATE INDEX IF NOT EXISTS idx_ai_content_reports_time ON ai_content_reports(created_at)`,
		`CREATE TABLE IF NOT EXISTS product_events (
			id INTEGER PRIMARY KEY AUTOINCREMENT,
			owner TEXT NOT NULL DEFAULT '',
			anon_id TEXT NOT NULL DEFAULT '',
			session_id TEXT NOT NULL DEFAULT '',
			event_name TEXT NOT NULL,
			category TEXT NOT NULL DEFAULT '',
			platform TEXT NOT NULL DEFAULT '',
			app_version TEXT NOT NULL DEFAULT '',
			locale TEXT NOT NULL DEFAULT '',
			screen TEXT NOT NULL DEFAULT '',
			props_json TEXT NOT NULL DEFAULT '{}',
			utm_source TEXT NOT NULL DEFAULT '',
			utm_medium TEXT NOT NULL DEFAULT '',
			utm_campaign TEXT NOT NULL DEFAULT '',
			referrer TEXT NOT NULL DEFAULT '',
			created_at TEXT NOT NULL
		)`,
		`CREATE INDEX IF NOT EXISTS idx_product_events_time ON product_events(created_at)`,
		`CREATE INDEX IF NOT EXISTS idx_product_events_name_time ON product_events(event_name, created_at)`,
		`CREATE INDEX IF NOT EXISTS idx_product_events_owner_time ON product_events(owner, created_at)`,
		`CREATE INDEX IF NOT EXISTS idx_product_events_cat_time ON product_events(category, created_at)`,
		`CREATE INDEX IF NOT EXISTS idx_product_events_anon_time ON product_events(anon_id, created_at)`,
		`CREATE TABLE IF NOT EXISTS client_errors (
			id INTEGER PRIMARY KEY AUTOINCREMENT,
			owner TEXT NOT NULL DEFAULT '',
			platform TEXT NOT NULL DEFAULT '',
			app_version TEXT NOT NULL DEFAULT '',
			screen TEXT NOT NULL DEFAULT '',
			error_type TEXT NOT NULL DEFAULT '',
			message TEXT NOT NULL DEFAULT '',
			stack_snippet TEXT NOT NULL DEFAULT '',
			fatal INTEGER NOT NULL DEFAULT 0,
			created_at TEXT NOT NULL
		)`,
		`CREATE INDEX IF NOT EXISTS idx_client_errors_time ON client_errors(created_at)`,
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
		`ALTER TABLE credit_balances ADD COLUMN is_unlimited INTEGER NOT NULL DEFAULT 0`,
		`ALTER TABLE credit_balances ADD COLUMN billing_account_token TEXT NOT NULL DEFAULT ''`,
		`CREATE INDEX IF NOT EXISTS idx_credit_balances_account_token ON credit_balances(billing_account_token)`,
		`ALTER TABLE user_settings ADD COLUMN ai_consent TEXT NOT NULL DEFAULT ''`,
		`ALTER TABLE user_settings ADD COLUMN analytics_opt_out INTEGER NOT NULL DEFAULT 0`,
	}
	for _, m := range migrations {
		db.Exec(m) // ignore "duplicate column" errors
	}

	// Assign unowned data to 'yusuf' only in legacy (non-Firebase) mode.
	authMode := strings.ToLower(strings.TrimSpace(os.Getenv("AUTH_MODE")))
	isFirebase := authMode == "firebase" || (authMode == "" && strings.TrimSpace(os.Getenv("FIREBASE_PROJECT_ID")) != "")
	if !isFirebase {
		db.Exec("UPDATE clothing_items SET owner = 'yusuf' WHERE owner = ''")
		db.Exec("UPDATE outfits SET owner = 'yusuf' WHERE owner = ''")
		db.Exec("UPDATE calendar_entries SET owner = 'yusuf' WHERE owner = ''")
		db.Exec("UPDATE custom_colors SET owner = 'yusuf' WHERE owner = ''")
		db.Exec("UPDATE custom_patterns SET owner = 'yusuf' WHERE owner = ''")
		db.Exec("UPDATE custom_categories SET owner = 'yusuf' WHERE owner = ''")
	}

	return nil
}

// UserRecord represents a Firebase-authenticated user profile stored locally.
type UserRecord struct {
	UID         string
	Email       string
	DisplayName string
	Provider    string
	Role        string
	Plan        string
	CreatedAt   string
	LastSeenAt  string
}

// UpsertUser inserts a user record or updates mutable identity metadata while
// preserving existing role, plan, and created_at values.
func UpsertUser(db *sql.DB, u UserRecord) error {
	if db == nil {
		return nil
	}
	uid := strings.TrimSpace(u.UID)
	if uid == "" {
		return fmt.Errorf("empty user uid")
	}
	now := time.Now().UTC().Format(time.RFC3339)
	role := strings.TrimSpace(u.Role)
	if role == "" {
		role = "user"
	}
	plan := strings.TrimSpace(u.Plan)
	if plan == "" {
		plan = "free"
	}
	createdAt := strings.TrimSpace(u.CreatedAt)
	if createdAt == "" {
		createdAt = now
	}
	lastSeenAt := strings.TrimSpace(u.LastSeenAt)
	if lastSeenAt == "" {
		lastSeenAt = now
	}

	_, err := db.Exec(`INSERT INTO users (uid, email, display_name, provider, role, plan, created_at, last_seen_at)
		VALUES (?, ?, ?, ?, ?, ?, ?, ?)
		ON CONFLICT(uid) DO UPDATE SET
			email = CASE WHEN excluded.email != '' THEN excluded.email ELSE users.email END,
			display_name = CASE WHEN excluded.display_name != '' THEN excluded.display_name ELSE users.display_name END,
			provider = CASE WHEN excluded.provider != '' THEN excluded.provider ELSE users.provider END,
			last_seen_at = excluded.last_seen_at`,
		uid,
		strings.TrimSpace(u.Email),
		strings.TrimSpace(u.DisplayName),
		strings.TrimSpace(u.Provider),
		role,
		plan,
		createdAt,
		lastSeenAt,
	)
	return err
}

// GetUser fetches a user record by UID, returning (nil, nil) if not found.
func GetUser(db *sql.DB, uid string) (*UserRecord, error) {
	if db == nil {
		return nil, nil
	}
	var u UserRecord
	err := db.QueryRow(`SELECT uid, email, display_name, provider, role, plan, created_at, last_seen_at
		FROM users WHERE uid = ?`, strings.TrimSpace(uid)).Scan(
		&u.UID, &u.Email, &u.DisplayName, &u.Provider, &u.Role, &u.Plan, &u.CreatedAt, &u.LastSeenAt,
	)
	if err == sql.ErrNoRows {
		return nil, nil
	}
	if err != nil {
		return nil, err
	}
	return &u, nil
}

// MigrateLegacyOwner atomically remaps all records belonging to legacyOwner
// (e.g. "yusra") onto the user's immutable Firebase UID. It is idempotent and
// records completion in legacy_owner_migrations so it runs at most once.
func MigrateLegacyOwner(db *sql.DB, legacyOwner, newUID string) (bool, error) {
	if db == nil {
		return false, nil
	}
	legacyOwner = strings.TrimSpace(legacyOwner)
	newUID = strings.TrimSpace(newUID)
	if legacyOwner == "" || newUID == "" || legacyOwner == newUID {
		return false, nil
	}

	tx, err := db.Begin()
	if err != nil {
		return false, fmt.Errorf("begin legacy migration tx: %w", err)
	}
	defer func() {
		_ = tx.Rollback()
	}()

	var exists int
	err = tx.QueryRow(`SELECT 1 FROM legacy_owner_migrations WHERE legacy_owner = ?`, legacyOwner).Scan(&exists)
	if err == nil {
		return false, nil
	}
	if err != sql.ErrNoRows {
		return false, fmt.Errorf("check legacy migration: %w", err)
	}

	simpleTables := []string{
		"clothing_items",
		"outfits",
		"calendar_entries",
		"ai_usage_events",
		"product_events",
		"client_errors",
	}
	for _, tbl := range simpleTables {
		if _, err := tx.Exec(fmt.Sprintf(`UPDATE %s SET owner = ? WHERE owner = ?`, tbl), newUID, legacyOwner); err != nil {
			return false, fmt.Errorf("migrate %s: %w", tbl, err)
		}
	}

	uniqueTagTables := []string{
		"custom_colors",
		"custom_patterns",
		"custom_categories",
	}
	for _, tbl := range uniqueTagTables {
		if _, err := tx.Exec(fmt.Sprintf(`UPDATE OR IGNORE %s SET owner = ? WHERE owner = ?`, tbl), newUID, legacyOwner); err != nil {
			return false, fmt.Errorf("migrate %s: %w", tbl, err)
		}
		if _, err := tx.Exec(fmt.Sprintf(`DELETE FROM %s WHERE owner = ?`, tbl), legacyOwner); err != nil {
			return false, fmt.Errorf("cleanup duplicate %s: %w", tbl, err)
		}
	}

	var hasSettings int
	sErr := tx.QueryRow(`SELECT 1 FROM user_settings WHERE owner = ?`, legacyOwner).Scan(&hasSettings)
	if sErr == nil {
		if _, err := tx.Exec(`DELETE FROM user_settings WHERE owner = ?`, newUID); err != nil {
			return false, fmt.Errorf("clear target user_settings: %w", err)
		}
		if _, err := tx.Exec(`UPDATE user_settings SET owner = ? WHERE owner = ?`, newUID, legacyOwner); err != nil {
			return false, fmt.Errorf("migrate user_settings: %w", err)
		}
	} else if sErr != sql.ErrNoRows {
		return false, fmt.Errorf("check legacy user_settings: %w", sErr)
	}

	now := time.Now().UTC().Format(time.RFC3339)
	if _, err := tx.Exec(`INSERT INTO legacy_owner_migrations (legacy_owner, new_uid, migrated_at) VALUES (?, ?, ?)`,
		legacyOwner, newUID, now); err != nil {
		return false, fmt.Errorf("record legacy migration: %w", err)
	}

	if err := tx.Commit(); err != nil {
		return false, fmt.Errorf("commit legacy migration tx: %w", err)
	}
	return true, nil
}
