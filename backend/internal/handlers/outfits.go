package handlers

import (
	"database/sql"
	"encoding/json"
	"net/http"
	"strings"

	"github.com/go-chi/chi/v5"

	"gardrop-backend/internal/models"
)

// OutfitHandler handles CRUD operations for outfits.
type OutfitHandler struct {
	DB *sql.DB
}

// List returns all outfits as a JSON array with HTTP 200.
func (h *OutfitHandler) List(w http.ResponseWriter, r *http.Request) {
	rows, err := h.DB.Query(`SELECT id, uid, name, clothingItemUids, occasion, season,
		notes, rating, isFavorite, timesWorn, createdAt, updatedAt FROM outfits`)
	if err != nil {
		writeError(w, http.StatusInternalServerError, "internal server error")
		return
	}
	defer rows.Close()

	items := []models.Outfit{}
	for rows.Next() {
		item, err := scanOutfit(rows)
		if err != nil {
			writeError(w, http.StatusInternalServerError, "internal server error")
			return
		}
		items = append(items, item)
	}
	if err := rows.Err(); err != nil {
		writeError(w, http.StatusInternalServerError, "internal server error")
		return
	}

	writeJSON(w, http.StatusOK, items)
}

// Create inserts a new outfit. Returns 201 with {"id": N} on success,
// 400 on missing required fields, 409 on duplicate UID.
func (h *OutfitHandler) Create(w http.ResponseWriter, r *http.Request) {
	var outfit models.Outfit
	if err := json.NewDecoder(r.Body).Decode(&outfit); err != nil {
		writeError(w, http.StatusBadRequest, "invalid JSON body")
		return
	}

	// Validate required fields
	if missing := validateOutfitRequired(outfit); len(missing) > 0 {
		writeError(w, http.StatusBadRequest, "missing required fields: "+strings.Join(missing, ", "))
		return
	}

	result, err := h.DB.Exec(`INSERT INTO outfits (uid, name, clothingItemUids, occasion, season,
		notes, rating, isFavorite, timesWorn, createdAt, updatedAt)
		VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)`,
		outfit.UID, outfit.Name, outfit.ClothingItemUids, outfit.Occasion, outfit.Season,
		outfit.Notes, outfit.Rating, outfit.IsFavorite, outfit.TimesWorn,
		outfit.CreatedAt, outfit.UpdatedAt)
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

// Update modifies an existing outfit by UID. Returns 200 on success, 404 if not found.
func (h *OutfitHandler) Update(w http.ResponseWriter, r *http.Request) {
	uid := chi.URLParam(r, "uid")

	var outfit models.Outfit
	if err := json.NewDecoder(r.Body).Decode(&outfit); err != nil {
		writeError(w, http.StatusBadRequest, "invalid JSON body")
		return
	}

	result, err := h.DB.Exec(`UPDATE outfits SET name = ?, clothingItemUids = ?, occasion = ?,
		season = ?, notes = ?, rating = ?, isFavorite = ?, timesWorn = ?,
		createdAt = ?, updatedAt = ? WHERE uid = ?`,
		outfit.Name, outfit.ClothingItemUids, outfit.Occasion, outfit.Season,
		outfit.Notes, outfit.Rating, outfit.IsFavorite, outfit.TimesWorn,
		outfit.CreatedAt, outfit.UpdatedAt, uid)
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

	// Return the updated outfit
	row := h.DB.QueryRow(`SELECT id, uid, name, clothingItemUids, occasion, season,
		notes, rating, isFavorite, timesWorn, createdAt, updatedAt FROM outfits WHERE uid = ?`, uid)

	updated, err := scanOutfitRow(row)
	if err != nil {
		writeError(w, http.StatusInternalServerError, "internal server error")
		return
	}

	writeJSON(w, http.StatusOK, updated)
}

// Delete removes an outfit by UID. Returns 204 on success, 404 if not found.
func (h *OutfitHandler) Delete(w http.ResponseWriter, r *http.Request) {
	uid := chi.URLParam(r, "uid")

	result, err := h.DB.Exec(`DELETE FROM outfits WHERE uid = ?`, uid)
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

// validateOutfitRequired checks that required fields are present and non-empty.
func validateOutfitRequired(outfit models.Outfit) []string {
	var missing []string
	if outfit.UID == "" {
		missing = append(missing, "uid")
	}
	if outfit.Name == "" {
		missing = append(missing, "name")
	}
	return missing
}

// scanOutfit scans an outfit from a rows result.
func scanOutfit(rows *sql.Rows) (models.Outfit, error) {
	var outfit models.Outfit
	var clothingItemUids, occasion, season, notes sql.NullString

	err := rows.Scan(
		&outfit.ID, &outfit.UID, &outfit.Name, &clothingItemUids,
		&occasion, &season, &notes,
		&outfit.Rating, &outfit.IsFavorite, &outfit.TimesWorn,
		&outfit.CreatedAt, &outfit.UpdatedAt,
	)
	if err != nil {
		return outfit, err
	}

	if clothingItemUids.Valid {
		outfit.ClothingItemUids = clothingItemUids.String
	}
	if occasion.Valid {
		outfit.Occasion = &occasion.String
	}
	if season.Valid {
		outfit.Season = &season.String
	}
	if notes.Valid {
		outfit.Notes = &notes.String
	}

	return outfit, nil
}

// scanOutfitRow scans an outfit from a single row result.
func scanOutfitRow(row *sql.Row) (models.Outfit, error) {
	var outfit models.Outfit
	var clothingItemUids, occasion, season, notes sql.NullString

	err := row.Scan(
		&outfit.ID, &outfit.UID, &outfit.Name, &clothingItemUids,
		&occasion, &season, &notes,
		&outfit.Rating, &outfit.IsFavorite, &outfit.TimesWorn,
		&outfit.CreatedAt, &outfit.UpdatedAt,
	)
	if err != nil {
		return outfit, err
	}

	if clothingItemUids.Valid {
		outfit.ClothingItemUids = clothingItemUids.String
	}
	if occasion.Valid {
		outfit.Occasion = &occasion.String
	}
	if season.Valid {
		outfit.Season = &season.String
	}
	if notes.Valid {
		outfit.Notes = &notes.String
	}

	return outfit, nil
}
