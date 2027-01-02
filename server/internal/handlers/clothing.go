package handlers

import (
	"database/sql"
	"encoding/json"
	"net/http"
	"os"
	"path/filepath"

	authmw "gardrop-server/internal/middleware"

	"github.com/go-chi/chi/v5"
)

type ClothingItem struct {
	ID           int      `json:"id"`
	UID          string   `json:"uid"`
	Name         string   `json:"name"`
	ImagePath    string   `json:"imagePath"`
	Category     string   `json:"category"`
	SubCategory  *string  `json:"subCategory"`
	Fit          *string  `json:"fit"`
	Fabric       *string  `json:"fabric"`
	Colors       string   `json:"colors"`
	Pattern      string   `json:"pattern"`
	Brand        *string  `json:"brand"`
	Season       string   `json:"season"`
	Occasion     string   `json:"occasion"`
	Price        *float64 `json:"price"`
	PurchaseDate *string  `json:"purchaseDate"`
	Notes        *string  `json:"notes"`
	IsFavorite   int      `json:"isFavorite"`
	IsArchived   int      `json:"isArchived"`
	IsWishlist   int      `json:"isWishlist"`
	TimesWorn            int      `json:"timesWorn"`
	CreatedAt            string   `json:"createdAt"`
	UpdatedAt            string   `json:"updatedAt"`
	WelcomeBonusUnlocked bool     `json:"welcomeBonusUnlocked,omitempty"`
}

func (h *Handler) ListClothing(w http.ResponseWriter, r *http.Request) {
	owner := authmw.UserFromContext(r)
	rows, err := h.db.Query(`SELECT id, uid, name, imagePath, category, subCategory, fit, fabric,
		colors, pattern, brand, season, occasion, price, purchaseDate, notes, 
		isFavorite, isArchived, isWishlist, timesWorn, createdAt, updatedAt FROM clothing_items WHERE owner = ?`, owner)
	if err != nil {
		http.Error(w, err.Error(), http.StatusInternalServerError)
		return
	}
	defer rows.Close()

	items := []ClothingItem{}
	for rows.Next() {
		var item ClothingItem
		err := rows.Scan(&item.ID, &item.UID, &item.Name, &item.ImagePath, &item.Category,
			&item.SubCategory, &item.Fit, &item.Fabric, &item.Colors, &item.Pattern, &item.Brand, &item.Season,
			&item.Occasion, &item.Price, &item.PurchaseDate, &item.Notes,
			&item.IsFavorite, &item.IsArchived, &item.IsWishlist, &item.TimesWorn, &item.CreatedAt, &item.UpdatedAt)
		if err != nil {
			http.Error(w, err.Error(), http.StatusInternalServerError)
			return
		}
		items = append(items, item)
	}

	w.Header().Set("Content-Type", "application/json")
	json.NewEncoder(w).Encode(items)
}

func (h *Handler) GetClothing(w http.ResponseWriter, r *http.Request) {
	owner := authmw.UserFromContext(r)
	uid := chi.URLParam(r, "uid")

	var item ClothingItem
	err := h.db.QueryRow(`SELECT id, uid, name, imagePath, category, subCategory, fit, fabric,
		colors, pattern, brand, season, occasion, price, purchaseDate, notes, 
		isFavorite, isArchived, isWishlist, timesWorn, createdAt, updatedAt FROM clothing_items WHERE uid = ? AND owner = ?`, uid, owner).
		Scan(&item.ID, &item.UID, &item.Name, &item.ImagePath, &item.Category,
			&item.SubCategory, &item.Fit, &item.Fabric, &item.Colors, &item.Pattern, &item.Brand, &item.Season,
			&item.Occasion, &item.Price, &item.PurchaseDate, &item.Notes,
			&item.IsFavorite, &item.IsArchived, &item.IsWishlist, &item.TimesWorn, &item.CreatedAt, &item.UpdatedAt)
	if err == sql.ErrNoRows {
		http.Error(w, "not found", http.StatusNotFound)
		return
	}
	if err != nil {
		http.Error(w, err.Error(), http.StatusInternalServerError)
		return
	}

	w.Header().Set("Content-Type", "application/json")
	json.NewEncoder(w).Encode(item)
}

