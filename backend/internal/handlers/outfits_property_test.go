package handlers

import (
	"bytes"
	"encoding/json"
	"fmt"
	"math/rand"
	"net/http"
	"net/http/httptest"
	"strings"
	"testing"
	"testing/quick"

	_ "github.com/mattn/go-sqlite3"

	"gardrop-backend/internal/models"
)

// randomOutfit generates a valid Outfit with non-empty uid and name,
// and random clothingItemUids as a comma-separated string.
func randomOutfit(rng *rand.Rand) models.Outfit {
	// Generate 1-5 random clothing item UIDs as comma-separated string
	numItems := rng.Intn(5) + 1
	uids := make([]string, numItems)
	for i := range uids {
		uids[i] = fmt.Sprintf("item-%s-%d", randomString(rng), rng.Int())
	}
	clothingItemUids := strings.Join(uids, ",")

	outfit := models.Outfit{
		UID:              fmt.Sprintf("outfit-%s-%d", randomString(rng), rng.Int()),
		Name:             randomString(rng),
		ClothingItemUids: clothingItemUids,
		Rating:           rng.Intn(6),
		IsFavorite:       rng.Intn(2),
		TimesWorn:        rng.Intn(100),
		CreatedAt:        "2024-01-01T00:00:00.000",
		UpdatedAt:        "2024-01-01T00:00:00.000",
	}

	// Optionally set nullable fields
	if rng.Intn(2) == 1 {
		occasion := randomString(rng)
		outfit.Occasion = &occasion
	}
	if rng.Intn(2) == 1 {
		season := randomString(rng)
		outfit.Season = &season
	}
	if rng.Intn(2) == 1 {
		notes := randomString(rng)
		outfit.Notes = &notes
	}

	return outfit
}

// TestProperty2_OutfitCRUDRoundTrip verifies that for any valid outfit JSON,
// POST then GET list includes the outfit with clothingItemUids preserved.
// **Validates: Requirements 2.1, 2.2, 2.7**
func TestProperty2_OutfitCRUDRoundTrip(t *testing.T) {
	router := setupOutfitHandler(t)

	f := func(seed int64) bool {
		rng := rand.New(rand.NewSource(seed))
		outfit := randomOutfit(rng)

		// POST the outfit
		body, _ := json.Marshal(outfit)
		req := httptest.NewRequest(http.MethodPost, "/api/outfits", bytes.NewBuffer(body))
		req.Header.Set("Content-Type", "application/json")
		w := httptest.NewRecorder()
		router.ServeHTTP(w, req)

		if w.Code != http.StatusCreated {
			t.Logf("POST failed with status %d: %s", w.Code, w.Body.String())
			return false
		}

		// GET /api/outfits (list all)
		req = httptest.NewRequest(http.MethodGet, "/api/outfits", nil)
		w = httptest.NewRecorder()
		router.ServeHTTP(w, req)

		if w.Code != http.StatusOK {
			t.Logf("GET list failed with status %d: %s", w.Code, w.Body.String())
			return false
		}

		var outfits []models.Outfit
		if err := json.NewDecoder(w.Body).Decode(&outfits); err != nil {
			t.Logf("failed to decode GET response: %v", err)
			return false
		}

		// Find the created outfit in the list
		var found *models.Outfit
		for i := range outfits {
			if outfits[i].UID == outfit.UID {
				found = &outfits[i]
				break
			}
		}

		if found == nil {
			t.Logf("outfit with UID %q not found in list", outfit.UID)
			return false
		}

		// Verify all fields are preserved
		if found.Name != outfit.Name {
			t.Logf("Name mismatch: got %q, want %q", found.Name, outfit.Name)
			return false
		}
		if found.ClothingItemUids != outfit.ClothingItemUids {
			t.Logf("ClothingItemUids mismatch: got %q, want %q", found.ClothingItemUids, outfit.ClothingItemUids)
			return false
		}
		if found.Rating != outfit.Rating {
			t.Logf("Rating mismatch: got %d, want %d", found.Rating, outfit.Rating)
			return false
		}
		if found.IsFavorite != outfit.IsFavorite {
			t.Logf("IsFavorite mismatch: got %d, want %d", found.IsFavorite, outfit.IsFavorite)
			return false
		}
		if found.TimesWorn != outfit.TimesWorn {
			t.Logf("TimesWorn mismatch: got %d, want %d", found.TimesWorn, outfit.TimesWorn)
			return false
		}
		if found.CreatedAt != outfit.CreatedAt {
			t.Logf("CreatedAt mismatch: got %q, want %q", found.CreatedAt, outfit.CreatedAt)
			return false
		}
		if found.UpdatedAt != outfit.UpdatedAt {
			t.Logf("UpdatedAt mismatch: got %q, want %q", found.UpdatedAt, outfit.UpdatedAt)
			return false
		}

		// Compare nullable fields
		if !stringPtrEqual(found.Occasion, outfit.Occasion) {
			t.Logf("Occasion mismatch: got %v, want %v", ptrStr(found.Occasion), ptrStr(outfit.Occasion))
			return false
		}
		if !stringPtrEqual(found.Season, outfit.Season) {
			t.Logf("Season mismatch: got %v, want %v", ptrStr(found.Season), ptrStr(outfit.Season))
			return false
		}
		if !stringPtrEqual(found.Notes, outfit.Notes) {
			t.Logf("Notes mismatch: got %v, want %v", ptrStr(found.Notes), ptrStr(outfit.Notes))
			return false
		}

		return true
	}

	cfg := &quick.Config{MaxCount: 50}
	if err := quick.Check(f, cfg); err != nil {
		t.Fatalf("Property 2 failed: %v", err)
	}
}

// stringPtrEqual compares two *string values for equality.
func stringPtrEqual(a, b *string) bool {
	if a == nil && b == nil {
		return true
	}
	if a == nil || b == nil {
		return false
	}
	return *a == *b
}

// ptrStr returns a string representation of a *string for logging.
func ptrStr(s *string) string {
	if s == nil {
		return "<nil>"
	}
	return *s
}
