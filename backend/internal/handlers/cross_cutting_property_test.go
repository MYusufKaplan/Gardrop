package handlers

import (
	"bytes"
	"encoding/json"
	"fmt"
	"math/rand"
	"net/http"
	"net/http/httptest"
	"testing"
	"testing/quick"

	"github.com/go-chi/chi/v5"
	_ "github.com/mattn/go-sqlite3"

	"gardrop-backend/internal/middleware"
	"gardrop-backend/internal/models"
)

// setupAllHandlers creates a router with clothing, outfit, and calendar handlers for cross-cutting tests.
func setupAllHandlers(t *testing.T) *chi.Mux {
	t.Helper()
	db := setupTestDB(t)
	uploadsDir := t.TempDir()

	clothingH := &ClothingHandler{DB: db, UploadsDir: uploadsDir}
	outfitH := &OutfitHandler{DB: db}
	calendarH := &CalendarHandler{DB: db}

	r := chi.NewRouter()
	r.Get("/api/clothing", clothingH.List)
	r.Get("/api/clothing/{uid}", clothingH.GetByUID)
	r.Post("/api/clothing", clothingH.Create)
	r.Put("/api/clothing/{uid}", clothingH.Update)
	r.Delete("/api/clothing/{uid}", clothingH.Delete)

	r.Get("/api/outfits", outfitH.List)
	r.Post("/api/outfits", outfitH.Create)
	r.Put("/api/outfits/{uid}", outfitH.Update)
	r.Delete("/api/outfits/{uid}", outfitH.Delete)

	r.Get("/api/calendar", calendarH.List)
	r.Post("/api/calendar", calendarH.Create)
	r.Delete("/api/calendar/{uid}", calendarH.Delete)

	return r
}

// setupAllHandlersWithCORS creates a router with CORS middleware applied.
func setupAllHandlersWithCORS(t *testing.T) http.Handler {
	t.Helper()
	db := setupTestDB(t)
	uploadsDir := t.TempDir()

	clothingH := &ClothingHandler{DB: db, UploadsDir: uploadsDir}
	outfitH := &OutfitHandler{DB: db}
	calendarH := &CalendarHandler{DB: db}
	tagsH := &CustomTagsHandler{DB: db}

	r := chi.NewRouter()
	r.Use(middleware.CORS)

	r.Get("/api/clothing", clothingH.List)
	r.Get("/api/clothing/{uid}", clothingH.GetByUID)
	r.Post("/api/clothing", clothingH.Create)
	r.Put("/api/clothing/{uid}", clothingH.Update)
	r.Delete("/api/clothing/{uid}", clothingH.Delete)

	r.Get("/api/outfits", outfitH.List)
	r.Post("/api/outfits", outfitH.Create)
	r.Put("/api/outfits/{uid}", outfitH.Update)
	r.Delete("/api/outfits/{uid}", outfitH.Delete)

	r.Get("/api/calendar", calendarH.List)
	r.Post("/api/calendar", calendarH.Create)
	r.Delete("/api/calendar/{uid}", calendarH.Delete)

	r.Get("/api/custom-tags", tagsH.GetAll)
	r.Post("/api/custom-tags/colors", tagsH.AddColor)
	r.Post("/api/custom-tags/patterns", tagsH.AddPattern)
	r.Post("/api/custom-tags/categories", tagsH.AddCategory)

	return r
}

