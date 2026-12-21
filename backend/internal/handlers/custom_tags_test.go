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

func setupCustomTagsHandler(t *testing.T) *chi.Mux {
	t.Helper()
	db := setupTestDB(t)

	h := &CustomTagsHandler{DB: db}
	r := chi.NewRouter()
	r.Get("/api/custom-tags", h.GetAll)
	r.Post("/api/custom-tags/colors", h.AddColor)
	r.Delete("/api/custom-tags/colors/{name}", h.RemoveColor)
	r.Post("/api/custom-tags/patterns", h.AddPattern)
	r.Delete("/api/custom-tags/patterns/{name}", h.RemovePattern)
	r.Post("/api/custom-tags/categories", h.AddCategory)
	r.Delete("/api/custom-tags/categories/{name}", h.RemoveCategory)

	return r
}

func TestCustomTagsGetAll_Empty(t *testing.T) {
	router := setupCustomTagsHandler(t)

	req := httptest.NewRequest(http.MethodGet, "/api/custom-tags", nil)
	w := httptest.NewRecorder()
	router.ServeHTTP(w, req)

	if w.Code != http.StatusOK {
		t.Fatalf("expected 200, got %d", w.Code)
	}

	var resp allTagsResponse
	if err := json.NewDecoder(w.Body).Decode(&resp); err != nil {
		t.Fatalf("failed to decode response: %v", err)
	}
	if len(resp.Colors) != 0 {
		t.Fatalf("expected empty colors, got %d", len(resp.Colors))
	}
	if len(resp.Patterns) != 0 {
		t.Fatalf("expected empty patterns, got %d", len(resp.Patterns))
	}
	if len(resp.Categories) != 0 {
		t.Fatalf("expected empty categories, got %d", len(resp.Categories))
	}
}

func TestCustomTagsAddColor_Success(t *testing.T) {
	router := setupCustomTagsHandler(t)

	body := `{"name": "Mercan", "hex": "FF7F50"}`
	req := httptest.NewRequest(http.MethodPost, "/api/custom-tags/colors", bytes.NewBufferString(body))
	req.Header.Set("Content-Type", "application/json")
	w := httptest.NewRecorder()
	router.ServeHTTP(w, req)

	if w.Code != http.StatusCreated {
		t.Fatalf("expected 201, got %d: %s", w.Code, w.Body.String())
	}

	// Verify it appears in GetAll
	req = httptest.NewRequest(http.MethodGet, "/api/custom-tags", nil)
	w = httptest.NewRecorder()
	router.ServeHTTP(w, req)

	var resp allTagsResponse
	json.NewDecoder(w.Body).Decode(&resp)
	if len(resp.Colors) != 1 {
		t.Fatalf("expected 1 color, got %d", len(resp.Colors))
	}
	if resp.Colors[0].Name != "Mercan" {
		t.Fatalf("expected color name 'Mercan', got %q", resp.Colors[0].Name)
	}
	if resp.Colors[0].Hex != "FF7F50" {
		t.Fatalf("expected hex 'FF7F50', got %q", resp.Colors[0].Hex)
	}
}

func TestCustomTagsAddColor_MissingName(t *testing.T) {
	router := setupCustomTagsHandler(t)

	body := `{"hex": "FF7F50"}`
	req := httptest.NewRequest(http.MethodPost, "/api/custom-tags/colors", bytes.NewBufferString(body))
	req.Header.Set("Content-Type", "application/json")
	w := httptest.NewRecorder()
	router.ServeHTTP(w, req)

	if w.Code != http.StatusBadRequest {
		t.Fatalf("expected 400, got %d: %s", w.Code, w.Body.String())
	}
}

func TestCustomTagsAddColor_MissingHex(t *testing.T) {
	router := setupCustomTagsHandler(t)

	body := `{"name": "Mercan"}`
	req := httptest.NewRequest(http.MethodPost, "/api/custom-tags/colors", bytes.NewBufferString(body))
	req.Header.Set("Content-Type", "application/json")
	w := httptest.NewRecorder()
	router.ServeHTTP(w, req)

	if w.Code != http.StatusBadRequest {
		t.Fatalf("expected 400, got %d: %s", w.Code, w.Body.String())
	}
}

