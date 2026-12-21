package handlers

import (
	"bytes"
	"encoding/json"
	"net/http"
	"net/http/httptest"
	"testing"

	"github.com/go-chi/chi/v5"
	_ "github.com/mattn/go-sqlite3"
)

func setupCalendarHandler(t *testing.T) *chi.Mux {
	t.Helper()
	db := setupTestDB(t)

	h := &CalendarHandler{DB: db}
	r := chi.NewRouter()
	r.Get("/api/calendar", h.List)
	r.Post("/api/calendar", h.Create)
	r.Delete("/api/calendar/{uid}", h.Delete)

	return r
}

func TestCalendarList_Empty(t *testing.T) {
	router := setupCalendarHandler(t)

	req := httptest.NewRequest(http.MethodGet, "/api/calendar", nil)
	w := httptest.NewRecorder()
	router.ServeHTTP(w, req)

	if w.Code != http.StatusOK {
		t.Fatalf("expected 200, got %d", w.Code)
	}

	var items []map[string]interface{}
	if err := json.NewDecoder(w.Body).Decode(&items); err != nil {
		t.Fatalf("failed to decode response: %v", err)
	}
	if len(items) != 0 {
		t.Fatalf("expected empty array, got %d items", len(items))
	}
}

func TestCalendarCreate_Success(t *testing.T) {
	router := setupCalendarHandler(t)

	body := `{
		"uid": "cal-uid-001",
		"date": "2024-03-15",
		"outfitUid": "outfit-uid-001",
		"notes": "Date night outfit",
		"createdAt": "2024-01-01T00:00:00.000"
	}`

	req := httptest.NewRequest(http.MethodPost, "/api/calendar", bytes.NewBufferString(body))
	req.Header.Set("Content-Type", "application/json")
	w := httptest.NewRecorder()
	router.ServeHTTP(w, req)

	if w.Code != http.StatusCreated {
		t.Fatalf("expected 201, got %d: %s", w.Code, w.Body.String())
	}

	var resp map[string]interface{}
	if err := json.NewDecoder(w.Body).Decode(&resp); err != nil {
		t.Fatalf("failed to decode response: %v", err)
	}
	if _, ok := resp["id"]; !ok {
		t.Fatal("expected 'id' in response")
	}

	// Verify the entry is in the list
	req = httptest.NewRequest(http.MethodGet, "/api/calendar", nil)
	w = httptest.NewRecorder()
	router.ServeHTTP(w, req)

	var items []map[string]interface{}
	json.NewDecoder(w.Body).Decode(&items)
	if len(items) != 1 {
		t.Fatalf("expected 1 item, got %d", len(items))
	}
	if items[0]["uid"] != "cal-uid-001" {
		t.Fatalf("expected uid 'cal-uid-001', got %v", items[0]["uid"])
	}
	if items[0]["outfitUid"] != "outfit-uid-001" {
		t.Fatalf("expected outfitUid 'outfit-uid-001', got %v", items[0]["outfitUid"])
	}
}

func TestCalendarCreate_DuplicateUID(t *testing.T) {
	router := setupCalendarHandler(t)

	body := `{
		"uid": "dup-cal-uid",
		"date": "2024-03-15",
		"outfitUid": "outfit-uid-001",
		"createdAt": "2024-01-01T00:00:00.000"
	}`

	req := httptest.NewRequest(http.MethodPost, "/api/calendar", bytes.NewBufferString(body))
	w := httptest.NewRecorder()
	router.ServeHTTP(w, req)
	if w.Code != http.StatusCreated {
		t.Fatalf("first create expected 201, got %d", w.Code)
	}

	// Try to create again with same UID
	req = httptest.NewRequest(http.MethodPost, "/api/calendar", bytes.NewBufferString(body))
	w = httptest.NewRecorder()
	router.ServeHTTP(w, req)
	if w.Code != http.StatusConflict {
		t.Fatalf("expected 409, got %d: %s", w.Code, w.Body.String())
	}
}

func TestCalendarCreate_MissingFields(t *testing.T) {
	router := setupCalendarHandler(t)

	// Missing date and outfitUid
	body := `{"uid": "cal-uid-002", "createdAt": "2024-01-01T00:00:00.000"}`
	req := httptest.NewRequest(http.MethodPost, "/api/calendar", bytes.NewBufferString(body))
	req.Header.Set("Content-Type", "application/json")
	w := httptest.NewRecorder()
	router.ServeHTTP(w, req)

	if w.Code != http.StatusBadRequest {
		t.Fatalf("expected 400, got %d: %s", w.Code, w.Body.String())
	}

	var resp map[string]interface{}
	json.NewDecoder(w.Body).Decode(&resp)
	errMsg, ok := resp["error"].(string)
	if !ok {
		t.Fatal("expected 'error' field in response")
	}
	if !contains(errMsg, "date") || !contains(errMsg, "outfitUid") {
		t.Fatalf("expected error to mention 'date' and 'outfitUid', got: %s", errMsg)
	}
}

func TestCalendarDelete_Success(t *testing.T) {
	router := setupCalendarHandler(t)

	body := `{
		"uid": "delete-cal-uid",
		"date": "2024-03-15",
		"outfitUid": "outfit-uid-001",
		"createdAt": "2024-01-01T00:00:00.000"
	}`
	req := httptest.NewRequest(http.MethodPost, "/api/calendar", bytes.NewBufferString(body))
	w := httptest.NewRecorder()
	router.ServeHTTP(w, req)
	if w.Code != http.StatusCreated {
		t.Fatalf("create expected 201, got %d", w.Code)
	}

	req = httptest.NewRequest(http.MethodDelete, "/api/calendar/delete-cal-uid", nil)
	w = httptest.NewRecorder()
	router.ServeHTTP(w, req)

	if w.Code != http.StatusNoContent {
		t.Fatalf("expected 204, got %d: %s", w.Code, w.Body.String())
	}

	// Verify entry is gone from list
	req = httptest.NewRequest(http.MethodGet, "/api/calendar", nil)
	w = httptest.NewRecorder()
	router.ServeHTTP(w, req)

	var items []map[string]interface{}
	json.NewDecoder(w.Body).Decode(&items)
	if len(items) != 0 {
		t.Fatalf("expected empty list after delete, got %d items", len(items))
	}
}

func TestCalendarDelete_NotFound(t *testing.T) {
	router := setupCalendarHandler(t)

	req := httptest.NewRequest(http.MethodDelete, "/api/calendar/nonexistent", nil)
	w := httptest.NewRecorder()
	router.ServeHTTP(w, req)

	if w.Code != http.StatusNotFound {
		t.Fatalf("expected 404, got %d", w.Code)
	}
}

// contains checks if a string contains a substring (case-sensitive).
func contains(s, substr string) bool {
	return len(s) >= len(substr) && (s == substr || len(s) > 0 && containsSubstr(s, substr))
}

func containsSubstr(s, substr string) bool {
	for i := 0; i <= len(s)-len(substr); i++ {
		if s[i:i+len(substr)] == substr {
			return true
		}
	}
	return false
}
