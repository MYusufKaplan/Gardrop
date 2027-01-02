package handlers

import (
	"database/sql"
	"encoding/json"
	"net/http"

	authmw "gardrop-server/internal/middleware"

	"github.com/go-chi/chi/v5"
)

type Outfit struct {
	ID               int     `json:"id"`
	UID              string  `json:"uid"`
	Name             string  `json:"name"`
	ClothingItemUids string  `json:"clothingItemUids"`
	Occasion         *string `json:"occasion"`
	Season           *string `json:"season"`
	Notes            *string `json:"notes"`
	Folder             *string `json:"folder"`
	MannequinImagePath *string `json:"mannequinImagePath"`
	Rating             int     `json:"rating"`
	IsFavorite       int     `json:"isFavorite"`
	TimesWorn        int     `json:"timesWorn"`
	CreatedAt        string  `json:"createdAt"`
	UpdatedAt        string  `json:"updatedAt"`
}

func (h *Handler) ListOutfits(w http.ResponseWriter, r *http.Request) {
	owner := authmw.UserFromContext(r)
	rows, err := h.db.Query(`SELECT id, uid, name, clothingItemUids, occasion, season, 
		notes, folder, mannequinImagePath, rating, isFavorite, timesWorn, createdAt, updatedAt FROM outfits WHERE owner = ?`, owner)
	if err != nil {
		http.Error(w, err.Error(), http.StatusInternalServerError)
		return
	}
	defer rows.Close()

	outfits := []Outfit{}
	for rows.Next() {
		var o Outfit
		err := rows.Scan(&o.ID, &o.UID, &o.Name, &o.ClothingItemUids, &o.Occasion,
			&o.Season, &o.Notes, &o.Folder, &o.MannequinImagePath, &o.Rating, &o.IsFavorite, &o.TimesWorn, &o.CreatedAt, &o.UpdatedAt)
		if err != nil {
			http.Error(w, err.Error(), http.StatusInternalServerError)
			return
		}
		outfits = append(outfits, o)
	}

	w.Header().Set("Content-Type", "application/json")
	json.NewEncoder(w).Encode(outfits)
}

func (h *Handler) GetOutfit(w http.ResponseWriter, r *http.Request) {
	owner := authmw.UserFromContext(r)
	uid := chi.URLParam(r, "uid")

	var o Outfit
	err := h.db.QueryRow(`SELECT id, uid, name, clothingItemUids, occasion, season, 
		notes, folder, mannequinImagePath, rating, isFavorite, timesWorn, createdAt, updatedAt FROM outfits WHERE uid = ? AND owner = ?`, uid, owner).
		Scan(&o.ID, &o.UID, &o.Name, &o.ClothingItemUids, &o.Occasion,
			&o.Season, &o.Notes, &o.Folder, &o.MannequinImagePath, &o.Rating, &o.IsFavorite, &o.TimesWorn, &o.CreatedAt, &o.UpdatedAt)
	if err == sql.ErrNoRows {
		http.Error(w, "not found", http.StatusNotFound)
		return
	}
	if err != nil {
		http.Error(w, err.Error(), http.StatusInternalServerError)
		return
	}

	w.Header().Set("Content-Type", "application/json")
	json.NewEncoder(w).Encode(o)
}

func (h *Handler) CreateOutfit(w http.ResponseWriter, r *http.Request) {
	owner := authmw.UserFromContext(r)
	var o Outfit
	if err := json.NewDecoder(r.Body).Decode(&o); err != nil {
		http.Error(w, err.Error(), http.StatusBadRequest)
		return
	}

	result, err := h.db.Exec(`INSERT INTO outfits 
		(uid, owner, name, clothingItemUids, occasion, season, notes, folder, mannequinImagePath, rating, isFavorite, timesWorn, createdAt, updatedAt) 
		VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)`,
		o.UID, owner, o.Name, o.ClothingItemUids, o.Occasion, o.Season, o.Notes, o.Folder, o.MannequinImagePath,
		o.Rating, o.IsFavorite, o.TimesWorn, o.CreatedAt, o.UpdatedAt)
	if err != nil {
		http.Error(w, err.Error(), http.StatusInternalServerError)
		return
	}

	id, _ := result.LastInsertId()
	o.ID = int(id)

	h.RecordProductEvent(owner, "outfit", "server_outfit_created", "server", map[string]any{
		"has_mannequin": o.MannequinImagePath != nil && *o.MannequinImagePath != "",
	})

	w.Header().Set("Content-Type", "application/json")
	w.WriteHeader(http.StatusCreated)
	json.NewEncoder(w).Encode(o)
}

func (h *Handler) UpdateOutfit(w http.ResponseWriter, r *http.Request) {
	owner := authmw.UserFromContext(r)
	uid := chi.URLParam(r, "uid")

	var o Outfit
	if err := json.NewDecoder(r.Body).Decode(&o); err != nil {
		http.Error(w, err.Error(), http.StatusBadRequest)
		return
	}

	_, err := h.db.Exec(`UPDATE outfits SET 
		name=?, clothingItemUids=?, occasion=?, season=?, notes=?, folder=?, mannequinImagePath=?, rating=?, 
		isFavorite=?, timesWorn=?, updatedAt=? WHERE uid=? AND owner=?`,
		o.Name, o.ClothingItemUids, o.Occasion, o.Season, o.Notes, o.Folder, o.MannequinImagePath,
		o.Rating, o.IsFavorite, o.TimesWorn, o.UpdatedAt, uid, owner)
	if err != nil {
		http.Error(w, err.Error(), http.StatusInternalServerError)
		return
	}

	w.Header().Set("Content-Type", "application/json")
	json.NewEncoder(w).Encode(o)
}

func (h *Handler) DeleteOutfit(w http.ResponseWriter, r *http.Request) {
	owner := authmw.UserFromContext(r)
	uid := chi.URLParam(r, "uid")

	_, err := h.db.Exec("DELETE FROM outfits WHERE uid = ? AND owner = ?", uid, owner)
	if err != nil {
		http.Error(w, err.Error(), http.StatusInternalServerError)
		return
	}

	w.WriteHeader(http.StatusNoContent)
}
