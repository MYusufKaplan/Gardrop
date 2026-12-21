package handlers

import (
	"encoding/json"
	"net/http"
	"net/url"

	authmw "gardrop-server/internal/middleware"

	"github.com/go-chi/chi/v5"
)

type CustomTagsResponse struct {
	Colors     []CustomColorTag `json:"colors"`
	Patterns   []string         `json:"patterns"`
	Categories []string         `json:"categories"`
}

type CustomColorTag struct {
	ID   int    `json:"id"`
	Name string `json:"name"`
	Hex  string `json:"hex"`
}

type NameRequest struct {
	Name string `json:"name"`
	Hex  string `json:"hex,omitempty"`
}

func (h *Handler) ListCustomTags(w http.ResponseWriter, r *http.Request) {
	owner := authmw.UserFromContext(r)
	resp := CustomTagsResponse{Colors: []CustomColorTag{}, Patterns: []string{}, Categories: []string{}}

	rows, _ := h.db.Query("SELECT id, name, hex FROM custom_colors WHERE owner = ?", owner)
	if rows != nil {
		defer rows.Close()
		for rows.Next() {
			var c CustomColorTag
			rows.Scan(&c.ID, &c.Name, &c.Hex)
			resp.Colors = append(resp.Colors, c)
		}
	}

	rows2, _ := h.db.Query("SELECT name FROM custom_patterns WHERE owner = ?", owner)
	if rows2 != nil {
		defer rows2.Close()
		for rows2.Next() {
			var name string
			rows2.Scan(&name)
			resp.Patterns = append(resp.Patterns, name)
		}
	}

	rows3, _ := h.db.Query("SELECT name FROM custom_categories WHERE owner = ?", owner)
	if rows3 != nil {
		defer rows3.Close()
		for rows3.Next() {
			var name string
			rows3.Scan(&name)
			resp.Categories = append(resp.Categories, name)
		}
	}

	w.Header().Set("Content-Type", "application/json")
	json.NewEncoder(w).Encode(resp)
}

func (h *Handler) AddCustomColor(w http.ResponseWriter, r *http.Request) {
	owner := authmw.UserFromContext(r)
	var req NameRequest
	if err := json.NewDecoder(r.Body).Decode(&req); err != nil {
		http.Error(w, err.Error(), http.StatusBadRequest)
		return
	}
	h.db.Exec("INSERT OR IGNORE INTO custom_colors (owner, name, hex) VALUES (?, ?, ?)", owner, req.Name, req.Hex)
	w.WriteHeader(http.StatusCreated)
	json.NewEncoder(w).Encode(map[string]string{"status": "ok"})
}

func (h *Handler) RemoveCustomColor(w http.ResponseWriter, r *http.Request) {
	owner := authmw.UserFromContext(r)
	name, _ := url.PathUnescape(chi.URLParam(r, "name"))
	h.db.Exec("DELETE FROM custom_colors WHERE name = ? AND owner = ?", name, owner)
	w.WriteHeader(http.StatusNoContent)
}

func (h *Handler) AddCustomPattern(w http.ResponseWriter, r *http.Request) {
	owner := authmw.UserFromContext(r)
	var req NameRequest
	if err := json.NewDecoder(r.Body).Decode(&req); err != nil {
		http.Error(w, err.Error(), http.StatusBadRequest)
		return
	}
	h.db.Exec("INSERT OR IGNORE INTO custom_patterns (owner, name) VALUES (?, ?)", owner, req.Name)
	w.WriteHeader(http.StatusCreated)
	json.NewEncoder(w).Encode(map[string]string{"status": "ok"})
}

func (h *Handler) RemoveCustomPattern(w http.ResponseWriter, r *http.Request) {
	owner := authmw.UserFromContext(r)
	name, _ := url.PathUnescape(chi.URLParam(r, "name"))
	h.db.Exec("DELETE FROM custom_patterns WHERE name = ? AND owner = ?", name, owner)
	w.WriteHeader(http.StatusNoContent)
}

func (h *Handler) AddCustomCategory(w http.ResponseWriter, r *http.Request) {
	owner := authmw.UserFromContext(r)
	var req NameRequest
	if err := json.NewDecoder(r.Body).Decode(&req); err != nil {
		http.Error(w, err.Error(), http.StatusBadRequest)
		return
	}
	h.db.Exec("INSERT OR IGNORE INTO custom_categories (owner, name) VALUES (?, ?)", owner, req.Name)
	w.WriteHeader(http.StatusCreated)
	json.NewEncoder(w).Encode(map[string]string{"status": "ok"})
}

func (h *Handler) RemoveCustomCategory(w http.ResponseWriter, r *http.Request) {
	owner := authmw.UserFromContext(r)
	name, _ := url.PathUnescape(chi.URLParam(r, "name"))
	h.db.Exec("DELETE FROM custom_categories WHERE name = ? AND owner = ?", name, owner)
	w.WriteHeader(http.StatusNoContent)
}
