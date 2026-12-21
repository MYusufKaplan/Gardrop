package handlers

import (
	"bytes"
	"database/sql"
	"encoding/json"
	"net/http"
	"net/http/httptest"
	"os"
	"path/filepath"
	"testing"

	"github.com/go-chi/chi/v5"
	_ "github.com/mattn/go-sqlite3"

	"gardrop-backend/internal/database"
)

func setupTestDB(t *testing.T) *sql.DB {
	t.Helper()
	db, err := sql.Open("sqlite3", ":memory:")
	if err != nil {
		t.Fatalf("failed to open test db: %v", err)
	}
	if err := database.RunMigrations(db); err != nil {
		t.Fatalf("failed to run migrations: %v", err)
	}
	return db
}

func setupClothingHandler(t *testing.T) (*ClothingHandler, *chi.Mux) {
	t.Helper()
	db := setupTestDB(t)
	uploadsDir := t.TempDir()

	h := &ClothingHandler{DB: db, UploadsDir: uploadsDir}
	r := chi.NewRouter()
	r.Get("/api/clothing", h.List)
	r.Get("/api/clothing/{uid}", h.GetByUID)
	r.Post("/api/clothing", h.Create)
	r.Put("/api/clothing/{uid}", h.Update)
	r.Delete("/api/clothing/{uid}", h.Delete)

	return h, r
}

