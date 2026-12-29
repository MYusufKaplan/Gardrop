package middleware

import (
	"context"
	"crypto/hmac"
	"crypto/sha256"
	"encoding/hex"
	"encoding/json"
	"net/http"
	"os"
	"strings"
	"time"

	"gardrop-server/internal/ai"
)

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

// IsAdmin returns true when user is listed in ADMIN_USERS (comma-separated).
// When ADMIN_USERS is unset/empty, it defaults strictly to "yusufadmin" (never "admin").
func IsAdmin(user string) bool {
	u := strings.ToLower(strings.TrimSpace(user))
	if u == "" {
		return false
	}
	raw := strings.TrimSpace(os.Getenv("ADMIN_USERS"))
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

func CookieAuth(next http.Handler) http.Handler {
	return http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		path := r.URL.Path

		// Public paths
		if path == "/api/health" ||
			path == "/login" ||
			path == "/api/login" ||
			path == "/api/logout" ||
			strings.HasPrefix(path, "/uploads/") {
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
			if strings.HasPrefix(path, "/api/") {
				w.Header().Set("Content-Type", "application/json")
				w.WriteHeader(http.StatusUnauthorized)
				w.Write([]byte(`{"error":"unauthorized"}`))
				return
			}
			http.Redirect(w, r, "/login", http.StatusFound)
			return
		}

		// Inject user into context for both handlers and AI usage attribution
		ctx := context.WithValue(r.Context(), userContextKey, user)
		ctx = ai.WithOwner(ctx, user)
		next.ServeHTTP(w, r.WithContext(ctx))
	})
}

type contextKey string

const userContextKey contextKey = "user"

// UserFromContext returns the logged-in username from request context.
func UserFromContext(r *http.Request) string {
	if v, ok := r.Context().Value(userContextKey).(string); ok {
		return v
	}
	return ""
}
