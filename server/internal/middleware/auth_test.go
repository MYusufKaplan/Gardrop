package middleware

import (
	"encoding/json"
	"net/http"
	"net/http/httptest"
	"testing"
)

func TestCookieAuth_BearerAndCookieAndUnauthorized(t *testing.T) {
	t.Setenv("LANDING_DIR", "")
	protected := CookieAuth(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		w.Header().Set("Content-Type", "application/json")
		json.NewEncoder(w).Encode(map[string]string{"user": UserFromContext(r)})
	}))

	// 1. Valid Bearer token authenticates and sets context user.
	token := SignToken("yusuf")
	req := httptest.NewRequest(http.MethodGet, "/api/clothing", nil)
	req.Header.Set("Authorization", "Bearer "+token)
	rec := httptest.NewRecorder()
	protected.ServeHTTP(rec, req)
	if rec.Code != http.StatusOK {
		t.Fatalf("expected 200 with valid Bearer token, got %d", rec.Code)
	}
	var body map[string]string
	if err := json.Unmarshal(rec.Body.Bytes(), &body); err != nil || body["user"] != "yusuf" {
		t.Fatalf("expected user=yusuf, got %q (err=%v)", rec.Body.String(), err)
	}

	// 2. Invalid Bearer token on /api/* returns 401 JSON (not 302).
	badReq := httptest.NewRequest(http.MethodGet, "/api/clothing", nil)
	badReq.Header.Set("Authorization", "Bearer invalid.token")
	badRec := httptest.NewRecorder()
	protected.ServeHTTP(badRec, badReq)
	if badRec.Code != http.StatusUnauthorized {
		t.Fatalf("expected 401 with invalid Bearer token on /api/*, got %d", badRec.Code)
	}
	if ct := badRec.Header().Get("Content-Type"); ct != "application/json" {
		t.Fatalf("expected application/json Content-Type, got %q", ct)
	}

	// 3. Missing credentials on /api/* returns 401 JSON.
	noAuthAPI := httptest.NewRequest(http.MethodGet, "/api/clothing", nil)
	noAuthAPIRec := httptest.NewRecorder()
	protected.ServeHTTP(noAuthAPIRec, noAuthAPI)
	if noAuthAPIRec.Code != http.StatusUnauthorized {
		t.Fatalf("expected 401 with no credentials on /api/*, got %d", noAuthAPIRec.Code)
	}

	// 4. Missing cookie on browser path "/" still redirects 302 to /login.
	browserReq := httptest.NewRequest(http.MethodGet, "/", nil)
	browserRec := httptest.NewRecorder()
	protected.ServeHTTP(browserRec, browserReq)
	if browserRec.Code != http.StatusFound || browserRec.Header().Get("Location") != "/login" {
		t.Fatalf("expected 302 to /login on browser path, got %d location=%q", browserRec.Code, browserRec.Header().Get("Location"))
	}

	// 5. Valid session cookie still authenticates cleanly.
	cookieReq := httptest.NewRequest(http.MethodGet, "/api/profile", nil)
	cookieReq.AddCookie(&http.Cookie{Name: cookieName, Value: SignToken("yusra")})
	cookieRec := httptest.NewRecorder()
	protected.ServeHTTP(cookieRec, cookieReq)
	if cookieRec.Code != http.StatusOK {
		t.Fatalf("expected 200 with valid session cookie, got %d", cookieRec.Code)
	}
	if err := json.Unmarshal(cookieRec.Body.Bytes(), &body); err != nil || body["user"] != "yusra" {
		t.Fatalf("expected user=yusra from cookie, got %q (err=%v)", cookieRec.Body.String(), err)
	}
}
