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

	_ "github.com/mattn/go-sqlite3"
)

// randomHexColor generates a random 6-character hex color string.
func randomHexColor(rng *rand.Rand) string {
	const hexChars = "0123456789ABCDEF"
	b := make([]byte, 6)
	for i := range b {
		b[i] = hexChars[rng.Intn(len(hexChars))]
	}
	return string(b)
}

// TestProperty4_CustomTagsRoundTrip verifies that for any valid custom tag
// (color with name/hex, pattern with name, or category with name), creating it
// via POST and then retrieving all tags via GET includes the created tag in the
// appropriate group.
// **Validates: Requirements 4.1, 4.2, 4.4, 4.6**
func TestProperty4_CustomTagsRoundTrip(t *testing.T) {
	router := setupCustomTagsHandler(t)

	f := func(seed int64) bool {
		rng := rand.New(rand.NewSource(seed))

		// Choose a random tag type: 0=color, 1=pattern, 2=category
		tagType := rng.Intn(3)

		// Generate a unique name to avoid collisions across iterations
		name := fmt.Sprintf("%s-%d", randomString(rng), rng.Int())

		switch tagType {
		case 0:
			// Test color round-trip
			hex := randomHexColor(rng)
			body, _ := json.Marshal(map[string]string{"name": name, "hex": hex})

			req := httptest.NewRequest(http.MethodPost, "/api/custom-tags/colors", bytes.NewBuffer(body))
			req.Header.Set("Content-Type", "application/json")
			w := httptest.NewRecorder()
			router.ServeHTTP(w, req)

			if w.Code != http.StatusCreated {
				t.Logf("POST color failed with status %d: %s", w.Code, w.Body.String())
				return false
			}

			// GET all tags and verify color appears
			req = httptest.NewRequest(http.MethodGet, "/api/custom-tags", nil)
			w = httptest.NewRecorder()
			router.ServeHTTP(w, req)

			if w.Code != http.StatusOK {
				t.Logf("GET custom-tags failed with status %d", w.Code)
				return false
			}

			var resp allTagsResponse
			if err := json.NewDecoder(w.Body).Decode(&resp); err != nil {
				t.Logf("failed to decode response: %v", err)
				return false
			}

			found := false
			for _, c := range resp.Colors {
				if c.Name == name && c.Hex == hex {
					found = true
					break
				}
			}
			if !found {
				t.Logf("color {name: %q, hex: %q} not found in colors array", name, hex)
				return false
			}

		case 1:
			// Test pattern round-trip
			body, _ := json.Marshal(map[string]string{"name": name})

			req := httptest.NewRequest(http.MethodPost, "/api/custom-tags/patterns", bytes.NewBuffer(body))
			req.Header.Set("Content-Type", "application/json")
			w := httptest.NewRecorder()
			router.ServeHTTP(w, req)

			if w.Code != http.StatusCreated {
				t.Logf("POST pattern failed with status %d: %s", w.Code, w.Body.String())
				return false
			}

			// GET all tags and verify pattern appears
			req = httptest.NewRequest(http.MethodGet, "/api/custom-tags", nil)
			w = httptest.NewRecorder()
			router.ServeHTTP(w, req)

			if w.Code != http.StatusOK {
				t.Logf("GET custom-tags failed with status %d", w.Code)
				return false
			}

			var resp allTagsResponse
			if err := json.NewDecoder(w.Body).Decode(&resp); err != nil {
				t.Logf("failed to decode response: %v", err)
				return false
			}

			found := false
			for _, p := range resp.Patterns {
				if p == name {
					found = true
					break
				}
			}
			if !found {
				t.Logf("pattern %q not found in patterns array", name)
				return false
			}

		case 2:
			// Test category round-trip
			body, _ := json.Marshal(map[string]string{"name": name})

			req := httptest.NewRequest(http.MethodPost, "/api/custom-tags/categories", bytes.NewBuffer(body))
			req.Header.Set("Content-Type", "application/json")
			w := httptest.NewRecorder()
			router.ServeHTTP(w, req)

			if w.Code != http.StatusCreated {
				t.Logf("POST category failed with status %d: %s", w.Code, w.Body.String())
				return false
			}

			// GET all tags and verify category appears
			req = httptest.NewRequest(http.MethodGet, "/api/custom-tags", nil)
			w = httptest.NewRecorder()
			router.ServeHTTP(w, req)

			if w.Code != http.StatusOK {
				t.Logf("GET custom-tags failed with status %d", w.Code)
				return false
			}

			var resp allTagsResponse
			if err := json.NewDecoder(w.Body).Decode(&resp); err != nil {
				t.Logf("failed to decode response: %v", err)
				return false
			}

			found := false
			for _, c := range resp.Categories {
				if c == name {
					found = true
					break
				}
			}
			if !found {
				t.Logf("category %q not found in categories array", name)
				return false
			}
		}

		return true
	}

	cfg := &quick.Config{MaxCount: 30}
	if err := quick.Check(f, cfg); err != nil {
		t.Fatalf("Property 4 failed: %v", err)
	}
}