func (h *Handler) CreateClothing(w http.ResponseWriter, r *http.Request) {
	owner := authmw.UserFromContext(r)
	var item ClothingItem
	if err := json.NewDecoder(r.Body).Decode(&item); err != nil {
		http.Error(w, err.Error(), http.StatusBadRequest)
		return
	}

	// Best-effort inline enrichment: only calls Gemini if any field is blank.
	h.enrichMissingFields(r.Context(), owner, &item)

	result, err := h.db.Exec(`INSERT INTO clothing_items 
		(uid, owner, name, imagePath, category, subCategory, fit, fabric, colors, pattern, brand, season, occasion, price, purchaseDate, notes, isFavorite, isArchived, isWishlist, timesWorn, createdAt, updatedAt) 
		VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)`,
		item.UID, owner, item.Name, item.ImagePath, item.Category, item.SubCategory, item.Fit, item.Fabric,
		item.Colors, item.Pattern, item.Brand, item.Season, item.Occasion,
		item.Price, item.PurchaseDate, item.Notes, item.IsFavorite, item.IsArchived, item.IsWishlist,
		item.TimesWorn, item.CreatedAt, item.UpdatedAt)
	if err != nil {
		http.Error(w, err.Error(), http.StatusInternalServerError)
		return
	}

	id, _ := result.LastInsertId()
	item.ID = int(id)

	if item.IsArchived == 0 && h.billing != nil {
		if unlocked, uErr := h.billing.MaybeUnlockWelcomeBonus(r.Context(), owner, h.ownerEmail(r)); uErr == nil && unlocked {
			item.WelcomeBonusUnlocked = true
		}
	}

	h.RecordProductEvent(owner, "wardrobe", "server_item_created", "server", map[string]any{
		"category":    item.Category,
		"is_wishlist": item.IsWishlist != 0,
	})

	w.Header().Set("Content-Type", "application/json")
	w.WriteHeader(http.StatusCreated)
	json.NewEncoder(w).Encode(item)
}

func (h *Handler) UpdateClothing(w http.ResponseWriter, r *http.Request) {
	owner := authmw.UserFromContext(r)
	uid := chi.URLParam(r, "uid")

	var item ClothingItem
	if err := json.NewDecoder(r.Body).Decode(&item); err != nil {
		http.Error(w, err.Error(), http.StatusBadRequest)
		return
	}

	var existingImagePath string
	_ = h.db.QueryRow(`SELECT imagePath FROM clothing_items WHERE uid = ? AND owner = ?`, uid, owner).Scan(&existingImagePath)
	if existingImagePath != item.ImagePath && itemNeedsBackfill(item) {
		h.enrichMissingFields(r.Context(), owner, &item)
	}

	_, err := h.db.Exec(`UPDATE clothing_items SET 
		name=?, imagePath=?, category=?, subCategory=?, fit=?, fabric=?, colors=?, pattern=?, brand=?, 
		season=?, occasion=?, price=?, purchaseDate=?, notes=?, isFavorite=?, isArchived=?, isWishlist=?, 
		timesWorn=?, updatedAt=? WHERE uid=? AND owner=?`,
		item.Name, item.ImagePath, item.Category, item.SubCategory, item.Fit, item.Fabric,
		item.Colors, item.Pattern, item.Brand, item.Season, item.Occasion,
		item.Price, item.PurchaseDate, item.Notes, item.IsFavorite, item.IsArchived, item.IsWishlist,
		item.TimesWorn, item.UpdatedAt, uid, owner)
	if err != nil {
		http.Error(w, err.Error(), http.StatusInternalServerError)
		return
	}

	w.Header().Set("Content-Type", "application/json")
	json.NewEncoder(w).Encode(item)
}

func (h *Handler) DeleteClothing(w http.ResponseWriter, r *http.Request) {
	owner := authmw.UserFromContext(r)
	uid := chi.URLParam(r, "uid")

	var imagePath string
	h.db.QueryRow("SELECT imagePath FROM clothing_items WHERE uid = ? AND owner = ?", uid, owner).Scan(&imagePath)

	_, err := h.db.Exec("DELETE FROM clothing_items WHERE uid = ? AND owner = ?", uid, owner)
	if err != nil {
		http.Error(w, err.Error(), http.StatusInternalServerError)
		return
	}

	if imagePath != "" {
		if fullPath, relPath, ok := ResolveUploadPath(h.uploadsDir, imagePath); ok {
			_ = os.Remove(fullPath)
			thumbFull := filepath.Join(filepath.Clean(h.uploadsDir), filepath.FromSlash(ThumbRelPath(relPath)))
			_ = os.Remove(thumbFull)
		}
	}

	w.WriteHeader(http.StatusNoContent)
}
