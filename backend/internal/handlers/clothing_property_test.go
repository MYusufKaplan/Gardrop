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

	"gardrop-backend/internal/models"
)

// randomString generates a random non-empty alphanumeric string of length 1-20.
func randomString(rng *rand.Rand) string {
	const charset = "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789"
	length := rng.Intn(20) + 1
	b := make([]byte, length)
	for i := range b {
		b[i] = charset[rng.Intn(len(charset))]
	}
	return string(b)
}

// randomClothingItem generates a valid ClothingItem with non-empty required fields.
func randomClothingItem(rng *rand.Rand) models.ClothingItem {
	return models.ClothingItem{
		UID:        fmt.Sprintf("uid-%s-%d", randomString(rng), rng.Int()),
		Name:       randomString(rng),
		ImagePath:  randomString(rng) + ".jpg",
		Category:   randomString(rng),
		Colors:     randomString(rng) + ":FF0000",
		Pattern:    randomString(rng),
		Season:     randomString(rng),
		Occasion:   randomString(rng),
		IsFavorite: rng.Intn(2),
		IsArchived: rng.Intn(2),
		TimesWorn:  rng.Intn(100),
		CreatedAt:  "2024-01-01T00:00:00.000",
		UpdatedAt:  "2024-01-01T00:00:00.000",
	}
}

// TestProperty1_ClothingCRUDRoundTrip verifies that for any valid clothing item,
// POST then GET returns equivalent data.
// **Validates: Requirements 1.2, 1.4, 6.1, 6.2, 6.3, 6.4, 6.5, 6.6**
func TestProperty1_ClothingCRUDRoundTrip(t *testing.T) {
	_, router := setupClothingHandler(t)

	f := func(seed int64) bool {
		rng := rand.New(rand.NewSource(seed))
		item := randomClothingItem(rng)

		// POST the item
		body, _ := json.Marshal(item)
		req := httptest.NewRequest(http.MethodPost, "/api/clothing", bytes.NewBuffer(body))
		req.Header.Set("Content-Type", "application/json")
		w := httptest.NewRecorder()
		router.ServeHTTP(w, req)

		if w.Code != http.StatusCreated {
			t.Logf("POST failed with status %d: %s", w.Code, w.Body.String())
			return false
		}

		// GET the item by UID
		req = httptest.NewRequest(http.MethodGet, "/api/clothing/"+item.UID, nil)
		w = httptest.NewRecorder()
		router.ServeHTTP(w, req)

		if w.Code != http.StatusOK {
			t.Logf("GET failed with status %d: %s", w.Code, w.Body.String())
			return false
		}

		var retrieved models.ClothingItem
		if err := json.NewDecoder(w.Body).Decode(&retrieved); err != nil {
			t.Logf("failed to decode GET response: %v", err)
			return false
		}

		// Compare all fields except ID (auto-generated)
		if retrieved.UID != item.UID {
			t.Logf("UID mismatch: got %q, want %q", retrieved.UID, item.UID)
			return false
		}
		if retrieved.Name != item.Name {
			t.Logf("Name mismatch: got %q, want %q", retrieved.Name, item.Name)
			return false
		}
		if retrieved.ImagePath != item.ImagePath {
			t.Logf("ImagePath mismatch: got %q, want %q", retrieved.ImagePath, item.ImagePath)
			return false
		}
		if retrieved.Category != item.Category {
			t.Logf("Category mismatch: got %q, want %q", retrieved.Category, item.Category)
			return false
		}
		if retrieved.Colors != item.Colors {
			t.Logf("Colors mismatch: got %q, want %q", retrieved.Colors, item.Colors)
			return false
		}
		if retrieved.Pattern != item.Pattern {
			t.Logf("Pattern mismatch: got %q, want %q", retrieved.Pattern, item.Pattern)
			return false
		}
		if retrieved.Season != item.Season {
			t.Logf("Season mismatch: got %q, want %q", retrieved.Season, item.Season)
			return false
		}
		if retrieved.Occasion != item.Occasion {
			t.Logf("Occasion mismatch: got %q, want %q", retrieved.Occasion, item.Occasion)
			return false
		}
		if retrieved.IsFavorite != item.IsFavorite {
			t.Logf("IsFavorite mismatch: got %d, want %d", retrieved.IsFavorite, item.IsFavorite)
			return false
		}
		if retrieved.IsArchived != item.IsArchived {
			t.Logf("IsArchived mismatch: got %d, want %d", retrieved.IsArchived, item.IsArchived)
			return false
		}
		if retrieved.TimesWorn != item.TimesWorn {
			t.Logf("TimesWorn mismatch: got %d, want %d", retrieved.TimesWorn, item.TimesWorn)
			return false
		}
		if retrieved.CreatedAt != item.CreatedAt {
			t.Logf("CreatedAt mismatch: got %q, want %q", retrieved.CreatedAt, item.CreatedAt)
			return false
		}
		if retrieved.UpdatedAt != item.UpdatedAt {
			t.Logf("UpdatedAt mismatch: got %q, want %q", retrieved.UpdatedAt, item.UpdatedAt)
			return false
		}

		return true
	}

	cfg := &quick.Config{MaxCount: 50}
	if err := quick.Check(f, cfg); err != nil {
		t.Fatalf("Property 1 failed: %v", err)
	}
}

