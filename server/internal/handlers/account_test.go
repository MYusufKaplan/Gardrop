package handlers

import (
	"context"
	"net/http"
	"net/http/httptest"
	"os"
	"path/filepath"
	"strings"
	"testing"
	"time"

	"gardrop-server/internal/database"
	authmw "gardrop-server/internal/middleware"
)

type mockIdentityClient struct {
	deletedUIDs []string
	deleteErr   error
}

func (m *mockIdentityClient) VerifyIDToken(context.Context, string) (*authmw.FirebaseClaims, error) {
	return nil, nil
}
func (m *mockIdentityClient) VerifySessionCookie(context.Context, string) (*authmw.FirebaseClaims, error) {
	return nil, nil
}
func (m *mockIdentityClient) CreateSessionCookie(context.Context, string, time.Duration) (string, error) {
	return "mock-cookie", nil
}
func (m *mockIdentityClient) DeleteUser(_ context.Context, uid string) error {
	if m.deleteErr != nil {
		return m.deleteErr
	}
	m.deletedUIDs = append(m.deletedUIDs, uid)
	return nil
}

func TestDeleteAccount_RequiresConfirmHeader(t *testing.T) {
	h := New(nil, t.TempDir(), nil)
	req := httptest.NewRequest(http.MethodDelete, "/api/account", nil)
	req = req.WithContext(authmw.WithUser(req.Context(), "uid-delete-me"))
	rec := httptest.NewRecorder()

	h.DeleteAccount(rec, req)
	if rec.Code != http.StatusBadRequest {
		t.Fatalf("expected 400 without confirmation header, got %d: %s", rec.Code, rec.Body.String())
	}
}

