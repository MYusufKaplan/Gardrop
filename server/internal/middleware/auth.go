package middleware

import (
	"context"
	"crypto/hmac"
	"crypto/sha256"
	"database/sql"
	"encoding/hex"
	"encoding/json"
	"log/slog"
	"net/http"
	"os"
	"strings"
	"sync"
	"time"

	"gardrop-server/internal/ai"
	"gardrop-server/internal/database"
	"gardrop-server/internal/webapp"
)

const FirebaseSessionCookieName = "ruella_session"

var cookieName = "gardrop_session"
var sessionSecret []byte

func init() {
	// Use AUTH_CREDS as HMAC key for signing cookies
	sessionSecret = []byte(os.Getenv("AUTH_CREDS"))
	if len(sessionSecret) == 0 {
		sessionSecret = []byte("dev-secret")
	}
}

type Credentials struct {
	User string `json:"user"`
	Pass string `json:"pass"`
}

func getCredentials() []Credentials {
	var creds []Credentials
	json.Unmarshal([]byte(os.Getenv("AUTH_CREDS")), &creds)
	return creds
}

// AuthMode returns "firebase" or "legacy".
// When AUTH_MODE is unset, it defaults to "firebase" if FIREBASE_PROJECT_ID is configured.
func AuthMode() string {
	mode := strings.ToLower(strings.TrimSpace(os.Getenv("AUTH_MODE")))
	if mode == "firebase" || mode == "legacy" {
		return mode
	}
	if strings.TrimSpace(os.Getenv("FIREBASE_PROJECT_ID")) != "" {
		return "firebase"
	}
	return "legacy"
}

// ParseLegacyOwnerMap parses comma-separated "email=legacy_owner" pairs.
func ParseLegacyOwnerMap(raw string) map[string]string {
	out := map[string]string{}
	for _, pair := range strings.Split(raw, ",") {
		pair = strings.TrimSpace(pair)
		if pair == "" {
			continue
		}
		parts := strings.SplitN(pair, "=", 2)
		if len(parts) != 2 {
			continue
		}
		email := strings.ToLower(strings.TrimSpace(parts[0]))
		legacy := strings.TrimSpace(parts[1])
		if email != "" && legacy != "" {
			out[email] = legacy
		}
	}
	return out
}

// IsAdmin returns true when user is listed in ADMIN_USERS (comma-separated).
// In "firebase" mode, an empty ADMIN_USERS fails closed (returns false) and UIDs
// are matched exactly. In "legacy" mode, it defaults strictly to "yusufadmin" (never "admin").
func IsAdmin(user string) bool {
	trimmed := strings.TrimSpace(user)
	if trimmed == "" {
		return false
	}
	raw := strings.TrimSpace(os.Getenv("ADMIN_USERS"))
	if AuthMode() == "firebase" {
		if raw == "" {
			return false
		}
		for _, entry := range strings.Split(raw, ",") {
			if strings.TrimSpace(entry) == trimmed {
				return true
			}
		}
		return false
	}
	u := strings.ToLower(trimmed)
	if raw == "" {
		raw = "yusufadmin"
	}
	for _, entry := range strings.Split(raw, ",") {
		if strings.ToLower(strings.TrimSpace(entry)) == u {
			return true
		}
	}
	return false
}

// RequireAdmin restricts a route to authenticated admin users.
func RequireAdmin(next http.Handler) http.Handler {
	return http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		if !IsAdmin(UserFromContext(r)) {
			if strings.HasPrefix(r.URL.Path, "/api/") {
				w.Header().Set("Content-Type", "application/json")
				w.WriteHeader(http.StatusForbidden)
				w.Write([]byte(`{"error":"forbidden"}`))
				return
			}
			http.Error(w, "403 Forbidden", http.StatusForbidden)
			return
		}
		next.ServeHTTP(w, r)
	})
}

func ValidateLogin(user, pass string) bool {
	for _, c := range getCredentials() {
		if c.User == user && c.Pass == pass {
			return true
		}
	}
	return false
}

func SignToken(user string) string {
	return signValue(user)
}

func signValue(value string) string {
	mac := hmac.New(sha256.New, sessionSecret)
	mac.Write([]byte(value))
	sig := hex.EncodeToString(mac.Sum(nil))
	return value + "." + sig
}

