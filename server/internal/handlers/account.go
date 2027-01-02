package handlers

import (
	"crypto/sha256"
	"database/sql"
	"encoding/hex"
	"encoding/json"
	"log/slog"
	"net/http"
	"os"
	"path/filepath"
	"strings"

	authmw "gardrop-server/internal/middleware"
)

func anonymizeDeletedOwner(uid string) string {
	sum := sha256.Sum256([]byte(uid))
	return "deleted:" + hex.EncodeToString(sum[:])[:8]
}

// DeleteAccount permanently removes the authenticated user's wardrobe data,
// uploaded files (both users/<uid>/ and any legacy flat paths), anonymizes
// ai_usage_events for accurate COGS accounting, and deletes the Firebase Auth user.
func (h *Handler) DeleteAccount(w http.ResponseWriter, r *http.Request) {
	uid := strings.TrimSpace(authmw.UserFromContext(r))
	if uid == "" {
		w.Header().Set("Content-Type", "application/json")
		w.WriteHeader(http.StatusUnauthorized)
		w.Write([]byte(`{"error":"unauthorized"}`))
		return
	}

	if strings.TrimSpace(r.Header.Get("X-Confirm-Delete")) != "DELETE" {
		w.Header().Set("Content-Type", "application/json")
		w.WriteHeader(http.StatusBadRequest)
		w.Write([]byte(`{"error":"X-Confirm-Delete: DELETE header required"}`))
		return
	}

	collectedPaths := map[string]struct{}{}
	if h.db != nil {
		if rows, err := h.db.Query(`SELECT imagePath FROM clothing_items WHERE owner = ?`, uid); err == nil {
			for rows.Next() {
				var p sql.NullString
				if rows.Scan(&p) == nil && strings.TrimSpace(p.String) != "" {
					collectedPaths[strings.TrimSpace(p.String)] = struct{}{}
				}
			}
			rows.Close()
		}
		if rows, err := h.db.Query(`SELECT mannequinImagePath FROM outfits WHERE owner = ?`, uid); err == nil {
			for rows.Next() {
				var p sql.NullString
				if rows.Scan(&p) == nil && strings.TrimSpace(p.String) != "" {
					collectedPaths[strings.TrimSpace(p.String)] = struct{}{}
				}
			}
			rows.Close()
		}

		if h.billing != nil {
			h.billing.StopUserPlayRenewals(r.Context(), uid)
		}

		tx, err := h.db.Begin()
		if err != nil {
			w.Header().Set("Content-Type", "application/json")
			w.WriteHeader(http.StatusInternalServerError)
			json.NewEncoder(w).Encode(map[string]string{"error": err.Error()})
			return
		}
		defer func() {
			_ = tx.Rollback()
		}()

		var userEmail string
		_ = tx.QueryRow("SELECT email FROM users WHERE uid = ?", uid).Scan(&userEmail)
		if strings.TrimSpace(userEmail) == "" {
			userEmail = h.ownerEmail(r)
		}
		if h.billing != nil {
			if err := h.billing.RecordDeletionClaims(tx, uid, userEmail); err != nil {
				w.Header().Set("Content-Type", "application/json")
				w.WriteHeader(http.StatusInternalServerError)
				json.NewEncoder(w).Encode(map[string]string{"error": err.Error()})
				return
			}
		}

		ownerTables := []string{
			"clothing_items",
			"outfits",
			"calendar_entries",
			"custom_colors",
			"custom_patterns",
			"custom_categories",
			"user_settings",
			"credit_balances",
			"feature_usage_counters",
			"subscription_entitlements",
			"store_purchases",
		}
		for _, tbl := range ownerTables {
			if _, err := tx.Exec("DELETE FROM "+tbl+" WHERE owner = ?", uid); err != nil {
				w.Header().Set("Content-Type", "application/json")
				w.WriteHeader(http.StatusInternalServerError)
				json.NewEncoder(w).Encode(map[string]string{"error": err.Error()})
				return
			}
		}
		if _, err := tx.Exec("DELETE FROM users WHERE uid = ?", uid); err != nil {
			w.Header().Set("Content-Type", "application/json")
			w.WriteHeader(http.StatusInternalServerError)
			json.NewEncoder(w).Encode(map[string]string{"error": err.Error()})
			return
		}

		anonOwner := anonymizeDeletedOwner(uid)
		if _, err := tx.Exec("UPDATE ai_usage_events SET owner = ? WHERE owner = ?", anonOwner, uid); err != nil {
			w.Header().Set("Content-Type", "application/json")
			w.WriteHeader(http.StatusInternalServerError)
			json.NewEncoder(w).Encode(map[string]string{"error": err.Error()})
			return
		}
		if _, err := tx.Exec("UPDATE credit_ledger SET owner = ? WHERE owner = ?", anonOwner, uid); err != nil {
			w.Header().Set("Content-Type", "application/json")
			w.WriteHeader(http.StatusInternalServerError)
			json.NewEncoder(w).Encode(map[string]string{"error": err.Error()})
			return
		}
		if _, err := tx.Exec("UPDATE ai_content_reports SET owner = ? WHERE owner = ?", anonOwner, uid); err != nil {
			w.Header().Set("Content-Type", "application/json")
			w.WriteHeader(http.StatusInternalServerError)
			json.NewEncoder(w).Encode(map[string]string{"error": err.Error()})
			return
		}
		if _, err := tx.Exec("UPDATE product_events SET owner = ? WHERE owner = ?", anonOwner, uid); err != nil {
			w.Header().Set("Content-Type", "application/json")
			w.WriteHeader(http.StatusInternalServerError)
			json.NewEncoder(w).Encode(map[string]string{"error": err.Error()})
			return
		}
		if _, err := tx.Exec("UPDATE client_errors SET owner = ? WHERE owner = ?", anonOwner, uid); err != nil {
			w.Header().Set("Content-Type", "application/json")
			w.WriteHeader(http.StatusInternalServerError)
			json.NewEncoder(w).Encode(map[string]string{"error": err.Error()})
			return
		}

		if err := tx.Commit(); err != nil {
			w.Header().Set("Content-Type", "application/json")
			w.WriteHeader(http.StatusInternalServerError)
			json.NewEncoder(w).Encode(map[string]string{"error": err.Error()})
			return
		}
	}

	// Remove user-scoped upload directory and any collected legacy flat files + thumbnails.
	if h.uploadsDir != "" {
		if isValidOwnerSegment(uid) {
			userDir := filepath.Join(filepath.Clean(h.uploadsDir), "users", uid)
			if err := os.RemoveAll(userDir); err != nil {
				slog.Warn("account.delete_user_dir_failed", "uid", uid, "err", err)
			}
		}
		for raw := range collectedPaths {
			fullPath, relPath, ok := ResolveUploadPath(h.uploadsDir, raw)
			if !ok {
				continue
			}
			_ = os.Remove(fullPath)
			thumbFull := filepath.Join(filepath.Clean(h.uploadsDir), filepath.FromSlash(ThumbRelPath(relPath)))
			_ = os.Remove(thumbFull)
		}
	}

	if h.identity != nil {
		if err := h.identity.DeleteUser(r.Context(), uid); err != nil {
			slog.Warn("account.firebase_delete_failed", "uid", uid, "err", err)
			w.Header().Set("Content-Type", "application/json")
			w.WriteHeader(http.StatusBadGateway)
			json.NewEncoder(w).Encode(map[string]string{"error": "failed to delete firebase auth user"})
			return
		}
	}

	authmw.ClearSessionCookie(w)
	authmw.ClearFirebaseSessionCookie(w)

	w.Header().Set("Content-Type", "application/json")
	json.NewEncoder(w).Encode(map[string]any{
		"ok":      true,
		"deleted": true,
	})
}
