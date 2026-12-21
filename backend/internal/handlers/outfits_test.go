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

func setupOutfitHandler(t *testing.T) *chi.Mux {
	t.Helper()
	db := setupTestDB(t)

	h := &OutfitHandler{DB: db}
	r := chi.NewRouter()
	r.Get("/api/outfits", h.List)
	r.Post("/api/outfits", h.Create)
	r.Put("/api/outfits/{uid}", h.Update)
	r.Delete("/api/outfits/{uid}", h.Delete)

	return r
}

func TestOutfitList_Empty(t *testing.T) {
	router := setupOutfitHandler(t)

	req := httptest.NewRequest(http.MethodGet, "/api/outfits", nil)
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

func TestOutfitCreate_Success(t *testing.T) {
	router := setupOutfitHandler(t)

	body := `{
		"uid": "outfit-uid-001",
		"name": "Summer Casual",
		"clothingItemUids": "item-1,item-2,item-3",
		"occasion": "Casual",
		"season": "Summer",
		"notes": "Great for beach days",
		"rating": 4,
		"isFavorite": 1,
		"timesWorn": 2,
		"createdAt": "2024-01-01T00:00:00.000",
		"updatedAt": "2024-01-01T00:00:00.000"
	}`

	req := httptest.NewRequest(http.MethodPost, "/api/outfits", bytes.NewBufferString(body))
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

	// Verify the outfit is in the list
	req = httptest.NewRequest(http.MethodGet, "/api/outfits", nil)
	w = httptest.NewRecorder()
	router.ServeHTTP(w, req)

	var items []map[string]interface{}
	json.NewDecoder(w.Body).Decode(&items)
	if len(items) != 1 {
		t.Fatalf("expected 1 item, got %d", len(items))
	}
	if items[0]["clothingItemUids"] != "item-1,item-2,item-3" {
		t.Fatalf("expected clothingItemUids 'item-1,item-2,item-3', got %v", items[0]["clothingItemUids"])
	}
}

func TestOutfitCreate_DuplicateUID(t *testing.T) {
	router := setupOutfitHandler(t)

	body := `{
		"uid": "dup-outfit-uid",
		"name": "Outfit A",
		"createdAt": "2024-01-01T00:00:00.000",
		"updatedAt": "2024-01-01T00:00:00.000"
	}`

	req := httptest.NewRequest(http.MethodPost, "/api/outfits", bytes.NewBufferString(body))
	w := httptest.NewRecorder()
	router.ServeHTTP(w, req)
	if w.Code != http.StatusCreated {
		t.Fatalf("first create expected 201, got %d", w.Code)
	}

	// Try to create again with same UID
	req = httptest.NewRequest(http.MethodPost, "/api/outfits", bytes.NewBufferString(body))
	w = httptest.NewRecorder()
	router.ServeHTTP(w, req)
	if w.Code != http.StatusConflict {
		t.Fatalf("expected 409, got %d: %s", w.Code, w.Body.String())
	}
}

func TestOutfitUpdate_Success(t *testing.T) {
	router := setupOutfitHandler(t)

	body := `{
		"uid": "update-outfit-uid",
		"name": "Original Outfit",
		"clothingItemUids": "item-1",
		"rating": 3,
		"createdAt": "2024-01-01T00:00:00.000",
		"updatedAt": "2024-01-01T00:00:00.000"
	}`
	req := httptest.NewRequest(http.MethodPost, "/api/outfits", bytes.NewBufferString(body))
	w := httptest.NewRecorder()
	router.ServeHTTP(w, req)
	if w.Code != http.StatusCreated {
		t.Fatalf("create expected 201, got %d", w.Code)
	}

	updateBody := `{
		"uid": "update-outfit-uid",
		"name": "Updated Outfit",
		"clothingItemUids": "item-1,item-2",
		"rating": 5,
		"createdAt": "2024-01-01T00:00:00.000",
		"updatedAt": "2024-01-02T00:00:00.000"
	}`
	req = httptest.NewRequest(http.MethodPut, "/api/outfits/update-outfit-uid", bytes.NewBufferString(updateBody))
	w = httptest.NewRecorder()
	router.ServeHTTP(w, req)

	if w.Code != http.StatusOK {
		t.Fatalf("expected 200, got %d: %s", w.Code, w.Body.String())
	}

	var item map[string]interface{}
	json.NewDecoder(w.Body).Decode(&item)
	if item["name"] != "Updated Outfit" {
		t.Fatalf("expected name 'Updated Outfit', got %v", item["name"])
	}
	if item["clothingItemUids"] != "item-1,item-2" {
		t.Fatalf("expected clothingItemUids 'item-1,item-2', got %v", item["clothingItemUids"])
	}
}

func TestOutfitUpdate_NotFound(t *testing.T) {
	router := setupOutfitHandler(t)

	body := `{
		"uid": "nonexistent-uid",
		"name": "Some Outfit",
		"createdAt": "2024-01-01T00:00:00.000",
		"updatedAt": "2024-01-01T00:00:00.000"
	}`
	req := httptest.NewRequest(http.MethodPut, "/api/outfits/nonexistent-uid", bytes.NewBufferString(body))
	w := httptest.NewRecorder()
	router.ServeHTTP(w, req)

	if w.Code != http.StatusNotFound {
		t.Fatalf("expected 404, got %d: %s", w.Code, w.Body.String())
	}
}

func TestOutfitDelete_Success(t *testing.T) {
	router := setupOutfitHandler(t)

	body := `{
		"uid": "delete-outfit-uid",
		"name": "To Delete",
		"createdAt": "2024-01-01T00:00:00.000",
		"updatedAt": "2024-01-01T00:00:00.000"
	}`
	req := httptest.NewRequest(http.MethodPost, "/api/outfits", bytes.NewBufferString(body))
	w := httptest.NewRecorder()
	router.ServeHTTP(w, req)
	if w.Code != http.StatusCreated {
		t.Fatalf("create expected 201, got %d", w.Code)
	}

	req = httptest.NewRequest(http.MethodDelete, "/api/outfits/delete-outfit-uid", nil)
	w = httptest.NewRecorder()
	router.ServeHTTP(w, req)

	if w.Code != http.StatusNoContent {
		t.Fatalf("expected 204, got %d: %s", w.Code, w.Body.String())
	}

	// Verify outfit is gone from list
	req = httptest.NewRequest(http.MethodGet, "/api/outfits", nil)
	w = httptest.NewRecorder()
	router.ServeHTTP(w, req)

	var items []map[string]interface{}
	json.NewDecoder(w.Body).Decode(&items)
	if len(items) != 0 {
		t.Fatalf("expected empty list after delete, got %d items", len(items))
	}
}

func TestOutfitDelete_NotFound(t *testing.T) {
	router := setupOutfitHandler(t)

	req := httptest.NewRequest(http.MethodDelete, "/api/outfits/nonexistent", nil)
	w := httptest.NewRecorder()
	router.ServeHTTP(w, req)

	if w.Code != http.StatusNotFound {
		t.Fatalf("expected 404, got %d", w.Code)
	}
}