// TestProperty5_DeleteRemovesEntity verifies that for any entity (clothing item, outfit,
// or calendar entry) that exists, DELETE then GET returns 404 and entity is absent from list.
// **Validates: Requirements 1.8, 2.5, 3.4**
func TestProperty5_DeleteRemovesEntity(t *testing.T) {
	router := setupAllHandlers(t)

	f := func(seed int64) bool {
		rng := rand.New(rand.NewSource(seed))
		entityType := rng.Intn(3) // 0=clothing, 1=outfit, 2=calendar

		switch entityType {
		case 0:
			// Clothing item
			item := randomClothingItem(rng)
			body, _ := json.Marshal(item)

			req := httptest.NewRequest(http.MethodPost, "/api/clothing", bytes.NewBuffer(body))
			req.Header.Set("Content-Type", "application/json")
			w := httptest.NewRecorder()
			router.ServeHTTP(w, req)
			if w.Code != http.StatusCreated {
				t.Logf("POST clothing failed: %d %s", w.Code, w.Body.String())
				return false
			}

			// DELETE
			req = httptest.NewRequest(http.MethodDelete, "/api/clothing/"+item.UID, nil)
			w = httptest.NewRecorder()
			router.ServeHTTP(w, req)
			if w.Code != http.StatusNoContent {
				t.Logf("DELETE clothing failed: %d", w.Code)
				return false
			}

			// GET should return 404
			req = httptest.NewRequest(http.MethodGet, "/api/clothing/"+item.UID, nil)
			w = httptest.NewRecorder()
			router.ServeHTTP(w, req)
			if w.Code != http.StatusNotFound {
				t.Logf("GET after DELETE expected 404, got %d", w.Code)
				return false
			}

			// List should not contain the item
			req = httptest.NewRequest(http.MethodGet, "/api/clothing", nil)
			w = httptest.NewRecorder()
			router.ServeHTTP(w, req)
			var items []models.ClothingItem
			json.NewDecoder(w.Body).Decode(&items)
			for _, i := range items {
				if i.UID == item.UID {
					t.Logf("deleted clothing item still in list")
					return false
				}
			}

		case 1:
			// Outfit
			outfit := randomOutfit(rng)
			body, _ := json.Marshal(outfit)

			req := httptest.NewRequest(http.MethodPost, "/api/outfits", bytes.NewBuffer(body))
			req.Header.Set("Content-Type", "application/json")
			w := httptest.NewRecorder()
			router.ServeHTTP(w, req)
			if w.Code != http.StatusCreated {
				t.Logf("POST outfit failed: %d %s", w.Code, w.Body.String())
				return false
			}

			// DELETE
			req = httptest.NewRequest(http.MethodDelete, "/api/outfits/"+outfit.UID, nil)
			w = httptest.NewRecorder()
			router.ServeHTTP(w, req)
			if w.Code != http.StatusNoContent {
				t.Logf("DELETE outfit failed: %d", w.Code)
				return false
			}

			// List should not contain the outfit
			req = httptest.NewRequest(http.MethodGet, "/api/outfits", nil)
			w = httptest.NewRecorder()
			router.ServeHTTP(w, req)
			var outfits []models.Outfit
			json.NewDecoder(w.Body).Decode(&outfits)
			for _, o := range outfits {
				if o.UID == outfit.UID {
					t.Logf("deleted outfit still in list")
					return false
				}
			}

		case 2:
			// Calendar entry
			entry := randomCalendarEntry(rng)
			body, _ := json.Marshal(entry)

			req := httptest.NewRequest(http.MethodPost, "/api/calendar", bytes.NewBuffer(body))
			req.Header.Set("Content-Type", "application/json")
			w := httptest.NewRecorder()
			router.ServeHTTP(w, req)
			if w.Code != http.StatusCreated {
				t.Logf("POST calendar failed: %d %s", w.Code, w.Body.String())
				return false
			}

			// DELETE
			req = httptest.NewRequest(http.MethodDelete, "/api/calendar/"+entry.UID, nil)
			w = httptest.NewRecorder()
			router.ServeHTTP(w, req)
			if w.Code != http.StatusNoContent {
				t.Logf("DELETE calendar failed: %d", w.Code)
				return false
			}

			// List should not contain the entry
			req = httptest.NewRequest(http.MethodGet, "/api/calendar", nil)
			w = httptest.NewRecorder()
			router.ServeHTTP(w, req)
			var entries []models.CalendarEntry
			json.NewDecoder(w.Body).Decode(&entries)
			for _, e := range entries {
				if e.UID == entry.UID {
					t.Logf("deleted calendar entry still in list")
					return false
				}
			}
		}

		return true
	}

	cfg := &quick.Config{MaxCount: 30}
	if err := quick.Check(f, cfg); err != nil {
		t.Fatalf("Property 5 failed: %v", err)
	}
}