func TestDeleteAccount_WipesDataFilesAnonymizesUsageAndIsolatesOtherUsers(t *testing.T) {
	db, err := database.Init(filepath.Join(t.TempDir(), "test.db"))
	if err != nil {
		t.Fatalf("init db: %v", err)
	}
	defer db.Close()

	uploadsDir := t.TempDir()
	victim := "uid_victim_01"
	other := "uid_other_02"

	// Create user-scoped and legacy flat files for victim, plus files for other.
	victimDir := filepath.Join(uploadsDir, "users", victim)
	otherDir := filepath.Join(uploadsDir, "users", other)
	os.MkdirAll(victimDir, 0o755)
	os.MkdirAll(otherDir, 0o755)

	os.WriteFile(filepath.Join(victimDir, "item.jpg"), []byte("v1"), 0o644)
	os.WriteFile(filepath.Join(victimDir, "thumb_item.jpg"), []byte("vt1"), 0o644)
	os.WriteFile(filepath.Join(uploadsDir, "legacy.jpg"), []byte("vl1"), 0o644)
	os.WriteFile(filepath.Join(uploadsDir, "thumb_legacy.jpg"), []byte("vlt1"), 0o644)
	os.WriteFile(filepath.Join(otherDir, "keep.jpg"), []byte("o1"), 0o644)

	stmts := []string{
		`INSERT INTO users (uid, email, display_name, provider, role, plan, created_at, last_seen_at) VALUES ('uid_victim_01', 'v@example.com', 'Victim', 'google.com', 'user', 'free', '2026-01-01', '2026-01-01')`,
		`INSERT INTO users (uid, email, display_name, provider, role, plan, created_at, last_seen_at) VALUES ('uid_other_02', 'o@example.com', 'Other', 'google.com', 'user', 'free', '2026-01-01', '2026-01-01')`,
		`INSERT INTO clothing_items (uid, owner, name, imagePath, category, createdAt, updatedAt) VALUES ('vc1', 'uid_victim_01', 'VItem1', 'users/uid_victim_01/item.jpg', 'Üst', '2026-01-01', '2026-01-01')`,
		`INSERT INTO clothing_items (uid, owner, name, imagePath, category, createdAt, updatedAt) VALUES ('vc2', 'uid_victim_01', 'VItemLegacy', 'legacy.jpg', 'Alt', '2026-01-01', '2026-01-01')`,
		`INSERT INTO clothing_items (uid, owner, name, imagePath, category, createdAt, updatedAt) VALUES ('oc1', 'uid_other_02', 'OItem', 'users/uid_other_02/keep.jpg', 'Üst', '2026-01-01', '2026-01-01')`,
		`INSERT INTO outfits (uid, owner, name, clothingItemUids, mannequinImagePath, createdAt, updatedAt) VALUES ('vo1', 'uid_victim_01', 'VOutfit', 'vc1', 'users/uid_victim_01/item.jpg', '2026-01-01', '2026-01-01')`,
		`INSERT INTO outfits (uid, owner, name, clothingItemUids, createdAt, updatedAt) VALUES ('oo1', 'uid_other_02', 'OOutfit', 'oc1', '2026-01-01', '2026-01-01')`,
		`INSERT INTO calendar_entries (uid, owner, date, outfitUid, createdAt) VALUES ('vcal', 'uid_victim_01', '2026-01-02', 'vo1', '2026-01-01')`,
		`INSERT INTO custom_colors (owner, name, hex) VALUES ('uid_victim_01', 'Bej', '#D8CBB8'), ('uid_other_02', 'Siyah', '#111111')`,
		`INSERT INTO custom_patterns (owner, name) VALUES ('uid_victim_01', 'Çizgili'), ('uid_other_02', 'Düz')`,
		`INSERT INTO custom_categories (owner, name) VALUES ('uid_victim_01', 'Eşarp'), ('uid_other_02', 'Kem')`,
		`INSERT INTO user_settings (owner, gender, updatedAt) VALUES ('uid_victim_01', 'women', '2026-01-01'), ('uid_other_02', 'men', '2026-01-01')`,
		`INSERT INTO ai_usage_events (owner, feature, model, status, cost_micros_usd, created_at) VALUES ('uid_victim_01', 'auto_tag', 'gemini-3.5-flash-lite', 'ok', 1234, '2026-01-01T00:00:00Z')`,
		`INSERT INTO ai_usage_events (owner, feature, model, status, cost_micros_usd, created_at) VALUES ('uid_other_02', 'auto_tag', 'gemini-3.5-flash-lite', 'ok', 5678, '2026-01-01T00:00:00Z')`,
	}
	for _, s := range stmts {
		if _, err := db.Exec(s); err != nil {
			t.Fatalf("seed stmt %q: %v", s, err)
		}
	}

	mockID := &mockIdentityClient{}
	h := New(db, uploadsDir, nil)
	h.SetIdentityClient(mockID)

	req := httptest.NewRequest(http.MethodDelete, "/api/account", nil)
	req.Header.Set("X-Confirm-Delete", "DELETE")
	req = req.WithContext(authmw.WithUser(req.Context(), victim))
	rec := httptest.NewRecorder()

	h.DeleteAccount(rec, req)
	if rec.Code != http.StatusOK {
		t.Fatalf("expected 200, got %d: %s", rec.Code, rec.Body.String())
	}

	// Victim rows wiped across all 8 user tables.
	for _, tbl := range []string{"clothing_items", "outfits", "calendar_entries", "custom_colors", "custom_patterns", "custom_categories", "user_settings"} {
		var n int
		db.QueryRow("SELECT COUNT(*) FROM "+tbl+" WHERE owner = ?", victim).Scan(&n)
		if n != 0 {
			t.Fatalf("expected 0 victim rows in %s, got %d", tbl, n)
		}
	}
	var victimUsers int
	db.QueryRow("SELECT COUNT(*) FROM users WHERE uid = ?", victim).Scan(&victimUsers)
	if victimUsers != 0 {
		t.Fatalf("expected victim deleted from users table, got %d", victimUsers)
	}

	// Other user's data untouched.
	var otherItems, otherUsers int
	db.QueryRow("SELECT COUNT(*) FROM clothing_items WHERE owner = ?", other).Scan(&otherItems)
	db.QueryRow("SELECT COUNT(*) FROM users WHERE uid = ?", other).Scan(&otherUsers)
	if otherItems != 1 || otherUsers != 1 {
		t.Fatalf("expected other user untouched, got items=%d users=%d", otherItems, otherUsers)
	}

	// AI usage event anonymized for COGS accounting.
	expectedAnon := anonymizeDeletedOwner(victim)
	if !strings.HasPrefix(expectedAnon, "deleted:") || len(expectedAnon) != len("deleted:")+8 {
		t.Fatalf("unexpected anon owner format: %q", expectedAnon)
	}
	var anonCost int64
	if err := db.QueryRow("SELECT cost_micros_usd FROM ai_usage_events WHERE owner = ?", expectedAnon).Scan(&anonCost); err != nil || anonCost != 1234 {
		t.Fatalf("expected anonymized event with cost=1234, got cost=%d err=%v", anonCost, err)
	}
	var victimEvents int
	db.QueryRow("SELECT COUNT(*) FROM ai_usage_events WHERE owner = ?", victim).Scan(&victimEvents)
	if victimEvents != 0 {
		t.Fatalf("expected 0 un-anonymized victim events, got %d", victimEvents)
	}

	// Victim files wiped, other user's file preserved.
	for _, gone := range []string{
		victimDir,
		filepath.Join(uploadsDir, "legacy.jpg"),
		filepath.Join(uploadsDir, "thumb_legacy.jpg"),
	} {
		if _, err := os.Stat(gone); !os.IsNotExist(err) {
			t.Fatalf("expected %s deleted, stat err=%v", gone, err)
		}
	}
	if _, err := os.Stat(filepath.Join(otherDir, "keep.jpg")); err != nil {
		t.Fatalf("expected other user's file kept, got err=%v", err)
	}

	// Firebase Auth DeleteUser called exactly once for victim.
	if len(mockID.deletedUIDs) != 1 || mockID.deletedUIDs[0] != victim {
		t.Fatalf("expected DeleteUser([%s]), got %+v", victim, mockID.deletedUIDs)
	}
}