// TestProperty8_MissingRequiredFieldsReturns400 verifies that for any request
// missing uid/name/category/imagePath, the handler returns 400.
// **Validates: Requirements 1.6, 11.1, 11.2, 11.3, 11.4**
func TestProperty8_MissingRequiredFieldsReturns400(t *testing.T) {
	// Test all combinations of missing required fields
	type missingFieldCase struct {
		name     string
		uid      string
		itemName string
		category string
		imgPath  string
	}

	_, router := setupClothingHandler(t)

	f := func(seed int64) bool {
		rng := rand.New(rand.NewSource(seed))

		// Generate random non-empty values for the fields we'll selectively empty
		validUID := fmt.Sprintf("uid-%s-%d", randomString(rng), rng.Int())
		validName := randomString(rng)
		validCategory := randomString(rng)
		validImagePath := randomString(rng) + ".jpg"

		// Generate all 15 combinations where at least one required field is empty
		cases := []missingFieldCase{
			{"missing uid", "", validName, validCategory, validImagePath},
			{"missing name", validUID + "1", "", validCategory, validImagePath},
			{"missing category", validUID + "2", validName, "", validImagePath},
			{"missing imagePath", validUID + "3", validName, validCategory, ""},
			{"missing uid+name", "", "", validCategory, validImagePath},
			{"missing uid+category", "", validName, "", validImagePath},
			{"missing uid+imagePath", "", validName, validCategory, ""},
			{"missing name+category", validUID + "4", "", "", validImagePath},
			{"missing name+imagePath", validUID + "5", "", validCategory, ""},
			{"missing category+imagePath", validUID + "6", validName, "", ""},
			{"missing uid+name+category", "", "", "", validImagePath},
			{"missing uid+name+imagePath", "", "", validCategory, ""},
			{"missing uid+category+imagePath", "", validName, "", ""},
			{"missing name+category+imagePath", validUID + "7", "", "", ""},
			{"all missing", "", "", "", ""},
		}

		for _, tc := range cases {
			item := models.ClothingItem{
				UID:       tc.uid,
				Name:      tc.itemName,
				Category:  tc.category,
				ImagePath: tc.imgPath,
				CreatedAt: "2024-01-01T00:00:00.000",
				UpdatedAt: "2024-01-01T00:00:00.000",
			}

			body, _ := json.Marshal(item)
			req := httptest.NewRequest(http.MethodPost, "/api/clothing", bytes.NewBuffer(body))
			req.Header.Set("Content-Type", "application/json")
			w := httptest.NewRecorder()
			router.ServeHTTP(w, req)

			if w.Code != http.StatusBadRequest {
				t.Logf("case %q: expected 400, got %d (body: %s)", tc.name, w.Code, w.Body.String())
				return false
			}

			// Verify error response contains "error" field
			var errResp map[string]string
			if err := json.NewDecoder(w.Body).Decode(&errResp); err != nil {
				t.Logf("case %q: failed to decode error response: %v", tc.name, err)
				return false
			}
			if _, ok := errResp["error"]; !ok {
				t.Logf("case %q: error response missing 'error' field", tc.name)
				return false
			}
		}

		return true
	}

	cfg := &quick.Config{MaxCount: 20}
	if err := quick.Check(f, cfg); err != nil {
		t.Fatalf("Property 8 failed: %v", err)
	}
}