// TestProperty6_NonExistentUIDReturns404 verifies that for any UUID not in the database,
// GET/PUT/DELETE return 404.
// **Validates: Requirements 1.3, 1.9, 2.6, 3.5, 10.2**
func TestProperty6_NonExistentUIDReturns404(t *testing.T) {
	router := setupAllHandlers(t)

	f := func(seed int64) bool {
		rng := rand.New(rand.NewSource(seed))
		// Generate a random UID that won't exist in the database
		uid := fmt.Sprintf("nonexistent-%s-%d", randomString(rng), rng.Int())

		// Clothing GET
		req := httptest.NewRequest(http.MethodGet, "/api/clothing/"+uid, nil)
		w := httptest.NewRecorder()
		router.ServeHTTP(w, req)
		if w.Code != http.StatusNotFound {
			t.Logf("GET /api/clothing/%s expected 404, got %d", uid, w.Code)
			return false
		}

		// Clothing PUT
		updateBody, _ := json.Marshal(models.ClothingItem{
			UID:       uid,
			Name:      "test",
			ImagePath: "test.jpg",
			Category:  "Tops",
			CreatedAt: "2024-01-01T00:00:00.000",
			UpdatedAt: "2024-01-01T00:00:00.000",
		})
		req = httptest.NewRequest(http.MethodPut, "/api/clothing/"+uid, bytes.NewBuffer(updateBody))
		req.Header.Set("Content-Type", "application/json")
		w = httptest.NewRecorder()
		router.ServeHTTP(w, req)
		if w.Code != http.StatusNotFound {
			t.Logf("PUT /api/clothing/%s expected 404, got %d", uid, w.Code)
			return false
		}

		// Clothing DELETE
		req = httptest.NewRequest(http.MethodDelete, "/api/clothing/"+uid, nil)
		w = httptest.NewRecorder()
		router.ServeHTTP(w, req)
		if w.Code != http.StatusNotFound {
			t.Logf("DELETE /api/clothing/%s expected 404, got %d", uid, w.Code)
			return false
		}

		// Outfit PUT
		outfitBody, _ := json.Marshal(models.Outfit{
			UID:       uid,
			Name:      "test",
			CreatedAt: "2024-01-01T00:00:00.000",
			UpdatedAt: "2024-01-01T00:00:00.000",
		})
		req = httptest.NewRequest(http.MethodPut, "/api/outfits/"+uid, bytes.NewBuffer(outfitBody))
		req.Header.Set("Content-Type", "application/json")
		w = httptest.NewRecorder()
		router.ServeHTTP(w, req)
		if w.Code != http.StatusNotFound {
			t.Logf("PUT /api/outfits/%s expected 404, got %d", uid, w.Code)
			return false
		}

		// Outfit DELETE
		req = httptest.NewRequest(http.MethodDelete, "/api/outfits/"+uid, nil)
		w = httptest.NewRecorder()
		router.ServeHTTP(w, req)
		if w.Code != http.StatusNotFound {
			t.Logf("DELETE /api/outfits/%s expected 404, got %d", uid, w.Code)
			return false
		}

		// Calendar DELETE
		req = httptest.NewRequest(http.MethodDelete, "/api/calendar/"+uid, nil)
		w = httptest.NewRecorder()
		router.ServeHTTP(w, req)
		if w.Code != http.StatusNotFound {
			t.Logf("DELETE /api/calendar/%s expected 404, got %d", uid, w.Code)
			return false
		}

		return true
	}

	cfg := &quick.Config{MaxCount: 20}
	if err := quick.Check(f, cfg); err != nil {
		t.Fatalf("Property 6 failed: %v", err)
	}
}