func TestCustomTagsAddColor_Duplicate(t *testing.T) {
	router := setupCustomTagsHandler(t)

	body := `{"name": "Mercan", "hex": "FF7F50"}`
	req := httptest.NewRequest(http.MethodPost, "/api/custom-tags/colors", bytes.NewBufferString(body))
	w := httptest.NewRecorder()
	router.ServeHTTP(w, req)
	if w.Code != http.StatusCreated {
		t.Fatalf("first create expected 201, got %d", w.Code)
	}

	// Try to add same color again
	req = httptest.NewRequest(http.MethodPost, "/api/custom-tags/colors", bytes.NewBufferString(body))
	w = httptest.NewRecorder()
	router.ServeHTTP(w, req)
	if w.Code != http.StatusConflict {
		t.Fatalf("expected 409, got %d: %s", w.Code, w.Body.String())
	}
}

func TestCustomTagsRemoveColor_Success(t *testing.T) {
	router := setupCustomTagsHandler(t)

	// Add a color first
	body := `{"name": "Mercan", "hex": "FF7F50"}`
	req := httptest.NewRequest(http.MethodPost, "/api/custom-tags/colors", bytes.NewBufferString(body))
	w := httptest.NewRecorder()
	router.ServeHTTP(w, req)
	if w.Code != http.StatusCreated {
		t.Fatalf("create expected 201, got %d", w.Code)
	}

	// Remove it
	req = httptest.NewRequest(http.MethodDelete, "/api/custom-tags/colors/Mercan", nil)
	w = httptest.NewRecorder()
	router.ServeHTTP(w, req)

	if w.Code != http.StatusNoContent {
		t.Fatalf("expected 204, got %d: %s", w.Code, w.Body.String())
	}

	// Verify it's gone
	req = httptest.NewRequest(http.MethodGet, "/api/custom-tags", nil)
	w = httptest.NewRecorder()
	router.ServeHTTP(w, req)

	var resp allTagsResponse
	json.NewDecoder(w.Body).Decode(&resp)
	if len(resp.Colors) != 0 {
		t.Fatalf("expected 0 colors after delete, got %d", len(resp.Colors))
	}
}

func TestCustomTagsAddPattern_Success(t *testing.T) {
	router := setupCustomTagsHandler(t)

	body := `{"name": "Batik"}`
	req := httptest.NewRequest(http.MethodPost, "/api/custom-tags/patterns", bytes.NewBufferString(body))
	req.Header.Set("Content-Type", "application/json")
	w := httptest.NewRecorder()
	router.ServeHTTP(w, req)

	if w.Code != http.StatusCreated {
		t.Fatalf("expected 201, got %d: %s", w.Code, w.Body.String())
	}

	// Verify it appears in GetAll
	req = httptest.NewRequest(http.MethodGet, "/api/custom-tags", nil)
	w = httptest.NewRecorder()
	router.ServeHTTP(w, req)

	var resp allTagsResponse
	json.NewDecoder(w.Body).Decode(&resp)
	if len(resp.Patterns) != 1 {
		t.Fatalf("expected 1 pattern, got %d", len(resp.Patterns))
	}
	if resp.Patterns[0] != "Batik" {
		t.Fatalf("expected pattern 'Batik', got %q", resp.Patterns[0])
	}
}

func TestCustomTagsAddPattern_MissingName(t *testing.T) {
	router := setupCustomTagsHandler(t)

	body := `{}`
	req := httptest.NewRequest(http.MethodPost, "/api/custom-tags/patterns", bytes.NewBufferString(body))
	req.Header.Set("Content-Type", "application/json")
	w := httptest.NewRecorder()
	router.ServeHTTP(w, req)

	if w.Code != http.StatusBadRequest {
		t.Fatalf("expected 400, got %d: %s", w.Code, w.Body.String())
	}
}

func TestCustomTagsAddPattern_Duplicate(t *testing.T) {
	router := setupCustomTagsHandler(t)

	body := `{"name": "Batik"}`
	req := httptest.NewRequest(http.MethodPost, "/api/custom-tags/patterns", bytes.NewBufferString(body))
	w := httptest.NewRecorder()
	router.ServeHTTP(w, req)
	if w.Code != http.StatusCreated {
		t.Fatalf("first create expected 201, got %d", w.Code)
	}

	req = httptest.NewRequest(http.MethodPost, "/api/custom-tags/patterns", bytes.NewBufferString(body))
	w = httptest.NewRecorder()
	router.ServeHTTP(w, req)
	if w.Code != http.StatusConflict {
		t.Fatalf("expected 409, got %d: %s", w.Code, w.Body.String())
	}
}

