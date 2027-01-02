package middleware

import (
	"context"
	"crypto"
	"crypto/rand"
	"crypto/rsa"
	"crypto/sha256"
	"crypto/x509"
	"crypto/x509/pkix"
	"encoding/base64"
	"encoding/json"
	"encoding/pem"
	"math/big"
	"net/http"
	"net/http/httptest"
	"path/filepath"
	"testing"
	"time"

	"gardrop-server/internal/ai"
	"gardrop-server/internal/database"
)

func makeTestRSAAndCertPEM(t *testing.T, now time.Time) (*rsa.PrivateKey, string) {
	t.Helper()
	key, err := rsa.GenerateKey(rand.Reader, 2048)
	if err != nil {
		t.Fatalf("generate rsa key: %v", err)
	}
	tmpl := &x509.Certificate{
		SerialNumber: big.NewInt(1),
		Subject:      pkix.Name{CommonName: "ruella-test-cert"},
		NotBefore:    now.Add(-time.Hour),
		NotAfter:     now.Add(24 * time.Hour),
		KeyUsage:     x509.KeyUsageDigitalSignature,
	}
	der, err := x509.CreateCertificate(rand.Reader, tmpl, tmpl, &key.PublicKey, key)
	if err != nil {
		t.Fatalf("create cert: %v", err)
	}
	certPEM := pem.EncodeToMemory(&pem.Block{Type: "CERTIFICATE", Bytes: der})
	return key, string(certPEM)
}

func signTestJWT(t *testing.T, key *rsa.PrivateKey, alg, kid string, claims map[string]any) string {
	t.Helper()
	headerBytes, _ := json.Marshal(map[string]string{"alg": alg, "kid": kid, "typ": "JWT"})
	payloadBytes, _ := json.Marshal(claims)
	h := base64.RawURLEncoding.EncodeToString(headerBytes)
	p := base64.RawURLEncoding.EncodeToString(payloadBytes)
	signingInput := h + "." + p
	digest := sha256.Sum256([]byte(signingInput))
	sig, err := rsa.SignPKCS1v15(rand.Reader, key, crypto.SHA256, digest[:])
	if err != nil {
		t.Fatalf("sign jwt: %v", err)
	}
	return signingInput + "." + base64.RawURLEncoding.EncodeToString(sig)
}

func newTestFirebaseClient(t *testing.T, projectID string, now time.Time) (*FirebaseClient, *rsa.PrivateKey, *httptest.Server) {
	t.Helper()
	key, certPEM := makeTestRSAAndCertPEM(t, now)
	srv := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		w.Header().Set("Content-Type", "application/json")
		w.Header().Set("Cache-Control", "public, max-age=3600")
		json.NewEncoder(w).Encode(map[string]string{"test-kid-1": certPEM})
	}))
	client := NewFirebaseClient(projectID)
	client.idTokenCertURL = srv.URL + "/id-certs"
	client.sessionCookieCertURL = srv.URL + "/session-certs"
	client.now = func() time.Time { return now }
	return client, key, srv
}

