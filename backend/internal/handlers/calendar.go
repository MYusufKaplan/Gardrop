package handlers

import (
	"database/sql"
	"encoding/json"
	"net/http"
	"strings"

	"github.com/go-chi/chi/v5"

	"gardrop-backend/internal/models"
)

// CalendarHandler handles CRUD operations for calendar entries.
type CalendarHandler struct {
	DB *sql.DB
}

// List returns all calendar entries as a JSON array with HTTP 200.
func (h *CalendarHandler) List(w http.ResponseWriter, r *http.Request) {
	rows, err := h.DB.Query(`SELECT id, uid, date, outfitUid, notes, createdAt FROM calendar_entries`)
	if err != nil {
		writeError(w, http.StatusInternalServerError, "internal server error")
		return
	}
	defer rows.Close()

	items := []models.CalendarEntry{}
	for rows.Next() {
		var entry models.CalendarEntry
		var notes sql.NullString

		err := rows.Scan(&entry.ID, &entry.UID, &entry.Date, &entry.OutfitUid, &notes, &entry.CreatedAt)
		if err != nil {
			writeError(w, http.StatusInternalServerError, "internal server error")
			return
		}

		if notes.Valid {
			entry.Notes = &notes.String
		}

		items = append(items, entry)
	}
	if err := rows.Err(); err != nil {
		writeError(w, http.StatusInternalServerError, "internal server error")
		return
	}

	writeJSON(w, http.StatusOK, items)
}

// Create inserts a new calendar entry. Returns 201 with {"id": N} on success,
// 400 on missing required fields, 409 on duplicate UID.
func (h *CalendarHandler) Create(w http.ResponseWriter, r *http.Request) {
	var entry models.CalendarEntry
	if err := json.NewDecoder(r.Body).Decode(&entry); err != nil {
		writeError(w, http.StatusBadRequest, "invalid JSON body")
		return
	}

	// Validate required fields
	if missing := validateCalendarRequired(entry); len(missing) > 0 {
		writeError(w, http.StatusBadRequest, "missing required fields: "+strings.Join(missing, ", "))
		return
	}

	result, err := h.DB.Exec(`INSERT INTO calendar_entries (uid, date, outfitUid, notes, createdAt)
		VALUES (?, ?, ?, ?, ?)`,
		entry.UID, entry.Date, entry.OutfitUid, entry.Notes, entry.CreatedAt)
	if err != nil {
		if isUniqueConstraintError(err) {
			writeError(w, http.StatusConflict, "item with this uid already exists")
			return
		}
		writeError(w, http.StatusInternalServerError, "internal server error")
		return
	}

	id, err := result.LastInsertId()
	if err != nil {
		writeError(w, http.StatusInternalServerError, "internal server error")
		return
	}

	writeJSON(w, http.StatusCreated, map[string]int64{"id": id})
}

// Delete removes a calendar entry by UID. Returns 204 on success, 404 if not found.
func (h *CalendarHandler) Delete(w http.ResponseWriter, r *http.Request) {
	uid := chi.URLParam(r, "uid")

	result, err := h.DB.Exec(`DELETE FROM calendar_entries WHERE uid = ?`, uid)
	if err != nil {
		writeError(w, http.StatusInternalServerError, "internal server error")
		return
	}

	rowsAffected, err := result.RowsAffected()
	if err != nil {
		writeError(w, http.StatusInternalServerError, "internal server error")
		return
	}
	if rowsAffected == 0 {
		writeError(w, http.StatusNotFound, "not found")
		return
	}

	w.WriteHeader(http.StatusNoContent)
}

// validateCalendarRequired checks that required fields are present and non-empty.
func validateCalendarRequired(entry models.CalendarEntry) []string {
	var missing []string
	if entry.UID == "" {
		missing = append(missing, "uid")
	}
	if entry.Date == "" {
		missing = append(missing, "date")
	}
	if entry.OutfitUid == "" {
		missing = append(missing, "outfitUid")
	}
	return missing
}