func VerifyValue(signed string) (string, bool) {
	idx := strings.LastIndex(signed, ".")
	if idx < 0 {
		return "", false
	}
	value := signed[:idx]
	mac := hmac.New(sha256.New, sessionSecret)
	mac.Write([]byte(value))
	expected := hex.EncodeToString(mac.Sum(nil))
	if !hmac.Equal([]byte(signed[idx+1:]), []byte(expected)) {
		return "", false
	}
	return value, true
}

func SetSessionCookie(w http.ResponseWriter, user string) {
	signed := signValue(user)
	http.SetCookie(w, &http.Cookie{
		Name:     cookieName,
		Value:    signed,
		Path:     "/",
		HttpOnly: true,
		Secure:   true,
		SameSite: http.SameSiteLaxMode,
		MaxAge:   int(30 * 24 * time.Hour / time.Second), // 30 days
	})
}

func ClearSessionCookie(w http.ResponseWriter) {
	http.SetCookie(w, &http.Cookie{
		Name:   cookieName,
		Value:  "",
		Path:   "/",
		MaxAge: -1,
	})
}

func SetFirebaseSessionCookie(w http.ResponseWriter, value string, maxAgeSeconds int) {
	secure := !strings.EqualFold(strings.TrimSpace(os.Getenv("INSECURE_COOKIES")), "true")
	http.SetCookie(w, &http.Cookie{
		Name:     FirebaseSessionCookieName,
		Value:    value,
		Path:     "/",
		HttpOnly: true,
		Secure:   secure,
		SameSite: http.SameSiteLaxMode,
		MaxAge:   maxAgeSeconds,
	})
}

func ClearFirebaseSessionCookie(w http.ResponseWriter) {
	http.SetCookie(w, &http.Cookie{
		Name:     FirebaseSessionCookieName,
		Value:    "",
		Path:     "/",
		HttpOnly: true,
		SameSite: http.SameSiteLaxMode,
		MaxAge:   -1,
	})
}

// AuthConfig configures NewAuthMiddleware.
type AuthConfig struct {
	Mode           string
	Verifier       TokenVerifier
	DB             *sql.DB
	LegacyOwnerMap map[string]string
}

func isPublicPath(path string) bool {
	return path == "/api/health" ||
		path == "/login" ||
		path == "/api/login" ||
		path == "/api/logout" ||
		path == "/api/session" ||
		path == "/api/analytics/public" ||
		path == "/api/billing/play/rtdn" ||
		path == "/api/billing/apple/notifications" ||
		path == "/api/internal/billing-sync" ||
		path == "/privacy" ||
		path == "/privacy.html" ||
		path == "/terms" ||
		path == "/terms.html" ||
		path == "/delete-account" ||
		path == "/delete-account.html" ||
		path == "/favicon.png" ||
		strings.HasPrefix(path, "/uploads/")
}

func rejectUnauthorized(w http.ResponseWriter, r *http.Request) {
	if strings.HasPrefix(r.URL.Path, "/api/") {
		w.Header().Set("Content-Type", "application/json")
		w.WriteHeader(http.StatusUnauthorized)
		w.Write([]byte(`{"error":"unauthorized"}`))
		return
	}
	http.Redirect(w, r, webapp.LoginURL(r), http.StatusFound)
}

