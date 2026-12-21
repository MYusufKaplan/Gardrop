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

// randomCalendarEntry generates a valid CalendarEntry with non-empty uid, date, outfitUid,
// and a random createdAt timestamp.
func randomCalendarEntry(rng *rand.Rand) models.CalendarEntry {
	// Generate a random date in YYYY-MM-DD format
	year := 2020 + rng.Intn(5)
	month := rng.Intn(12) + 1
	day := rng.Intn(28) + 1
	date := fmt.Sprintf("%04d-%02d-%02d", year, month, day)

	entry := models.CalendarEntry{
		UID:       fmt.Sprintf("cal-%s-%d", randomString(rng), rng.Int()),
		Date:      date,
		OutfitUid: fmt.Sprintf("outfit-%s-%d", randomString(rng), rng.Int()),
		CreatedAt: fmt.Sprintf("%04d-%02d-%02dT%02d:%02d:%02d.000", year, month, day, rng.Intn(24), rng.Intn(60), rng.Intn(60)),
	}

	// Optionally set notes
	if rng.Intn(2) == 1 {
		notes := randomString(rng)
		entry.Notes = &notes
	}

	return entry
}

// TestProperty3_CalendarEntryCRUDRoundTrip verifies that for any valid calendar entry JSON,
// POST then GET list includes the entry with all fields preserved.
// **Validates: Requirements 3.1, 3.2**
func TestProperty3_CalendarEntryCRUDRoundTrip(t *testing.T) {
	router := setupCalendarHandler(t)

	f := func(seed int64) bool {
		rng := rand.New(rand.NewSource(seed))
		entry := randomCalendarEntry(rng)

		// POST the entry
		body, _ := json.Marshal(entry)
		req := httptest.NewRequest(http.MethodPost, "/api/calendar", bytes.NewBuffer(body))
		req.Header.Set("Content-Type", "application/json")
		w := httptest.NewRecorder()
		router.ServeHTTP(w, req)

		if w.Code != http.StatusCreated {
			t.Logf("POST failed with status %d: %s", w.Code, w.Body.String())
			return false
		}

		// GET /api/calendar (list all)
		req = httptest.NewRequest(http.MethodGet, "/api/calendar", nil)
		w = httptest.NewRecorder()
		router.ServeHTTP(w, req)

		if w.Code != http.StatusOK {
			t.Logf("GET list failed with status %d: %s", w.Code, w.Body.String())
			return false
		}

		var entries []models.CalendarEntry
		if err := json.NewDecoder(w.Body).Decode(&entries); err != nil {
			t.Logf("failed to decode GET response: %v", err)
			return false
		}

		// Find the created entry in the list
		var found *models.CalendarEntry
		for i := range entries {
			if entries[i].UID == entry.UID {
				found = &entries[i]
				break
			}
		}

		if found == nil {
			t.Logf("calendar entry with UID %q not found in list", entry.UID)
			return false
		}

		// Verify all fields are preserved
		if found.Date != entry.Date {
			t.Logf("Date mismatch: got %q, want %q", found.Date, entry.Date)
			return false
		}
		if found.OutfitUid != entry.OutfitUid {
			t.Logf("OutfitUid mismatch: got %q, want %q", found.OutfitUid, entry.OutfitUid)
			return false
		}
		if found.CreatedAt != entry.CreatedAt {
			t.Logf("CreatedAt mismatch: got %q, want %q", found.CreatedAt, entry.CreatedAt)
			return false
		}
		if !stringPtrEqual(found.Notes, entry.Notes) {
			t.Logf("Notes mismatch: got %v, want %v", ptrStr(found.Notes), ptrStr(entry.Notes))
			return false
		}

		return true
	}

	cfg := &quick.Config{MaxCount: 50}
	if err := quick.Check(f, cfg); err != nil {
		t.Fatalf("Property 3 failed: %v", err)
	}
}
