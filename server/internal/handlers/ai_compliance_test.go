package handlers

import (
	"bytes"
	"encoding/json"
	"net/http"
	"net/http/httptest"
	"path/filepath"
	"strings"
	"testing"

	"gardrop-server/internal/database"
	authmw "gardrop-server/internal/middleware"
)

func withAuthOwner(r *http.Request, owner string) *http.Request {
	return r.WithContext(authmw.WithUser(r.Context(), owner))
}

func TestProfileAIConsentUpdateAndGet(t *testing.T) {
	dbPath := filepath.Join(t.TempDir(), "test.db")
	db, err := database.Init(dbPath)
	if err != nil {
		t.Fatalf("db init: %v", err)
	}
	defer db.Close()

	h := New(db, t.TempDir(), nil)
	owner := "uid-consent-1"

	// Empty update should return 400
	req := withAuthOwner(httptest.NewRequest(http.MethodPut, "/api/profile", bytes.NewBufferString(`{}`)), owner)
	rec := httptest.NewRecorder()
	h.UpdateProfile(rec, req)
	if rec.Code != http.StatusBadRequest {
		t.Fatalf("expected 400 for empty body, got %d", rec.Code)
	}

	// Update aiConsent only -> preserves default gender
	req = withAuthOwner(httptest.NewRequest(http.MethodPut, "/api/profile", bytes.NewBufferString(`{"aiConsent":"granted"}`)), owner)
	rec = httptest.NewRecorder()
	h.UpdateProfile(rec, req)
	if rec.Code != http.StatusOK {
		t.Fatalf("expected 200, got %d (%s)", rec.Code, rec.Body.String())
	}
	var resp profileResponse
	if err := json.Unmarshal(rec.Body.Bytes(), &resp); err != nil {
		t.Fatalf("decode: %v", err)
	}
	if resp.AIConsent != "granted" || resp.Gender != "women" {
		t.Fatalf("unexpected profile: %+v", resp)
	}

	// Update gender only -> preserves aiConsent
	req = withAuthOwner(httptest.NewRequest(http.MethodPut, "/api/profile", bytes.NewBufferString(`{"gender":"men"}`)), owner)
	rec = httptest.NewRecorder()
	h.UpdateProfile(rec, req)
	if rec.Code != http.StatusOK {
		t.Fatalf("expected 200, got %d", rec.Code)
	}
	if err := json.Unmarshal(rec.Body.Bytes(), &resp); err != nil {
		t.Fatalf("decode: %v", err)
	}
	if resp.AIConsent != "granted" || resp.Gender != "men" {
		t.Fatalf("expected preserved granted + men, got %+v", resp)
	}

	// Invalid aiConsent returns 400
	req = withAuthOwner(httptest.NewRequest(http.MethodPut, "/api/profile", bytes.NewBufferString(`{"aiConsent":"maybe"}`)), owner)
	rec = httptest.NewRecorder()
	h.UpdateProfile(rec, req)
	if rec.Code != http.StatusBadRequest {
		t.Fatalf("expected 400 for invalid aiConsent, got %d", rec.Code)
	}

	// GET returns updated state
	req = withAuthOwner(httptest.NewRequest(http.MethodGet, "/api/profile", nil), owner)
	rec = httptest.NewRecorder()
	h.GetProfile(rec, req)
	if rec.Code != http.StatusOK {
		t.Fatalf("expected 200 on GET, got %d", rec.Code)
	}
	if err := json.Unmarshal(rec.Body.Bytes(), &resp); err != nil {
		t.Fatalf("decode: %v", err)
	}
	if resp.AIConsent != "granted" || resp.Gender != "men" {
		t.Fatalf("unexpected GET profile: %+v", resp)
	}
}