// TestProperty7_DuplicateUIDReturns409 verifies that for any existing entity,
// POST with same UID returns 409.
// **Validates: Requirements 1.5, 2.3, 3.3, 4.8, 10.3**
func TestProperty7_DuplicateUIDReturns409(t *testing.T) {
	router := setupAllHandlers(t)
	tagsRouter := setupCustomTagsHandler(t)

	f := func(seed int64) bool {
		rng := rand.New(rand.NewSource(seed))
		entityType := rng.Intn(4) // 0=clothing, 1=outfit, 2=calendar, 3=custom tag

		switch entityType {
		case 0:
			// Clothing item
			item := randomClothingItem(rng)
			body, _ := json.Marshal(item)

			req := httptest.NewRequest(http.MethodPost, "/api/clothing", bytes.NewBuffer(body))
			req.Header.Set("Content-Type", "application/json")
			w := httptest.NewRecorder()
			router.ServeHTTP(w, req)
			if w.Code != http.StatusCreated {
				t.Logf("first POST clothing failed: %d %s", w.Code, w.Body.String())
				return false
			}

			// POST again with same UID
			req = httptest.NewRequest(http.MethodPost, "/api/clothing", bytes.NewBuffer(body))
			req.Header.Set("Content-Type", "application/json")
			w = httptest.NewRecorder()
			router.ServeHTTP(w, req)
			if w.Code != http.StatusConflict {
				t.Logf("duplicate POST clothing expected 409, got %d", w.Code)
				return false
			}

		case 1:
			// Outfit
			outfit := randomOutfit(rng)
			body, _ := json.Marshal(outfit)

			req := httptest.NewRequest(http.MethodPost, "/api/outfits", bytes.NewBuffer(body))
			req.Header.Set("Content-Type", "application/json")
			w := httptest.NewRecorder()
			router.ServeHTTP(w, req)
			if w.Code != http.StatusCreated {
				t.Logf("first POST outfit failed: %d %s", w.Code, w.Body.String())
				return false
			}

			// POST again with same UID
			req = httptest.NewRequest(http.MethodPost, "/api/outfits", bytes.NewBuffer(body))
			req.Header.Set("Content-Type", "application/json")
			w = httptest.NewRecorder()
			router.ServeHTTP(w, req)
			if w.Code != http.StatusConflict {
				t.Logf("duplicate POST outfit expected 409, got %d", w.Code)
				return false
			}

		case 2:
			// Calendar entry
			entry := randomCalendarEntry(rng)
			body, _ := json.Marshal(entry)

			req := httptest.NewRequest(http.MethodPost, "/api/calendar", bytes.NewBuffer(body))
			req.Header.Set("Content-Type", "application/json")
			w := httptest.NewRecorder()
			router.ServeHTTP(w, req)
			if w.Code != http.StatusCreated {
				t.Logf("first POST calendar failed: %d %s", w.Code, w.Body.String())
				return false
			}

			// POST again with same UID
			req = httptest.NewRequest(http.MethodPost, "/api/calendar", bytes.NewBuffer(body))
			req.Header.Set("Content-Type", "application/json")
			w = httptest.NewRecorder()
			router.ServeHTTP(w, req)
			if w.Code != http.StatusConflict {
				t.Logf("duplicate POST calendar expected 409, got %d", w.Code)
				return false
			}

		case 3:
			// Custom tag (color)
			colorName := randomString(rng)
			colorBody, _ := json.Marshal(colorRequest{Name: colorName, Hex: "FF0000"})

			req := httptest.NewRequest(http.MethodPost, "/api/custom-tags/colors", bytes.NewBuffer(colorBody))
			req.Header.Set("Content-Type", "application/json")
			w := httptest.NewRecorder()
			tagsRouter.ServeHTTP(w, req)
			if w.Code != http.StatusCreated {
				t.Logf("first POST color failed: %d %s", w.Code, w.Body.String())
				return false
			}

			// POST again with same name
			req = httptest.NewRequest(http.MethodPost, "/api/custom-tags/colors", bytes.NewBuffer(colorBody))
			req.Header.Set("Content-Type", "application/json")
			w = httptest.NewRecorder()
			tagsRouter.ServeHTTP(w, req)
			if w.Code != http.StatusConflict {
				t.Logf("duplicate POST color expected 409, got %d", w.Code)
				return false
			}
		}

		return true
	}

	cfg := &quick.Config{MaxCount: 30}
	if err := quick.Check(f, cfg); err != nil {
		t.Fatalf("Property 7 failed: %v", err)
	}
}

