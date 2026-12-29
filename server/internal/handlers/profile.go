package handlers

import (
	"database/sql"
	"encoding/json"
	"net/http"
	"strings"
	"time"

	authmw "gardrop-server/internal/middleware"
)

type profileResponse struct {
	User    string `json:"user"`
	Gender  string `json:"gender"` // "women" | "men"
	IsAdmin bool   `json:"isAdmin"`
}

func (h *Handler) getUserGender(owner string) string {
	var gender string
	err := h.db.QueryRow(`SELECT gender FROM user_settings WHERE owner = ?`, owner).Scan(&gender)
	if err == nil && (gender == "women" || gender == "men") {
		return gender
	}
	if err != nil && err != sql.ErrNoRows {
		// Fall through to safe default
	}
	if strings.EqualFold(strings.TrimSpace(owner), "yusuf") {
		return "men"
	}
	return "women"
}

func (h *Handler) GetProfile(w http.ResponseWriter, r *http.Request) {
	owner := authmw.UserFromContext(r)
	w.Header().Set("Content-Type", "application/json")
	json.NewEncoder(w).Encode(profileResponse{
		User:    owner,
		Gender:  h.getUserGender(owner),
		IsAdmin: authmw.IsAdmin(owner),
	})
}

func (h *Handler) UpdateProfile(w http.ResponseWriter, r *http.Request) {
	owner := authmw.UserFromContext(r)
	var req struct {
		Gender string `json:"gender"`
	}
	if err := json.NewDecoder(r.Body).Decode(&req); err != nil {
		http.Error(w, "geçersiz istek", http.StatusBadRequest)
		return
	}
	gender := strings.ToLower(strings.TrimSpace(req.Gender))
	if gender != "women" && gender != "men" {
		http.Error(w, "gender sadece 'women' veya 'men' olabilir", http.StatusBadRequest)
		return
	}

	nowStr := time.Now().UTC().Format(time.RFC3339)
	_, err := h.db.Exec(`INSERT INTO user_settings (owner, gender, updatedAt)
		VALUES (?, ?, ?)
		ON CONFLICT(owner) DO UPDATE SET gender = excluded.gender, updatedAt = excluded.updatedAt`,
		owner, gender, nowStr)
	if err != nil {
		http.Error(w, err.Error(), http.StatusInternalServerError)
		return
	}

	w.Header().Set("Content-Type", "application/json")
	json.NewEncoder(w).Encode(profileResponse{
		User:    owner,
		Gender:  gender,
		IsAdmin: authmw.IsAdmin(owner),
	})
}
