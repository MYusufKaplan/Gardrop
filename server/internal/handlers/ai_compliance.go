package handlers

import (
	"encoding/json"
	"log/slog"
	"net/http"
	"strings"
	"time"
	"unicode/utf8"

	authmw "gardrop-server/internal/middleware"
)

// RequireAIConsent rejects generative AI requests when the user has explicitly
// withdrawn AI data-sharing consent (`user_settings.ai_consent = 'declined'`).
// Empty/unset values are allowed for backward compatibility while mobile gates
// first-time AI requests behind an explicit opt-in dialog that persists consent.
func (h *Handler) RequireAIConsent(next http.Handler) http.Handler {
	return http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		owner := authmw.UserFromContext(r)
		if owner != "" && h.getUserAIConsent(owner) == "declined" {
			w.Header().Set("Content-Type", "application/json")
			w.WriteHeader(http.StatusForbidden)
			json.NewEncoder(w).Encode(map[string]string{
				"code":  "ai_consent_required",
				"error": "Yapay zeka veri izni kapalı. Ayarlar ekranından yeniden açabilirsin.",
			})
			return
		}
		next.ServeHTTP(w, r)
	})
}

// ReportAIContent stores user-submitted flags on AI-generated outputs
// (Google Play AI-Generated Content Policy & Apple Guideline 1.2).
func (h *Handler) ReportAIContent(w http.ResponseWriter, r *http.Request) {
	owner := strings.TrimSpace(authmw.UserFromContext(r))
	if owner == "" {
		w.Header().Set("Content-Type", "application/json")
		w.WriteHeader(http.StatusUnauthorized)
		w.Write([]byte(`{"error":"unauthorized"}`))
		return
	}

	var req struct {
		Feature        string `json:"feature"`
		Reason         string `json:"reason"`
		Details        string `json:"details"`
		ContentSnippet string `json:"contentSnippet"`
	}
	if err := json.NewDecoder(http.MaxBytesReader(w, r.Body, 64*1024)).Decode(&req); err != nil {
		w.Header().Set("Content-Type", "application/json")
		w.WriteHeader(http.StatusBadRequest)
		w.Write([]byte(`{"error":"invalid request body"}`))
		return
	}

	feature := strings.TrimSpace(req.Feature)
	reason := strings.TrimSpace(req.Reason)
	if feature == "" || utf8.RuneCountInString(feature) > 80 {
		w.Header().Set("Content-Type", "application/json")
		w.WriteHeader(http.StatusBadRequest)
		w.Write([]byte(`{"error":"feature is required (max 80 chars)"}`))
		return
	}
	if reason == "" || utf8.RuneCountInString(reason) > 120 {
		w.Header().Set("Content-Type", "application/json")
		w.WriteHeader(http.StatusBadRequest)
		w.Write([]byte(`{"error":"reason is required (max 120 chars)"}`))
		return
	}

	details := truncateRunes(req.Details, 1000)
	snippet := truncateRunes(req.ContentSnippet, 500)
	createdAt := time.Now().UTC().Format(time.RFC3339)

	var reportID int64
	if h.db != nil {
		res, err := h.db.Exec(
			`INSERT INTO ai_content_reports (owner, feature, reason, details, content_snippet, created_at)
			 VALUES (?, ?, ?, ?, ?, ?)`,
			owner, feature, reason, details, snippet, createdAt,
		)
		if err != nil {
			w.Header().Set("Content-Type", "application/json")
			w.WriteHeader(http.StatusInternalServerError)
			json.NewEncoder(w).Encode(map[string]string{"error": err.Error()})
			return
		}
		reportID, _ = res.LastInsertId()
	}

	slog.Info("ai.content_reported",
		"report_id", reportID,
		"feature", feature,
		"reason", reason,
	)

	h.RecordProductEvent(owner, "ai", "server_ai_reported", "server", map[string]any{
		"feature": feature,
		"reason":  reason,
	})

	w.Header().Set("Content-Type", "application/json")
	w.WriteHeader(http.StatusCreated)
	json.NewEncoder(w).Encode(map[string]any{
		"ok": true,
		"id": reportID,
	})
}