// TestProperty11_CORSHeadersPresentOnAllResponses verifies that for any request to any endpoint,
// response includes all CORS headers.
// **Validates: Requirements 9.1, 9.2, 9.3, 9.4**
func TestProperty11_CORSHeadersPresentOnAllResponses(t *testing.T) {
	handler := setupAllHandlersWithCORS(t)

	type endpoint struct {
		method string
		path   string
		body   string
	}

	endpoints := []endpoint{
		{http.MethodGet, "/api/clothing", ""},
		{http.MethodGet, "/api/clothing/some-uid", ""},
		{http.MethodPost, "/api/clothing", `{"uid":"cors-test","name":"x","imagePath":"x.jpg","category":"Tops","createdAt":"2024-01-01T00:00:00.000","updatedAt":"2024-01-01T00:00:00.000"}`},
		{http.MethodPut, "/api/clothing/some-uid", `{"uid":"some-uid","name":"x","imagePath":"x.jpg","category":"Tops","createdAt":"2024-01-01T00:00:00.000","updatedAt":"2024-01-01T00:00:00.000"}`},
		{http.MethodDelete, "/api/clothing/some-uid", ""},
		{http.MethodGet, "/api/outfits", ""},
		{http.MethodPost, "/api/outfits", `{"uid":"cors-outfit","name":"x","createdAt":"2024-01-01T00:00:00.000","updatedAt":"2024-01-01T00:00:00.000"}`},
		{http.MethodDelete, "/api/outfits/some-uid", ""},
		{http.MethodGet, "/api/calendar", ""},
		{http.MethodPost, "/api/calendar", `{"uid":"cors-cal","date":"2024-01-01","outfitUid":"o1","createdAt":"2024-01-01T00:00:00.000"}`},
		{http.MethodDelete, "/api/calendar/some-uid", ""},
		{http.MethodGet, "/api/custom-tags", ""},
		{http.MethodOptions, "/api/clothing", ""},
		{http.MethodOptions, "/api/outfits", ""},
		{http.MethodOptions, "/api/calendar", ""},
	}

	f := func(seed int64) bool {
		rng := rand.New(rand.NewSource(seed))
		ep := endpoints[rng.Intn(len(endpoints))]

		var req *http.Request
		if ep.body != "" {
			req = httptest.NewRequest(ep.method, ep.path, bytes.NewBufferString(ep.body))
			req.Header.Set("Content-Type", "application/json")
		} else {
			req = httptest.NewRequest(ep.method, ep.path, nil)
		}

		w := httptest.NewRecorder()
		handler.ServeHTTP(w, req)

		// Check CORS headers are present
		origin := w.Header().Get("Access-Control-Allow-Origin")
		if origin != "*" {
			t.Logf("%s %s: Access-Control-Allow-Origin expected '*', got %q", ep.method, ep.path, origin)
			return false
		}

		methods := w.Header().Get("Access-Control-Allow-Methods")
		if methods != "GET, POST, PUT, DELETE, OPTIONS" {
			t.Logf("%s %s: Access-Control-Allow-Methods expected 'GET, POST, PUT, DELETE, OPTIONS', got %q", ep.method, ep.path, methods)
			return false
		}

		headers := w.Header().Get("Access-Control-Allow-Headers")
		if headers != "Content-Type" {
			t.Logf("%s %s: Access-Control-Allow-Headers expected 'Content-Type', got %q", ep.method, ep.path, headers)
			return false
		}

		// OPTIONS should return 204
		if ep.method == http.MethodOptions && w.Code != http.StatusNoContent {
			t.Logf("OPTIONS %s expected 204, got %d", ep.path, w.Code)
			return false
		}

		return true
	}

	cfg := &quick.Config{MaxCount: 30}
	if err := quick.Check(f, cfg); err != nil {
		t.Fatalf("Property 11 failed: %v", err)
	}
}

// TestProperty12_InvalidJSONReturns400 verifies that for any malformed JSON body,
// POST/PUT returns 400 with error field.
// **Validates: Requirements 10.1**
func TestProperty12_InvalidJSONReturns400(t *testing.T) {
	router := setupAllHandlers(t)

	// Various malformed JSON payloads (must be truly invalid JSON that causes decode errors)
	malformedBodies := []string{
		"not json at all",
		"{missing closing brace",
		`{"key": }`,
		`{key: "value"}`,
		`[unclosed`,
		`{"nested": {"broken": }}`,
		``,
		`{{{`,
		`{"uid": "x", "name": undefined}`,
	}

	type endpoint struct {
		method string
		path   string
	}

	endpoints := []endpoint{
		{http.MethodPost, "/api/clothing"},
		{http.MethodPut, "/api/clothing/some-uid"},
		{http.MethodPost, "/api/outfits"},
		{http.MethodPut, "/api/outfits/some-uid"},
		{http.MethodPost, "/api/calendar"},
	}

	f := func(seed int64) bool {
		rng := rand.New(rand.NewSource(seed))
		ep := endpoints[rng.Intn(len(endpoints))]
		malformed := malformedBodies[rng.Intn(len(malformedBodies))]

		req := httptest.NewRequest(ep.method, ep.path, bytes.NewBufferString(malformed))
		req.Header.Set("Content-Type", "application/json")
		w := httptest.NewRecorder()
		router.ServeHTTP(w, req)

		if w.Code != http.StatusBadRequest {
			t.Logf("%s %s with body %q: expected 400, got %d", ep.method, ep.path, malformed, w.Code)
			return false
		}

		// Verify error response contains "error" field
		var errResp map[string]string
		if err := json.NewDecoder(w.Body).Decode(&errResp); err != nil {
			t.Logf("%s %s: failed to decode error response: %v", ep.method, ep.path, err)
			return false
		}
		if _, ok := errResp["error"]; !ok {
			t.Logf("%s %s: error response missing 'error' field", ep.method, ep.path)
			return false
		}

		return true
	}

	cfg := &quick.Config{MaxCount: 30}
	if err := quick.Check(f, cfg); err != nil {
		t.Fatalf("Property 12 failed: %v", err)
	}
}