func TestCustomTagsRemovePattern_Success(t *testing.T) {
	router := setupCustomTagsHandler(t)

	body := `{"name": "Batik"}`
	req := httptest.NewRequest(http.MethodPost, "/api/custom-tags/patterns", bytes.NewBufferString(body))
	w := httptest.NewRecorder()
	router.ServeHTTP(w, req)

	req = httptest.NewRequest(http.MethodDelete, "/api/custom-tags/patterns/Batik", nil)
	w = httptest.NewRecorder()
	router.ServeHTTP(w, req)

	if w.Code != http.StatusNoContent {
		t.Fatalf("expected 204, got %d: %s", w.Code, w.Body.String())
	}

	// Verify it's gone
	req = httptest.NewRequest(http.MethodGet, "/api/custom-tags", nil)
	w = httptest.NewRecorder()
	router.ServeHTTP(w, req)

	var resp allTagsResponse
	json.NewDecoder(w.Body).Decode(&resp)
	if len(resp.Patterns) != 0 {
		t.Fatalf("expected 0 patterns after delete, got %d", len(resp.Patterns))
	}
}

func TestCustomTagsAddCategory_Success(t *testing.T) {
	router := setupCustomTagsHandler(t)

	body := `{"name": "Pijama"}`
	req := httptest.NewRequest(http.MethodPost, "/api/custom-tags/categories", bytes.NewBufferString(body))
	req.Header.Set("Content-Type", "application/json")
	w := httptest.NewRecorder()
	router.ServeHTTP(w, req)

	if w.Code != http.StatusCreated {
		t.Fatalf("expected 201, got %d: %s", w.Code, w.Body.String())
	}

	// Verify it appears in GetAll
	req = httptest.NewRequest(http.MethodGet, "/api/custom-tags", nil)
	w = httptest.NewRecorder()
	router.ServeHTTP(w, req)

	var resp allTagsResponse
	json.NewDecoder(w.Body).Decode(&resp)
	if len(resp.Categories) != 1 {
		t.Fatalf("expected 1 category, got %d", len(resp.Categories))
	}
	if resp.Categories[0] != "Pijama" {
		t.Fatalf("expected category 'Pijama', got %q", resp.Categories[0])
	}
}

func TestCustomTagsAddCategory_MissingName(t *testing.T) {
	router := setupCustomTagsHandler(t)

	body := `{}`
	req := httptest.NewRequest(http.MethodPost, "/api/custom-tags/categories", bytes.NewBufferString(body))
	req.Header.Set("Content-Type", "application/json")
	w := httptest.NewRecorder()
	router.ServeHTTP(w, req)

	if w.Code != http.StatusBadRequest {
		t.Fatalf("expected 400, got %d: %s", w.Code, w.Body.String())
	}
}

func TestCustomTagsAddCategory_Duplicate(t *testing.T) {
	router := setupCustomTagsHandler(t)

	body := `{"name": "Pijama"}`
	req := httptest.NewRequest(http.MethodPost, "/api/custom-tags/categories", bytes.NewBufferString(body))
	w := httptest.NewRecorder()
	router.ServeHTTP(w, req)
	if w.Code != http.StatusCreated {
		t.Fatalf("first create expected 201, got %d", w.Code)
	}

	req = httptest.NewRequest(http.MethodPost, "/api/custom-tags/categories", bytes.NewBufferString(body))
	w = httptest.NewRecorder()
	router.ServeHTTP(w, req)
	if w.Code != http.StatusConflict {
		t.Fatalf("expected 409, got %d: %s", w.Code, w.Body.String())
	}
}