func TestClothingList_Empty(t *testing.T) {
	_, router := setupClothingHandler(t)

	req := httptest.NewRequest(http.MethodGet, "/api/clothing", nil)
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

func TestClothingCreate_Success(t *testing.T) {
	_, router := setupClothingHandler(t)

	body := `{
		"uid": "test-uid-001",
		"name": "Black Sweater",
		"imagePath": "img001.jpg",
		"category": "Tops",
		"colors": "Black:000000",
		"pattern": "Solid",
		"season": "Winter",
		"occasion": "Casual",
		"isFavorite": 0,
		"isArchived": 0,
		"timesWorn": 0,
		"createdAt": "2024-01-01T00:00:00.000",
		"updatedAt": "2024-01-01T00:00:00.000"
	}`

	req := httptest.NewRequest(http.MethodPost, "/api/clothing", bytes.NewBufferString(body))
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
}

func TestClothingCreate_MissingFields(t *testing.T) {
	_, router := setupClothingHandler(t)

	body := `{"uid": "test-uid-002", "name": ""}`
	req := httptest.NewRequest(http.MethodPost, "/api/clothing", bytes.NewBufferString(body))
	req.Header.Set("Content-Type", "application/json")
	w := httptest.NewRecorder()
	router.ServeHTTP(w, req)

	if w.Code != http.StatusBadRequest {
		t.Fatalf("expected 400, got %d: %s", w.Code, w.Body.String())
	}
}

func TestClothingCreate_DuplicateUID(t *testing.T) {
	_, router := setupClothingHandler(t)

	body := `{
		"uid": "dup-uid",
		"name": "Item",
		"imagePath": "img.jpg",
		"category": "Tops",
		"createdAt": "2024-01-01T00:00:00.000",
		"updatedAt": "2024-01-01T00:00:00.000"
	}`

	req := httptest.NewRequest(http.MethodPost, "/api/clothing", bytes.NewBufferString(body))
	w := httptest.NewRecorder()
	router.ServeHTTP(w, req)
	if w.Code != http.StatusCreated {
		t.Fatalf("first create expected 201, got %d", w.Code)
	}

	// Try to create again with same UID
	req = httptest.NewRequest(http.MethodPost, "/api/clothing", bytes.NewBufferString(body))
	w = httptest.NewRecorder()
	router.ServeHTTP(w, req)
	if w.Code != http.StatusConflict {
		t.Fatalf("expected 409, got %d: %s", w.Code, w.Body.String())
	}
}

func TestClothingGetByUID_Found(t *testing.T) {
	_, router := setupClothingHandler(t)

	body := `{
		"uid": "get-uid-001",
		"name": "Test Item",
		"imagePath": "img.jpg",
		"category": "Bottoms",
		"createdAt": "2024-01-01T00:00:00.000",
		"updatedAt": "2024-01-01T00:00:00.000"
	}`
	req := httptest.NewRequest(http.MethodPost, "/api/clothing", bytes.NewBufferString(body))
	w := httptest.NewRecorder()
	router.ServeHTTP(w, req)

	req = httptest.NewRequest(http.MethodGet, "/api/clothing/get-uid-001", nil)
	w = httptest.NewRecorder()
	router.ServeHTTP(w, req)

	if w.Code != http.StatusOK {
		t.Fatalf("expected 200, got %d: %s", w.Code, w.Body.String())
	}

	var item map[string]interface{}
	json.NewDecoder(w.Body).Decode(&item)
	if item["uid"] != "get-uid-001" {
		t.Fatalf("expected uid 'get-uid-001', got %v", item["uid"])
	}
}

func TestClothingGetByUID_NotFound(t *testing.T) {
	_, router := setupClothingHandler(t)

	req := httptest.NewRequest(http.MethodGet, "/api/clothing/nonexistent", nil)
	w := httptest.NewRecorder()
	router.ServeHTTP(w, req)

	if w.Code != http.StatusNotFound {
		t.Fatalf("expected 404, got %d", w.Code)
	}
}

func TestClothingUpdate_Success(t *testing.T) {
	_, router := setupClothingHandler(t)

	body := `{
		"uid": "update-uid",
		"name": "Original",
		"imagePath": "img.jpg",
		"category": "Tops",
		"createdAt": "2024-01-01T00:00:00.000",
		"updatedAt": "2024-01-01T00:00:00.000"
	}`
	req := httptest.NewRequest(http.MethodPost, "/api/clothing", bytes.NewBufferString(body))
	w := httptest.NewRecorder()
	router.ServeHTTP(w, req)

	updateBody := `{
		"uid": "update-uid",
		"name": "Updated",
		"imagePath": "img.jpg",
		"category": "Bottoms",
		"createdAt": "2024-01-01T00:00:00.000",
		"updatedAt": "2024-01-02T00:00:00.000"
	}`
	req = httptest.NewRequest(http.MethodPut, "/api/clothing/update-uid", bytes.NewBufferString(updateBody))
	w = httptest.NewRecorder()
	router.ServeHTTP(w, req)

	if w.Code != http.StatusOK {
		t.Fatalf("expected 200, got %d: %s", w.Code, w.Body.String())
	}

	var item map[string]interface{}
	json.NewDecoder(w.Body).Decode(&item)
	if item["name"] != "Updated" {
		t.Fatalf("expected name 'Updated', got %v", item["name"])
	}
}

func TestClothingUpdate_NotFound(t *testing.T) {
	_, router := setupClothingHandler(t)

	body := `{
		"uid": "no-exist",
		"name": "Item",
		"imagePath": "img.jpg",
		"category": "Tops",
		"createdAt": "2024-01-01T00:00:00.000",
		"updatedAt": "2024-01-01T00:00:00.000"
	}`
	req := httptest.NewRequest(http.MethodPut, "/api/clothing/no-exist", bytes.NewBufferString(body))
	w := httptest.NewRecorder()
	router.ServeHTTP(w, req)

	if w.Code != http.StatusNotFound {
		t.Fatalf("expected 404, got %d: %s", w.Code, w.Body.String())
	}
}

func TestClothingDelete_Success(t *testing.T) {
	h, router := setupClothingHandler(t)

	// Create a fake image file
	imgPath := filepath.Join(h.UploadsDir, "delete-test.jpg")
	os.WriteFile(imgPath, []byte("fake image"), 0644)

	body := `{
		"uid": "delete-uid",
		"name": "To Delete",
		"imagePath": "delete-test.jpg",
		"category": "Tops",
		"createdAt": "2024-01-01T00:00:00.000",
		"updatedAt": "2024-01-01T00:00:00.000"
	}`
	req := httptest.NewRequest(http.MethodPost, "/api/clothing", bytes.NewBufferString(body))
	w := httptest.NewRecorder()
	router.ServeHTTP(w, req)

	req = httptest.NewRequest(http.MethodDelete, "/api/clothing/delete-uid", nil)
	w = httptest.NewRecorder()
	router.ServeHTTP(w, req)

	if w.Code != http.StatusNoContent {
		t.Fatalf("expected 204, got %d: %s", w.Code, w.Body.String())
	}

	// Verify image file was removed
	if _, err := os.Stat(imgPath); !os.IsNotExist(err) {
		t.Fatal("expected image file to be deleted")
	}

	// Verify item is gone
	req = httptest.NewRequest(http.MethodGet, "/api/clothing/delete-uid", nil)
	w = httptest.NewRecorder()
	router.ServeHTTP(w, req)
	if w.Code != http.StatusNotFound {
		t.Fatalf("expected 404 after delete, got %d", w.Code)
	}
}

func TestClothingDelete_NotFound(t *testing.T) {
	_, router := setupClothingHandler(t)

	req := httptest.NewRequest(http.MethodDelete, "/api/clothing/nonexistent", nil)
	w := httptest.NewRecorder()
	router.ServeHTTP(w, req)

	if w.Code != http.StatusNotFound {
		t.Fatalf("expected 404, got %d", w.Code)
	}
}

func TestClothingCreate_InvalidJSON(t *testing.T) {
	_, router := setupClothingHandler(t)

	req := httptest.NewRequest(http.MethodPost, "/api/clothing", bytes.NewBufferString("not json"))
	w := httptest.NewRecorder()
	router.ServeHTTP(w, req)

	if w.Code != http.StatusBadRequest {
		t.Fatalf("expected 400, got %d", w.Code)
	}
}