// TestProperty13_SQLInjectionResistance verifies that for any string with SQL metacharacters
// used as field values, the value is stored and returned literally.
// **Validates: Requirements 10.6**
func TestProperty13_SQLInjectionResistance(t *testing.T) {
	_, router := setupClothingHandler(t)

	// SQL injection payloads
	sqlPayloads := []string{
		"'; DROP TABLE clothing_items; --",
		`" OR 1=1`,
		"Robert'); DROP TABLE outfits;--",
		"1; DELETE FROM clothing_items WHERE 1=1;--",
		`' UNION SELECT * FROM sqlite_master --`,
		"'; INSERT INTO clothing_items VALUES(999,'hacked','','','','','','','',0,0,0,'','');--",
		`" OR ""="`,
		"1' OR '1'='1",
		"admin'--",
		`'; EXEC xp_cmdshell('dir'); --`,
	}

	f := func(seed int64) bool {
		rng := rand.New(rand.NewSource(seed))
		payload := sqlPayloads[rng.Intn(len(sqlPayloads))]

		// Use the SQL injection payload in the name field
		uid := fmt.Sprintf("sqli-%s-%d", randomString(rng), rng.Int())
		item := models.ClothingItem{
			UID:       uid,
			Name:      payload,
			ImagePath: payload + ".jpg",
			Category:  payload,
			Colors:    payload,
			Pattern:   payload,
			Season:    payload,
			Occasion:  payload,
			CreatedAt: "2024-01-01T00:00:00.000",
			UpdatedAt: "2024-01-01T00:00:00.000",
		}

		body, _ := json.Marshal(item)
		req := httptest.NewRequest(http.MethodPost, "/api/clothing", bytes.NewBuffer(body))
		req.Header.Set("Content-Type", "application/json")
		w := httptest.NewRecorder()
		router.ServeHTTP(w, req)

		if w.Code != http.StatusCreated {
			t.Logf("POST with SQL payload failed: %d %s", w.Code, w.Body.String())
			return false
		}

		// GET the item back and verify the payload is stored literally
		req = httptest.NewRequest(http.MethodGet, "/api/clothing/"+uid, nil)
		w = httptest.NewRecorder()
		router.ServeHTTP(w, req)

		if w.Code != http.StatusOK {
			t.Logf("GET after SQL payload POST failed: %d", w.Code)
			return false
		}

		var retrieved models.ClothingItem
		if err := json.NewDecoder(w.Body).Decode(&retrieved); err != nil {
			t.Logf("failed to decode response: %v", err)
			return false
		}

		// Verify the SQL metacharacters are stored literally
		if retrieved.Name != payload {
			t.Logf("Name mismatch: got %q, want %q", retrieved.Name, payload)
			return false
		}
		if retrieved.Category != payload {
			t.Logf("Category mismatch: got %q, want %q", retrieved.Category, payload)
			return false
		}
		if retrieved.Colors != payload {
			t.Logf("Colors mismatch: got %q, want %q", retrieved.Colors, payload)
			return false
		}
		if retrieved.Pattern != payload {
			t.Logf("Pattern mismatch: got %q, want %q", retrieved.Pattern, payload)
			return false
		}

		// Verify the table still exists and works (not dropped)
		req = httptest.NewRequest(http.MethodGet, "/api/clothing", nil)
		w = httptest.NewRecorder()
		router.ServeHTTP(w, req)
		if w.Code != http.StatusOK {
			t.Logf("GET list after SQL injection attempt failed: %d", w.Code)
			return false
		}

		return true
	}

	cfg := &quick.Config{MaxCount: 20}
	if err := quick.Check(f, cfg); err != nil {
		t.Fatalf("Property 13 failed: %v", err)
	}
}