func TestCustomTagsRemoveCategory_Success(t *testing.T) {
	router := setupCustomTagsHandler(t)

	body := `{"name": "Pijama"}`
	req := httptest.NewRequest(http.MethodPost, "/api/custom-tags/categories", bytes.NewBufferString(body))
	w := httptest.NewRecorder()
	router.ServeHTTP(w, req)

	req = httptest.NewRequest(http.MethodDelete, "/api/custom-tags/categories/Pijama", nil)
	w = httptest.NewRecorder()
	router.ServeHTTP(w, req)

	if w.Code != http.StatusNoContent {
		t.Fatalf("expected 204, got %d: %s", w.Code, w.Body.String())
	}

	// Verify it's gone
	req = httptest.NewRequest(http.MethodGet, "/api/custom-tags", nil)
	w = httptest.NewRecorder()
	router.ServeHTTP(w, req)

	var resp allTagsResponse
	json.NewDecoder(w.Body).Decode(&resp)
	if len(resp.Categories) != 0 {
		t.Fatalf("expected 0 categories after delete, got %d", len(resp.Categories))
	}
}

func TestCustomTagsAddColor_InvalidJSON(t *testing.T) {
	router := setupCustomTagsHandler(t)

	req := httptest.NewRequest(http.MethodPost, "/api/custom-tags/colors", bytes.NewBufferString("not json"))
	w := httptest.NewRecorder()
	router.ServeHTTP(w, req)

	if w.Code != http.StatusBadRequest {
		t.Fatalf("expected 400, got %d", w.Code)
	}
}

func TestCustomTagsAddPattern_InvalidJSON(t *testing.T) {
	router := setupCustomTagsHandler(t)

	req := httptest.NewRequest(http.MethodPost, "/api/custom-tags/patterns", bytes.NewBufferString("not json"))
	w := httptest.NewRecorder()
	router.ServeHTTP(w, req)

	if w.Code != http.StatusBadRequest {
		t.Fatalf("expected 400, got %d", w.Code)
	}
}

func TestCustomTagsAddCategory_InvalidJSON(t *testing.T) {
	router := setupCustomTagsHandler(t)

	req := httptest.NewRequest(http.MethodPost, "/api/custom-tags/categories", bytes.NewBufferString("not json"))
	w := httptest.NewRecorder()
	router.ServeHTTP(w, req)

	if w.Code != http.StatusBadRequest {
		t.Fatalf("expected 400, got %d", w.Code)
	}
}

func TestCustomTagsGetAll_MixedTypes(t *testing.T) {
	router := setupCustomTagsHandler(t)

	// Add a color
	req := httptest.NewRequest(http.MethodPost, "/api/custom-tags/colors", bytes.NewBufferString(`{"name": "Mercan", "hex": "FF7F50"}`))
	w := httptest.NewRecorder()
	router.ServeHTTP(w, req)
	if w.Code != http.StatusCreated {
		t.Fatalf("add color expected 201, got %d", w.Code)
	}

	// Add a pattern
	req = httptest.NewRequest(http.MethodPost, "/api/custom-tags/patterns", bytes.NewBufferString(`{"name": "Batik"}`))
	w = httptest.NewRecorder()
	router.ServeHTTP(w, req)
	if w.Code != http.StatusCreated {
		t.Fatalf("add pattern expected 201, got %d", w.Code)
	}

	// Add a category
	req = httptest.NewRequest(http.MethodPost, "/api/custom-tags/categories", bytes.NewBufferString(`{"name": "Pijama"}`))
	w = httptest.NewRecorder()
	router.ServeHTTP(w, req)
	if w.Code != http.StatusCreated {
		t.Fatalf("add category expected 201, got %d", w.Code)
	}

	// Get all and verify structure
	req = httptest.NewRequest(http.MethodGet, "/api/custom-tags", nil)
	w = httptest.NewRecorder()
	router.ServeHTTP(w, req)

	if w.Code != http.StatusOK {
		t.Fatalf("expected 200, got %d", w.Code)
	}

	var resp allTagsResponse
	if err := json.NewDecoder(w.Body).Decode(&resp); err != nil {
		t.Fatalf("failed to decode response: %v", err)
	}

	if len(resp.Colors) != 1 || resp.Colors[0].Name != "Mercan" || resp.Colors[0].Hex != "FF7F50" {
		t.Fatalf("unexpected colors: %+v", resp.Colors)
	}
	if len(resp.Patterns) != 1 || resp.Patterns[0] != "Batik" {
		t.Fatalf("unexpected patterns: %+v", resp.Patterns)
	}
	if len(resp.Categories) != 1 || resp.Categories[0] != "Pijama" {
		t.Fatalf("unexpected categories: %+v", resp.Categories)
	}
}
