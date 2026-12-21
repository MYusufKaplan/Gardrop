package handlers

import (
	"database/sql"
	"encoding/json"
	"net/http"

	"github.com/go-chi/chi/v5"
)

// CustomTagsHandler handles operations for custom tags (colors, patterns, categories).
type CustomTagsHandler struct {
	DB *sql.DB
}

// colorResponse represents a color in the GetAll response.
type colorResponse struct {
	Name string `json:"name"`
	Hex  string `json:"hex"`
}

// allTagsResponse represents the full custom tags response.
type allTagsResponse struct {
	Colors     []colorResponse `json:"colors"`
	Patterns   []string        `json:"patterns"`
	Categories []string        `json:"categories"`
}

// colorRequest represents the request body for adding a color.
type colorRequest struct {
	Name string `json:"name"`
	Hex  string `json:"hex"`
}

// tagNameRequest represents the request body for adding a pattern or category.
type tagNameRequest struct {
	Name string `json:"name"`
}

// GetAll returns all custom tags grouped by type as a JSON object with HTTP 200.
func (h *CustomTagsHandler) GetAll(w http.ResponseWriter, r *http.Request) {
	rows, err := h.DB.Query(`SELECT type, name, value FROM custom_tags`)
	if err != nil {
		writeError(w, http.StatusInternalServerError, "internal server error")
		return
	}
	defer rows.Close()

	resp := allTagsResponse{
		Colors:     []colorResponse{},
		Patterns:   []string{},
		Categories: []string{},
	}

	for rows.Next() {
		var tagType, name string
		var value sql.NullString

		if err := rows.Scan(&tagType, &name, &value); err != nil {
			writeError(w, http.StatusInternalServerError, "internal server error")
			return
		}

		switch tagType {
		case "color":
			hex := ""
			if value.Valid {
				hex = value.String
			}
			resp.Colors = append(resp.Colors, colorResponse{Name: name, Hex: hex})
		case "pattern":
			resp.Patterns = append(resp.Patterns, name)
		case "category":
			resp.Categories = append(resp.Categories, name)
		}
	}
	if err := rows.Err(); err != nil {
		writeError(w, http.StatusInternalServerError, "internal server error")
		return
	}

	writeJSON(w, http.StatusOK, resp)
}

// AddColor inserts a new color tag. Returns 201 on success, 400 on missing fields, 409 on duplicate.
func (h *CustomTagsHandler) AddColor(w http.ResponseWriter, r *http.Request) {
	var req colorRequest
	if err := json.NewDecoder(r.Body).Decode(&req); err != nil {
		writeError(w, http.StatusBadRequest, "invalid JSON body")
		return
	}

	if req.Name == "" {
		writeError(w, http.StatusBadRequest, "missing required fields: name")
		return
	}
	if req.Hex == "" {
		writeError(w, http.StatusBadRequest, "missing required fields: hex")
		return
	}

	_, err := h.DB.Exec(`INSERT INTO custom_tags (type, name, value) VALUES (?, ?, ?)`,
		"color", req.Name, req.Hex)
	if err != nil {
		if isUniqueConstraintError(err) {
			writeError(w, http.StatusConflict, "tag already exists")
			return
		}
		writeError(w, http.StatusInternalServerError, "internal server error")
		return
	}

	w.Header().Set("Content-Type", "application/json")
	w.WriteHeader(http.StatusCreated)
}

// RemoveColor deletes a color tag by name. Returns 204 on success, 204 even if not found (idempotent delete).
func (h *CustomTagsHandler) RemoveColor(w http.ResponseWriter, r *http.Request) {
	name := chi.URLParam(r, "name")

	_, err := h.DB.Exec(`DELETE FROM custom_tags WHERE type = ? AND name = ?`, "color", name)
	if err != nil {
		writeError(w, http.StatusInternalServerError, "internal server error")
		return
	}

	w.WriteHeader(http.StatusNoContent)
}

// AddPattern inserts a new pattern tag. Returns 201 on success, 400 on missing fields, 409 on duplicate.
func (h *CustomTagsHandler) AddPattern(w http.ResponseWriter, r *http.Request) {
	var req tagNameRequest
	if err := json.NewDecoder(r.Body).Decode(&req); err != nil {
		writeError(w, http.StatusBadRequest, "invalid JSON body")
		return
	}

	if req.Name == "" {
		writeError(w, http.StatusBadRequest, "missing required fields: name")
		return
	}

	_, err := h.DB.Exec(`INSERT INTO custom_tags (type, name, value) VALUES (?, ?, NULL)`,
		"pattern", req.Name)
	if err != nil {
		if isUniqueConstraintError(err) {
			writeError(w, http.StatusConflict, "tag already exists")
			return
		}
		writeError(w, http.StatusInternalServerError, "internal server error")
		return
	}

	w.Header().Set("Content-Type", "application/json")
	w.WriteHeader(http.StatusCreated)
}

// RemovePattern deletes a pattern tag by name. Returns 204 on success.
func (h *CustomTagsHandler) RemovePattern(w http.ResponseWriter, r *http.Request) {
	name := chi.URLParam(r, "name")

	_, err := h.DB.Exec(`DELETE FROM custom_tags WHERE type = ? AND name = ?`, "pattern", name)
	if err != nil {
		writeError(w, http.StatusInternalServerError, "internal server error")
		return
	}

	w.WriteHeader(http.StatusNoContent)
}

// AddCategory inserts a new category tag. Returns 201 on success, 400 on missing fields, 409 on duplicate.
func (h *CustomTagsHandler) AddCategory(w http.ResponseWriter, r *http.Request) {
	var req tagNameRequest
	if err := json.NewDecoder(r.Body).Decode(&req); err != nil {
		writeError(w, http.StatusBadRequest, "invalid JSON body")
		return
	}

	if req.Name == "" {
		writeError(w, http.StatusBadRequest, "missing required fields: name")
		return
	}

	_, err := h.DB.Exec(`INSERT INTO custom_tags (type, name, value) VALUES (?, ?, NULL)`,
		"category", req.Name)
	if err != nil {
		if isUniqueConstraintError(err) {
			writeError(w, http.StatusConflict, "tag already exists")
			return
		}
		writeError(w, http.StatusInternalServerError, "internal server error")
		return
	}

	w.Header().Set("Content-Type", "application/json")
	w.WriteHeader(http.StatusCreated)
}

// RemoveCategory deletes a category tag by name. Returns 204 on success.
func (h *CustomTagsHandler) RemoveCategory(w http.ResponseWriter, r *http.Request) {
	name := chi.URLParam(r, "name")

	_, err := h.DB.Exec(`DELETE FROM custom_tags WHERE type = ? AND name = ?`, "category", name)
	if err != nil {
		writeError(w, http.StatusInternalServerError, "internal server error")
		return
	}

	w.WriteHeader(http.StatusNoContent)
}
