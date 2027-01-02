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
	User            string `json:"user"`
	Gender          string `json:"gender"`          // "women" | "men"
	AIConsent       string `json:"aiConsent"`       // "" | "granted" | "declined"
	AnalyticsOptOut bool   `json:"analyticsOptOut"` // true when user opted out of analytics
	IsAdmin         bool   `json:"isAdmin"`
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

func (h *Handler) getUserAIConsent(owner string) string {
	if h.db == nil {
		return ""
	}
	var consent string
	err := h.db.QueryRow(`SELECT ai_consent FROM user_settings WHERE owner = ?`, owner).Scan(&consent)
	if err == nil && (consent == "granted" || consent == "declined") {
		return consent
	}
	return ""
}

func (h *Handler) getUserAnalyticsOptOut(owner string) bool {
	if h.db == nil || strings.TrimSpace(owner) == "" {
		return false
	}
	var optOut int
	err := h.db.QueryRow(`SELECT analytics_opt_out FROM user_settings WHERE owner = ?`, owner).Scan(&optOut)
	if err == nil {
		return optOut != 0
	}
	return false
}

func (h *Handler) GetProfile(w http.ResponseWriter, r *http.Request) {
	owner := authmw.UserFromContext(r)
	w.Header().Set("Content-Type", "application/json")
	json.NewEncoder(w).Encode(profileResponse{
		User:            owner,
		Gender:          h.getUserGender(owner),
		AIConsent:       h.getUserAIConsent(owner),
		AnalyticsOptOut: h.getUserAnalyticsOptOut(owner),
		IsAdmin:         authmw.IsAdmin(owner),
	})
}

func (h *Handler) UpdateProfile(w http.ResponseWriter, r *http.Request) {
	owner := authmw.UserFromContext(r)
	var req struct {
		Gender          string `json:"gender"`
		AIConsent       string `json:"aiConsent"`
		AnalyticsOptOut *bool  `json:"analyticsOptOut"`
	}
	if err := json.NewDecoder(r.Body).Decode(&req); err != nil {
		http.Error(w, "geçersiz istek", http.StatusBadRequest)
		return
	}
	rawGender := strings.ToLower(strings.TrimSpace(req.Gender))
	rawConsent := strings.ToLower(strings.TrimSpace(req.AIConsent))
	if rawGender == "" && rawConsent == "" && req.AnalyticsOptOut == nil {
		http.Error(w, "güncellenecek alan gerekli (gender, aiConsent veya analyticsOptOut)", http.StatusBadRequest)
		return
	}

	gender := h.getUserGender(owner)
	if rawGender != "" {
		if rawGender != "women" && rawGender != "men" {
			http.Error(w, "gender sadece 'women' veya 'men' olabilir", http.StatusBadRequest)
			return
		}
		gender = rawGender
	}

	aiConsent := h.getUserAIConsent(owner)
	if rawConsent != "" {
		if rawConsent != "granted" && rawConsent != "declined" {
			http.Error(w, "aiConsent sadece 'granted' veya 'declined' olabilir", http.StatusBadRequest)
			return
		}
		aiConsent = rawConsent
	}

	analyticsOptOut := h.getUserAnalyticsOptOut(owner)
	if req.AnalyticsOptOut != nil {
		analyticsOptOut = *req.AnalyticsOptOut
	}
	optOutInt := 0
	if analyticsOptOut {
		optOutInt = 1
	}

	nowStr := time.Now().UTC().Format(time.RFC3339)
	_, err := h.db.Exec(`INSERT INTO user_settings (owner, gender, ai_consent, analytics_opt_out, updatedAt)
		VALUES (?, ?, ?, ?, ?)
		ON CONFLICT(owner) DO UPDATE SET
			gender = excluded.gender,
			ai_consent = excluded.ai_consent,
			analytics_opt_out = excluded.analytics_opt_out,
			updatedAt = excluded.updatedAt`,
		owner, gender, aiConsent, optOutInt, nowStr)
	if err != nil {
		http.Error(w, err.Error(), http.StatusInternalServerError)
		return
	}

	w.Header().Set("Content-Type", "application/json")
	json.NewEncoder(w).Encode(profileResponse{
		User:            owner,
		Gender:          gender,
		AIConsent:       aiConsent,
		AnalyticsOptOut: analyticsOptOut,
		IsAdmin:         authmw.IsAdmin(owner),
	})
}
