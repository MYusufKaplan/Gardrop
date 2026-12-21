package handlers

import (
	"database/sql"
	"encoding/json"
	"net/http"
	"os"
	"path/filepath"
	"strings"

	"github.com/go-chi/chi/v5"

	"gardrop-backend/internal/models"
)

// ClothingHandler handles CRUD operations for clothing items.
type ClothingHandler struct {
	DB         *sql.DB
	UploadsDir string
}

// List returns all clothing items as a JSON array with HTTP 200.
func (h *ClothingHandler) List(w http.ResponseWriter, r *http.Request) {
	rows, err := h.DB.Query(`SELECT id, uid, name, imagePath, category, subCategory,
		colors, pattern, brand, season, occasion, price, purchaseDate, notes,
		isFavorite, isArchived, timesWorn, createdAt, updatedAt FROM clothing_items`)
	if err != nil {
		writeError(w, http.StatusInternalServerError, "internal server error")
		return
	}
	defer rows.Close()

	items := []models.ClothingItem{}
	for rows.Next() {
		item, err := scanClothingItem(rows)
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

// GetByUID returns a single clothing item by UID, or 404 if not found.
func (h *ClothingHandler) GetByUID(w http.ResponseWriter, r *http.Request) {
	uid := chi.URLParam(r, "uid")

	row := h.DB.QueryRow(`SELECT id, uid, name, imagePath, category, subCategory,
		colors, pattern, brand, season, occasion, price, purchaseDate, notes,
		isFavorite, isArchived, timesWorn, createdAt, updatedAt FROM clothing_items WHERE uid = ?`, uid)

	item, err := scanClothingItemRow(row)
	if err == sql.ErrNoRows {
		writeError(w, http.StatusNotFound, "not found")
		return
	}
	if err != nil {
		writeError(w, http.StatusInternalServerError, "internal server error")
		return
	}

	writeJSON(w, http.StatusOK, item)
}

// Create inserts a new clothing item. Returns 201 with {"id": N} on success,
// 400 on missing required fields, 409 on duplicate UID.
func (h *ClothingHandler) Create(w http.ResponseWriter, r *http.Request) {
	var item models.ClothingItem
	if err := json.NewDecoder(r.Body).Decode(&item); err != nil {
		writeError(w, http.StatusBadRequest, "invalid JSON body")
		return
	}

	// Validate required fields
	if missing := validateClothingRequired(item); len(missing) > 0 {
		writeError(w, http.StatusBadRequest, "missing required fields: "+strings.Join(missing, ", "))
		return
	}

	result, err := h.DB.Exec(`INSERT INTO clothing_items (uid, name, imagePath, category, subCategory,
		colors, pattern, brand, season, occasion, price, purchaseDate, notes,
		isFavorite, isArchived, timesWorn, createdAt, updatedAt)
		VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)`,
		item.UID, item.Name, item.ImagePath, item.Category, item.SubCategory,
		item.Colors, item.Pattern, item.Brand, item.Season, item.Occasion,
		item.Price, item.PurchaseDate, item.Notes,
		item.IsFavorite, item.IsArchived, item.TimesWorn, item.CreatedAt, item.UpdatedAt)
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

// Update modifies an existing clothing item by UID. Returns 200 on success, 404 if not found.
func (h *ClothingHandler) Update(w http.ResponseWriter, r *http.Request) {
	uid := chi.URLParam(r, "uid")

	var item models.ClothingItem
	if err := json.NewDecoder(r.Body).Decode(&item); err != nil {
		writeError(w, http.StatusBadRequest, "invalid JSON body")
		return
	}

	// Validate required fields
	if missing := validateClothingRequired(item); len(missing) > 0 {
		writeError(w, http.StatusBadRequest, "missing required fields: "+strings.Join(missing, ", "))
		return
	}

	result, err := h.DB.Exec(`UPDATE clothing_items SET name = ?, imagePath = ?, category = ?,
		subCategory = ?, colors = ?, pattern = ?, brand = ?, season = ?, occasion = ?,
		price = ?, purchaseDate = ?, notes = ?, isFavorite = ?, isArchived = ?,
		timesWorn = ?, createdAt = ?, updatedAt = ? WHERE uid = ?`,
		item.Name, item.ImagePath, item.Category, item.SubCategory,
		item.Colors, item.Pattern, item.Brand, item.Season, item.Occasion,
		item.Price, item.PurchaseDate, item.Notes,
		item.IsFavorite, item.IsArchived, item.TimesWorn, item.CreatedAt, item.UpdatedAt, uid)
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

	// Return the updated item
	row := h.DB.QueryRow(`SELECT id, uid, name, imagePath, category, subCategory,
		colors, pattern, brand, season, occasion, price, purchaseDate, notes,
		isFavorite, isArchived, timesWorn, createdAt, updatedAt FROM clothing_items WHERE uid = ?`, uid)

	updated, err := scanClothingItemRow(row)
	if err != nil {
		writeError(w, http.StatusInternalServerError, "internal server error")
		return
	}

	writeJSON(w, http.StatusOK, updated)
}

// Delete removes a clothing item by UID and its associated image file.
// Returns 204 on success, 404 if not found.
func (h *ClothingHandler) Delete(w http.ResponseWriter, r *http.Request) {
	uid := chi.URLParam(r, "uid")

	// Get the image path before deleting
	var imagePath string
	err := h.DB.QueryRow(`SELECT imagePath FROM clothing_items WHERE uid = ?`, uid).Scan(&imagePath)
	if err == sql.ErrNoRows {
		writeError(w, http.StatusNotFound, "not found")
		return
	}
	if err != nil {
		writeError(w, http.StatusInternalServerError, "internal server error")
		return
	}

	// Delete the row
	_, err = h.DB.Exec(`DELETE FROM clothing_items WHERE uid = ?`, uid)
	if err != nil {
		writeError(w, http.StatusInternalServerError, "internal server error")
		return
	}

	// Remove the image file (best effort, ignore errors)
	if imagePath != "" {
		os.Remove(filepath.Join(h.UploadsDir, imagePath))
	}

	w.WriteHeader(http.StatusNoContent)
}

// validateClothingRequired checks that required fields are present and non-empty.
func validateClothingRequired(item models.ClothingItem) []string {
	var missing []string
	if item.UID == "" {
		missing = append(missing, "uid")
	}
	if item.Name == "" {
		missing = append(missing, "name")
	}
	if item.Category == "" {
		missing = append(missing, "category")
	}
	if item.ImagePath == "" {
		missing = append(missing, "imagePath")
	}
	return missing
}

// scanClothingItem scans a clothing item from a rows result.
func scanClothingItem(rows *sql.Rows) (models.ClothingItem, error) {
	var item models.ClothingItem
	var subCategory, brand, purchaseDate, notes sql.NullString
	var price sql.NullFloat64

	err := rows.Scan(
		&item.ID, &item.UID, &item.Name, &item.ImagePath, &item.Category,
		&subCategory, &item.Colors, &item.Pattern, &brand,
		&item.Season, &item.Occasion, &price, &purchaseDate, &notes,
		&item.IsFavorite, &item.IsArchived, &item.TimesWorn, &item.CreatedAt, &item.UpdatedAt,
	)
	if err != nil {
		return item, err
	}

	if subCategory.Valid {
		item.SubCategory = &subCategory.String
	}
	if brand.Valid {
		item.Brand = &brand.String
	}
	if purchaseDate.Valid {
		item.PurchaseDate = &purchaseDate.String
	}
	if notes.Valid {
		item.Notes = &notes.String
	}
	if price.Valid {
		item.Price = &price.Float64
	}

	return item, nil
}

// scanClothingItemRow scans a clothing item from a single row result.
func scanClothingItemRow(row *sql.Row) (models.ClothingItem, error) {
	var item models.ClothingItem
	var subCategory, brand, purchaseDate, notes sql.NullString
	var price sql.NullFloat64

	err := row.Scan(
		&item.ID, &item.UID, &item.Name, &item.ImagePath, &item.Category,
		&subCategory, &item.Colors, &item.Pattern, &brand,
		&item.Season, &item.Occasion, &price, &purchaseDate, &notes,
		&item.IsFavorite, &item.IsArchived, &item.TimesWorn, &item.CreatedAt, &item.UpdatedAt,
	)
	if err != nil {
		return item, err
	}

	if subCategory.Valid {
		item.SubCategory = &subCategory.String
	}
	if brand.Valid {
		item.Brand = &brand.String
	}
	if purchaseDate.Valid {
		item.PurchaseDate = &purchaseDate.String
	}
	if notes.Valid {
		item.Notes = &notes.String
	}
	if price.Valid {
		item.Price = &price.Float64
	}

	return item, nil
}