func TestFirebaseMiddleware_IDTokenAndRejections(t *testing.T) {
	t.Setenv("AUTH_MODE", "firebase")
	t.Setenv("FIREBASE_PROJECT_ID", "ruella-prod")

	now := time.Now().UTC().Truncate(time.Second)
	fbClient, key, srv := newTestFirebaseClient(t, "ruella-prod", now)
	defer srv.Close()

	db, err := database.Init(filepath.Join(t.TempDir(), "test.db"))
	if err != nil {
		t.Fatalf("init db: %v", err)
	}
	defer db.Close()

	mw := NewAuthMiddleware(AuthConfig{
		Mode:     "firebase",
		Verifier: fbClient,
		DB:       db,
	})
	handler := mw(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		json.NewEncoder(w).Encode(map[string]string{
			"uid":     UserFromContext(r),
			"aiOwner": ai.OwnerFromContext(r.Context()),
		})
	}))

	baseClaims := func() map[string]any {
		return map[string]any{
			"aud":            "ruella-prod",
			"iss":            "https://securetoken.google.com/ruella-prod",
			"sub":            "fb-uid-123",
			"iat":            now.Unix() - 60,
			"exp":            now.Unix() + 3600,
			"auth_time":      now.Unix() - 60,
			"email":          "user@example.com",
			"email_verified": true,
			"name":           "Ruella Tester",
			"firebase":       map[string]any{"sign_in_provider": "google.com"},
		}
	}

	// 1. Valid ID token passes, injects uid + aiOwner, and upserts users row.
	validTok := signTestJWT(t, key, "RS256", "test-kid-1", baseClaims())
	req := httptest.NewRequest(http.MethodGet, "/api/me", nil)
	req.Header.Set("Authorization", "Bearer "+validTok)
	rec := httptest.NewRecorder()
	handler.ServeHTTP(rec, req)
	if rec.Code != http.StatusOK {
		t.Fatalf("expected 200 for valid idToken, got %d: %s", rec.Code, rec.Body.String())
	}
	var got map[string]string
	if err := json.Unmarshal(rec.Body.Bytes(), &got); err != nil {
		t.Fatalf("decode response: %v", err)
	}
	if got["uid"] != "fb-uid-123" || got["aiOwner"] != "fb-uid-123" {
		t.Fatalf("unexpected context values: %+v", got)
	}
	u, err := database.GetUser(db, "fb-uid-123")
	if err != nil || u == nil {
		t.Fatalf("expected upserted user record, got user=%+v err=%v", u, err)
	}
	if u.Email != "user@example.com" || u.DisplayName != "Ruella Tester" || u.Provider != "google.com" {
		t.Fatalf("unexpected user fields: %+v", u)
	}

	// 2. Expired token -> 401
	expired := baseClaims()
	expired["exp"] = now.Unix() - 5
	badCases := []struct {
		name  string
		token string
	}{
		{"expired", signTestJWT(t, key, "RS256", "test-kid-1", expired)},
		{"wrong_aud", func() string {
			c := baseClaims()
			c["aud"] = "tabak-d8490"
			return signTestJWT(t, key, "RS256", "test-kid-1", c)
		}()},
		{"wrong_iss", func() string {
			c := baseClaims()
			c["iss"] = "https://securetoken.google.com/tabak-d8490"
			return signTestJWT(t, key, "RS256", "test-kid-1", c)
		}()},
		{"tampered_sig", validTok[:len(validTok)-4] + "AAAA"},
		{"non_rs256_alg", signTestJWT(t, key, "HS256", "test-kid-1", baseClaims())},
	}

	for _, tc := range badCases {
		t.Run(tc.name, func(t *testing.T) {
			r := httptest.NewRequest(http.MethodGet, "/api/clothing", nil)
			r.Header.Set("Authorization", "Bearer "+tc.token)
			rr := httptest.NewRecorder()
			handler.ServeHTTP(rr, r)
			if rr.Code != http.StatusUnauthorized {
				t.Fatalf("%s: expected 401, got %d", tc.name, rr.Code)
			}
		})
	}

	// 3. Valid ruella_session cookie authenticates browser route; missing cookie redirects to /login.
	sessionClaims := map[string]any{
		"aud":       "ruella-prod",
		"iss":       "https://session.firebase.google.com/ruella-prod",
		"sub":       "fb-admin-99",
		"iat":       now.Unix() - 60,
		"exp":       now.Unix() + 3600,
		"auth_time": now.Unix() - 60,
		"email":     "admin@example.com",
	}
	sessTok := signTestJWT(t, key, "RS256", "test-kid-1", sessionClaims)
	browserOK := httptest.NewRequest(http.MethodGet, "/admin", nil)
	browserOK.AddCookie(&http.Cookie{Name: FirebaseSessionCookieName, Value: sessTok})
	browserOKRec := httptest.NewRecorder()
	handler.ServeHTTP(browserOKRec, browserOK)
	if browserOKRec.Code != http.StatusOK {
		t.Fatalf("expected 200 with valid session cookie, got %d", browserOKRec.Code)
	}

	browserMissing := httptest.NewRequest(http.MethodGet, "/admin", nil)
	browserMissingRec := httptest.NewRecorder()
	handler.ServeHTTP(browserMissingRec, browserMissing)
	if browserMissingRec.Code != http.StatusFound || browserMissingRec.Header().Get("Location") != "/login" {
		t.Fatalf("expected 302 /login without cookie, got %d loc=%q", browserMissingRec.Code, browserMissingRec.Header().Get("Location"))
	}

	// 4. Public legal pages and favicon bypass auth in firebase mode.
	for _, pubPath := range []string{"/privacy", "/privacy.html", "/terms", "/terms.html", "/delete-account", "/delete-account.html", "/favicon.png"} {
		pubReq := httptest.NewRequest(http.MethodGet, pubPath, nil)
		pubRec := httptest.NewRecorder()
		handler.ServeHTTP(pubRec, pubReq)
		if pubRec.Code != http.StatusOK {
			t.Fatalf("expected public path %s to return 200 without auth, got %d", pubPath, pubRec.Code)
		}
	}
}

