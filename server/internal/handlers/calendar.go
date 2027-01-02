package handlers

import (
	"encoding/json"
	"net/http"

	authmw "gardrop-server/internal/middleware"

	"github.com/go-chi/chi/v5"
)

type CalendarEntry struct {
	ID        int     `json:"id"`
	UID       string  `json:"uid"`
	Date      string  `json:"date"`
	OutfitUid string  `json:"outfitUid"`
	Notes     *string `json:"notes"`
	CreatedAt string  `json:"createdAt"`
}

func (h *Handler) ListCalendarEntries(w http.ResponseWriter, r *http.Request) {
	owner := authmw.UserFromContext(r)
	rows, err := h.db.Query(`SELECT id, uid, date, outfitUid, notes, createdAt FROM calendar_entries WHERE owner = ?`, owner)
	if err != nil {
		http.Error(w, err.Error(), http.StatusInternalServerError)
		return
	}
	defer rows.Close()

	entries := []CalendarEntry{}
	for rows.Next() {
		var e CalendarEntry
		rows.Scan(&e.ID, &e.UID, &e.Date, &e.OutfitUid, &e.Notes, &e.CreatedAt)
		entries = append(entries, e)
	}

	w.Header().Set("Content-Type", "application/json")
	json.NewEncoder(w).Encode(entries)
}

func (h *Handler) CreateCalendarEntry(w http.ResponseWriter, r *http.Request) {
	owner := authmw.UserFromContext(r)
	var e CalendarEntry
	if err := json.NewDecoder(r.Body).Decode(&e); err != nil {
		http.Error(w, err.Error(), http.StatusBadRequest)
		return
	}

	result, err := h.db.Exec(`INSERT INTO calendar_entries (uid, owner, date, outfitUid, notes, createdAt) VALUES (?, ?, ?, ?, ?, ?)`,
		e.UID, owner, e.Date, e.OutfitUid, e.Notes, e.CreatedAt)
	if err != nil {
		http.Error(w, err.Error(), http.StatusInternalServerError)
		return
	}

	id, _ := result.LastInsertId()
	e.ID = int(id)

	h.RecordProductEvent(owner, "engagement", "server_calendar_logged", "server", nil)

	w.Header().Set("Content-Type", "application/json")
	w.WriteHeader(http.StatusCreated)
	json.NewEncoder(w).Encode(e)
}

func (h *Handler) DeleteCalendarEntry(w http.ResponseWriter, r *http.Request) {
	owner := authmw.UserFromContext(r)
	uid := chi.URLParam(r, "uid")

	h.db.Exec("DELETE FROM calendar_entries WHERE uid = ? AND owner = ?", uid, owner)
	w.WriteHeader(http.StatusNoContent)
}