func TestRequireAIConsentMiddleware(t *testing.T) {
	dbPath := filepath.Join(t.TempDir(), "test.db")
	db, err := database.Init(dbPath)
	if err != nil {
		t.Fatalf("db init: %v", err)
	}
	defer db.Close()

	h := New(db, t.TempDir(), nil)
	called := 0
	protected := h.RequireAIConsent(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		called++
		w.WriteHeader(http.StatusOK)
	}))

	// Unset allows (backward compat for web)
	rec := httptest.NewRecorder()
	protected.ServeHTTP(rec, withAuthOwner(httptest.NewRequest(http.MethodPost, "/api/ai/style-dna", nil), "uid-unset"))
	if rec.Code != http.StatusOK || called != 1 {
		t.Fatalf("expected unset to pass, got %d called=%d", rec.Code, called)
	}

	// Explicitly declined blocks with 403 ai_consent_required
	_, _ = db.Exec(`INSERT INTO user_settings (owner, gender, ai_consent, updatedAt) VALUES (?, 'women', 'declined', '2026-12-29T00:00:00Z')`, "uid-declined")
	rec = httptest.NewRecorder()
	protected.ServeHTTP(rec, withAuthOwner(httptest.NewRequest(http.MethodPost, "/api/ai/style-dna", nil), "uid-declined"))
	if rec.Code != http.StatusForbidden {
		t.Fatalf("expected 403 for declined, got %d", rec.Code)
	}
	if !strings.Contains(rec.Body.String(), "ai_consent_required") {
		t.Fatalf("expected ai_consent_required code, got %s", rec.Body.String())
	}
	if called != 1 {
		t.Fatalf("handler must not execute when declined")
	}

	// Granted passes
	_, _ = db.Exec(`INSERT INTO user_settings (owner, gender, ai_consent, updatedAt) VALUES (?, 'women', 'granted', '2026-12-29T00:00:00Z')`, "uid-granted")
	rec = httptest.NewRecorder()
	protected.ServeHTTP(rec, withAuthOwner(httptest.NewRequest(http.MethodPost, "/api/ai/style-dna", nil), "uid-granted"))
	if rec.Code != http.StatusOK || called != 2 {
		t.Fatalf("expected granted to pass, got %d called=%d", rec.Code, called)
	}
}

func TestReportAIContentAndDeleteAccountAnonymizes(t *testing.T) {
	dbPath := filepath.Join(t.TempDir(), "test.db")
	db, err := database.Init(dbPath)
	if err != nil {
		t.Fatalf("db init: %v", err)
	}
	defer db.Close()

	h := New(db, t.TempDir(), nil)
	owner := "uid-reporter-42"

	// Validation: empty reason
	badReq := withAuthOwner(httptest.NewRequest(http.MethodPost, "/api/ai/report", bytes.NewBufferString(`{"feature":"mannequin","reason":""}`)), owner)
	badRec := httptest.NewRecorder()
	h.ReportAIContent(badRec, badReq)
	if badRec.Code != http.StatusBadRequest {
		t.Fatalf("expected 400 for empty reason, got %d", badRec.Code)
	}

	// Valid report
	body := `{"feature":"mannequin","reason":"Görsel bozuk","details":"kol hatalı","contentSnippet":"sample output"}`
	req := withAuthOwner(httptest.NewRequest(http.MethodPost, "/api/ai/report", bytes.NewBufferString(body)), owner)
	rec := httptest.NewRecorder()
	h.ReportAIContent(rec, req)
	if rec.Code != http.StatusCreated {
		t.Fatalf("expected 201, got %d (%s)", rec.Code, rec.Body.String())
	}

	var storedOwner, storedFeature string
	if err := db.QueryRow(`SELECT owner, feature FROM ai_content_reports LIMIT 1`).Scan(&storedOwner, &storedFeature); err != nil {
		t.Fatalf("query report: %v", err)
	}
	if storedOwner != owner || storedFeature != "mannequin" {
		t.Fatalf("unexpected report row: owner=%q feature=%q", storedOwner, storedFeature)
	}

	// Delete account anonymizes ai_content_reports.owner
	delReq := withAuthOwner(httptest.NewRequest(http.MethodDelete, "/api/account", nil), owner)
	delReq.Header.Set("X-Confirm-Delete", "DELETE")
	delRec := httptest.NewRecorder()
	h.DeleteAccount(delRec, delReq)
	if delRec.Code != http.StatusOK {
		t.Fatalf("expected 200 on delete, got %d (%s)", delRec.Code, delRec.Body.String())
	}

	if err := db.QueryRow(`SELECT owner FROM ai_content_reports LIMIT 1`).Scan(&storedOwner); err != nil {
		t.Fatalf("query report after delete: %v", err)
	}
	if storedOwner != anonymizeDeletedOwner(owner) {
		t.Fatalf("expected anonymized owner %q, got %q", anonymizeDeletedOwner(owner), storedOwner)
	}
}