func TestIsAdmin_FirebaseModeFailsClosed(t *testing.T) {
	t.Setenv("AUTH_MODE", "firebase")
	t.Setenv("ADMIN_USERS", "")

	if IsAdmin("yusufadmin") {
		t.Fatal("firebase mode must NOT default yusufadmin to admin when ADMIN_USERS is empty")
	}
	if IsAdmin("any-uid") {
		t.Fatal("firebase mode must fail closed when ADMIN_USERS is empty")
	}

	t.Setenv("ADMIN_USERS", "uid_Admin_01, uid_Ops_02")
	if !IsAdmin("uid_Admin_01") {
		t.Fatal("expected exact UID match to grant admin")
	}
	if IsAdmin("uid_admin_01") {
		t.Fatal("firebase UID matching must be case-sensitive")
	}
	if IsAdmin("uid_user_99") {
		t.Fatal("non-listed UID must not be admin")
	}
}

func TestFirebaseMiddleware_LegacyOwnerMigrationAndUnverifiedGuard(t *testing.T) {
	t.Setenv("AUTH_MODE", "firebase")
	t.Setenv("FIREBASE_PROJECT_ID", "ruella-prod")

	now := time.Now().UTC().Truncate(time.Second)
	fbClient, key, srv := newTestFirebaseClient(t, "ruella-prod", now)
	defer srv.Close()

	db, err := database.Init(filepath.Join(t.TempDir(), "test.db"))
	if err != nil {
		t.Fatalf("init db: %v", err)
	}
	defer db.Close()

	// Seed legacy 'yusra' data across all 8 tables plus a duplicate custom_color on target UID.
	stmts := []string{
		`INSERT INTO clothing_items (uid, owner, name, imagePath, category, createdAt, updatedAt) VALUES ('c1', 'yusra', 'Trençkot', 'old1.jpg', 'Dış Giyim', '2026-01-01', '2026-01-01')`,
		`INSERT INTO outfits (uid, owner, name, clothingItemUids, createdAt, updatedAt) VALUES ('o1', 'yusra', 'Sonbahar', 'c1', '2026-01-01', '2026-01-01')`,
		`INSERT INTO calendar_entries (uid, owner, date, outfitUid, createdAt) VALUES ('cal1', 'yusra', '2026-01-02', 'o1', '2026-01-01')`,
		`INSERT INTO custom_colors (owner, name, hex) VALUES ('yusra', 'Kiremit', '#B5654D'), ('yusra', 'Adaçayı', '#7A8C78')`,
		`INSERT INTO custom_colors (owner, name, hex) VALUES ('uid-yusra-fb', 'Kiremit', '#B5654D')`,
		`INSERT INTO custom_patterns (owner, name) VALUES ('yusra', 'Balıksırtı')`,
		`INSERT INTO custom_categories (owner, name) VALUES ('yusra', 'Şal')`,
		`INSERT INTO user_settings (owner, gender, updatedAt) VALUES ('yusra', 'women', '2026-01-01')`,
		`INSERT INTO user_settings (owner, gender, updatedAt) VALUES ('uid-yusra-fb', 'men', '2026-01-02')`,
		`INSERT INTO ai_usage_events (owner, feature, model, status, cost_micros_usd, created_at) VALUES ('yusra', 'auto_tag', 'gemini-3.5-flash-lite', 'ok', 500, '2026-01-01T00:00:00Z')`,
	}
	for _, s := range stmts {
		if _, err := db.Exec(s); err != nil {
			t.Fatalf("seed stmt %q: %v", s, err)
		}
	}

	mw := NewAuthMiddleware(AuthConfig{
		Mode:           "firebase",
		Verifier:       fbClient,
		DB:             db,
		LegacyOwnerMap: ParseLegacyOwnerMap("Yusra@Example.com=yusra"),
	})
	handler := mw(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		w.WriteHeader(http.StatusOK)
	}))

	// 1. Unverified email MUST NOT trigger migration.
	unverifiedTok := signTestJWT(t, key, "RS256", "test-kid-1", map[string]any{
		"aud":            "ruella-prod",
		"iss":            "https://securetoken.google.com/ruella-prod",
		"sub":            "uid-yusra-fb",
		"iat":            now.Unix() - 10,
		"exp":            now.Unix() + 3600,
		"auth_time":      now.Unix() - 10,
		"email":          "yusra@example.com",
		"email_verified": false,
	})
	req1 := httptest.NewRequest(http.MethodGet, "/api/clothing", nil)
	req1.Header.Set("Authorization", "Bearer "+unverifiedTok)
	rec1 := httptest.NewRecorder()
	handler.ServeHTTP(rec1, req1)
	if rec1.Code != http.StatusOK {
		t.Fatalf("expected 200, got %d", rec1.Code)
	}
	var legacyCount int
	db.QueryRow(`SELECT COUNT(*) FROM clothing_items WHERE owner = 'yusra'`).Scan(&legacyCount)
	if legacyCount != 1 {
		t.Fatalf("unverified email must not migrate legacy rows, got legacyCount=%d", legacyCount)
	}

	// 2. Verified email migrates all 8 tables atomically and handles duplicate custom_colors + user_settings.
	verifiedTok := signTestJWT(t, key, "RS256", "test-kid-1", map[string]any{
		"aud":            "ruella-prod",
		"iss":            "https://securetoken.google.com/ruella-prod",
		"sub":            "uid-yusra-fb",
		"iat":            now.Unix() - 10,
		"exp":            now.Unix() + 3600,
		"auth_time":      now.Unix() - 10,
		"email":          "yusra@example.com",
		"email_verified": true,
	})
	req2 := httptest.NewRequest(http.MethodGet, "/api/clothing", nil)
	req2.Header.Set("Authorization", "Bearer "+verifiedTok)
	rec2 := httptest.NewRecorder()
	handler.ServeHTTP(rec2, req2)
	if rec2.Code != http.StatusOK {
		t.Fatalf("expected 200, got %d", rec2.Code)
	}

	for _, tbl := range []string{"clothing_items", "outfits", "calendar_entries", "custom_patterns", "custom_categories", "ai_usage_events"} {
		var oldN, newN int
		db.QueryRow("SELECT COUNT(*) FROM "+tbl+" WHERE owner = 'yusra'").Scan(&oldN)
		db.QueryRow("SELECT COUNT(*) FROM "+tbl+" WHERE owner = 'uid-yusra-fb'").Scan(&newN)
		if oldN != 0 || newN != 1 {
			t.Fatalf("table %s migration mismatch: old=%d new=%d", tbl, oldN, newN)
		}
	}
	var colorOld, colorNew int
	db.QueryRow("SELECT COUNT(*) FROM custom_colors WHERE owner = 'yusra'").Scan(&colorOld)
	db.QueryRow("SELECT COUNT(*) FROM custom_colors WHERE owner = 'uid-yusra-fb'").Scan(&colorNew)
	if colorOld != 0 || colorNew != 2 {
		t.Fatalf("custom_colors duplicate merge mismatch: old=%d new=%d", colorOld, colorNew)
	}
	var gender string
	db.QueryRow("SELECT gender FROM user_settings WHERE owner = 'uid-yusra-fb'").Scan(&gender)
	if gender != "women" {
		t.Fatalf("expected legacy user_settings gender=women, got %q", gender)
	}

	// 3. Re-running MigrateLegacyOwner is idempotent.
	migratedAgain, err := database.MigrateLegacyOwner(db, "yusra", "uid-someone-else")
	if err != nil || migratedAgain {
		t.Fatalf("expected idempotent no-op, got migrated=%v err=%v", migratedAgain, err)
	}
	_ = context.Background()
}