// NewAuthMiddleware returns either the Firebase JWT/Session middleware or the legacy cookie/bearer middleware.
func NewAuthMiddleware(cfg AuthConfig) func(http.Handler) http.Handler {
	if strings.ToLower(strings.TrimSpace(cfg.Mode)) != "firebase" {
		return CookieAuth
	}

	var lastUpsert sync.Map    // uid -> time.Time
	var migratedEmails sync.Map // lower(email) -> true
	const upsertInterval = 5 * time.Minute

	return func(next http.Handler) http.Handler {
		return http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
			if isPublicPath(r.URL.Path) || webapp.IsPublic(r) {
				next.ServeHTTP(w, r)
				return
			}
			if cfg.Verifier == nil {
				rejectUnauthorized(w, r)
				return
			}

			var claims *FirebaseClaims
			var err error
			authHeader := strings.TrimSpace(r.Header.Get("Authorization"))
			if len(authHeader) > 7 && strings.EqualFold(authHeader[:7], "Bearer ") {
				token := strings.TrimSpace(authHeader[7:])
				if token != "" {
					claims, err = cfg.Verifier.VerifyIDToken(r.Context(), token)
				} else {
					err = http.ErrNoCookie
				}
			} else if cookie, cErr := r.Cookie(FirebaseSessionCookieName); cErr == nil && cookie.Value != "" {
				claims, err = cfg.Verifier.VerifySessionCookie(r.Context(), cookie.Value)
			} else {
				err = http.ErrNoCookie
			}

			if err != nil || claims == nil || claims.UID == "" {
				rejectUnauthorized(w, r)
				return
			}

			if cfg.DB != nil {
				now := time.Now().UTC()
				needUpsert := true
				if prev, ok := lastUpsert.Load(claims.UID); ok {
					if prevTime, ok2 := prev.(time.Time); ok2 && now.Sub(prevTime) < upsertInterval {
						needUpsert = false
					}
				}
				if needUpsert {
					role := "user"
					if IsAdmin(claims.UID) {
						role = "admin"
					}
					if uErr := database.UpsertUser(cfg.DB, database.UserRecord{
						UID:         claims.UID,
						Email:       claims.Email,
						DisplayName: claims.DisplayName,
						Provider:    claims.Provider,
						Role:        role,
						LastSeenAt:  now.Format(time.RFC3339),
					}); uErr != nil {
						slog.Warn("auth.upsert_user_failed", "uid", claims.UID, "err", uErr)
					} else {
						lastUpsert.Store(claims.UID, now)
					}
				}

				if claims.EmailVerified && claims.Email != "" && len(cfg.LegacyOwnerMap) > 0 {
					lowerEmail := strings.ToLower(strings.TrimSpace(claims.Email))
					if _, done := migratedEmails.Load(lowerEmail); !done {
						if legacyOwner, mapped := cfg.LegacyOwnerMap[lowerEmail]; mapped {
							migrated, mErr := database.MigrateLegacyOwner(cfg.DB, legacyOwner, claims.UID)
							if mErr != nil {
								slog.Warn("auth.legacy_migration_failed", "legacy", legacyOwner, "uid", claims.UID, "err", mErr)
							} else {
								migratedEmails.Store(lowerEmail, true)
								if migrated {
									slog.Info("auth.legacy_migration_complete", "legacy", legacyOwner, "uid", claims.UID)
								}
							}
						}
					}
				}
			}

			ctx := context.WithValue(r.Context(), userContextKey, claims.UID)
			ctx = context.WithValue(ctx, claimsContextKey, claims)
			ctx = ai.WithOwner(ctx, claims.UID)
			next.ServeHTTP(w, r.WithContext(ctx))
		})
	}
}

func CookieAuth(next http.Handler) http.Handler {
	return http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		path := r.URL.Path

		// Public paths
		if isPublicPath(path) || webapp.IsPublic(r) {
			next.ServeHTTP(w, r)
			return
		}

		// Check Bearer token first (native mobile apps), then session cookie (web browser)
		var user string
		var ok bool
		if authHeader := strings.TrimSpace(r.Header.Get("Authorization")); len(authHeader) > 7 && strings.EqualFold(authHeader[:7], "Bearer ") {
			token := strings.TrimSpace(authHeader[7:])
			if token != "" {
				user, ok = VerifyValue(token)
			}
		}
		if !ok {
			if cookie, err := r.Cookie(cookieName); err == nil && cookie.Value != "" {
				user, ok = VerifyValue(cookie.Value)
			}
		}
		if !ok {
			rejectUnauthorized(w, r)
			return
		}

		// Inject user into context for both handlers and AI usage attribution
		ctx := context.WithValue(r.Context(), userContextKey, user)
		ctx = ai.WithOwner(ctx, user)
		next.ServeHTTP(w, r.WithContext(ctx))
	})
}

type contextKey string

const (
	userContextKey   contextKey = "user"
	claimsContextKey contextKey = "firebase_claims"
)

// WithUser returns a copy of ctx carrying the authenticated owner/UID.
func WithUser(ctx context.Context, user string) context.Context {
	return context.WithValue(ctx, userContextKey, user)
}

// UserFromContext returns the logged-in username or Firebase UID from request context.
func UserFromContext(r *http.Request) string {
	if v, ok := r.Context().Value(userContextKey).(string); ok {
		return v
	}
	return ""
}

// ClaimsFromContext returns verified Firebase claims if present on the request context.
func ClaimsFromContext(r *http.Request) *FirebaseClaims {
	if v, ok := r.Context().Value(claimsContextKey).(*FirebaseClaims); ok {
		return v
	}
	return nil
}
