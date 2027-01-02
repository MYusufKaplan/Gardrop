package main

import (
	"context"
	"net/http"
	"net/http/httptest"
	"net/url"
	"os"
	"path/filepath"
	"strings"
	"testing"

	"gardrop-server/internal/handlers"
	authmw "gardrop-server/internal/middleware"

	"github.com/go-chi/chi/v5"
)

// Session verification is the only Firebase operation these browser tests need.
type testIdentity struct{ authmw.IdentityClient }

func (testIdentity) VerifySessionCookie(_ context.Context, uid string) (*authmw.FirebaseClaims, error) {
	return &authmw.FirebaseClaims{UID: uid}, nil
}

func browserRouter(t *testing.T, mode string, landing bool) http.Handler {
	t.Helper()
	dir := t.TempDir()
	for file, body := range map[string]string{
		"site/privacy.html": "privacy", "site/terms.html": "terms", "site/delete-account.html": "delete-account",
		"landing/index.html": "landing", "landing/story/index.html": "story page",
		"landing/_l/app/index-SjP1ZqS2.js": "bundle", "landing/_l/intro/chair.webp": "poster",
		"web/index.html": "Flutter", "web/favicon.png": "icon", "web/main.dart.js": "dart",
		"web/assets/fonts/font.ttf": "font", "web/canvaskit/canvaskit.wasm": "wasm",
	} {
		name := filepath.Join(dir, file)
		if err := os.MkdirAll(filepath.Dir(name), 0755); err != nil {
			t.Fatal(err)
		}
		if err := os.WriteFile(name, []byte(body), 0644); err != nil {
			t.Fatal(err)
		}
	}
	landingDir := ""
	if landing {
		landingDir = filepath.Join(dir, "landing")
	}
	t.Setenv("LANDING_DIR", landingDir)
	t.Setenv("WEB_DIR", filepath.Join(dir, "web"))
	t.Setenv("SITE_DIR", filepath.Join(dir, "site"))
	t.Setenv("AUTH_MODE", mode)
	t.Setenv("ADMIN_USERS", "admin")
	t.Setenv("FIREBASE_WEB_CONFIG", `{"projectId":"test"}`)

	r := chi.NewRouter()
	h := handlers.New(nil, dir, nil)
	h.SetAuthMode(mode)
	h.SetIdentityClient(testIdentity{})
	r.Use(authmw.NewAuthMiddleware(authmw.AuthConfig{Mode: mode, Verifier: testIdentity{}}))
	registerRoutes(r, h, dir)
	return r
}

func request(r http.Handler, method, path, user string) *httptest.ResponseRecorder {
	req := httptest.NewRequest(method, path, nil)
	if user != "" {
		if authmw.AuthMode() == "firebase" {
			req.AddCookie(&http.Cookie{Name: authmw.FirebaseSessionCookieName, Value: user})
		} else {
			req.AddCookie(&http.Cookie{Name: "gardrop_session", Value: authmw.SignToken(user)})
		}
	}
	rec := httptest.NewRecorder()
	r.ServeHTTP(rec, req)
	return rec
}

func TestBrowserRoutes(t *testing.T) {
	for _, mode := range []string{"legacy", "firebase"} {
		t.Run(mode, func(t *testing.T) {
			r := browserRouter(t, mode, true)
			for path, want := range map[string]string{
				"/": "landing", "/story": "story page", "/atelier": "landing", "/fitting-rooms": "landing",
				"/should-i-buy": "landing", "/the-science": "landing", "/pricing": "landing", "/download": "landing",
				"/_l/app/index-SjP1ZqS2.js": "bundle", "/_l/intro/chair.webp": "poster",
				"/privacy": "privacy", "/privacy.html": "privacy", "/terms": "terms", "/terms.html": "terms",
				"/delete-account": "delete-account", "/delete-account.html": "delete-account",
				"/favicon.png": "icon", "/flutter_service_worker.js?v=old": "self.registration.unregister()",
				"/api/health": `{"status":"ok"}`, "/login": "Ruella",
			} {
				get := request(r, "GET", path, "")
				head := request(r, "HEAD", path, "")
				if get.Code != 200 || head.Code != 200 || !strings.Contains(get.Body.String(), want) {
					t.Errorf("public %s: GET %d %q, HEAD %d", path, get.Code, get.Body.String(), head.Code)
				}
			}
			for path, cache := range map[string]string{
				"/": "no-cache", "/story": "no-cache", "/flutter_service_worker.js": "no-store",
				"/_l/app/index-SjP1ZqS2.js": "immutable", "/_l/intro/chair.webp": "max-age=3600",
			} {
				if got := request(r, "GET", path, "").Header().Get("Cache-Control"); !strings.Contains(got, cache) {
					t.Errorf("%s: Cache-Control = %q", path, got)
				}
			}
			for _, path := range []string{"/app/", "/app/main.dart.js", "/admin", "/story/extra", "/main.dart.js", "/_lookalike"} {
				rec := request(r, "GET", path, "")
				if rec.Code != 302 || rec.Header().Get("Location") != "/login" {
					t.Errorf("expected login at %s, got %d %q", path, rec.Code, rec.Header().Get("Location"))
				}
			}
			for _, path := range []string{"/", "/story", "/_l/app/file.js"} {
				if rec := request(r, "POST", path, ""); rec.Code != 302 {
					t.Errorf("unexpected public POST %s: %d", path, rec.Code)
				}
			}
			if rec := request(r, "GET", "/api/me", ""); rec.Code != 401 {
				t.Errorf("anonymous API status = %d", rec.Code)
			}
			if rec := request(r, "GET", "/admin", "user"); rec.Code != 403 {
				t.Errorf("non-admin dashboard status = %d", rec.Code)
			}
			if rec := request(r, "GET", "/admin", "admin"); rec.Code != 200 {
				t.Errorf("admin dashboard status = %d", rec.Code)
			}
			if rec := request(r, "GET", "/app?lang=en", ""); rec.Code != 308 || rec.Header().Get("Location") != "/app/?lang=en" {
				t.Errorf("expected canonical /app/ redirect, got %d %s", rec.Code, rec.Header().Get("Location"))
			}
			for path, body := range map[string]string{
				"/": "landing", "/app/": "Flutter", "/app/main.dart.js": "dart",
				"/app/assets/fonts/font.ttf": "font", "/app/canvaskit/canvaskit.wasm": "wasm",
			} {
				rec := request(r, "GET", path, "admin")
				if rec.Code != 200 || rec.Body.String() != body {
					t.Errorf("admin %s: %d %q", path, rec.Code, rec.Body.String())
				}
			}
			for _, path := range []string{"/_l/", "/_l/../index.html", "/_l/%2e%2e/index.html", "/_l/missing.png"} {
				if rec := request(r, "GET", path, ""); rec.Code != 404 {
					t.Errorf("unexpected asset response %s: %d", path, rec.Code)
				}
			}
			for _, path := range []string{"/app/missing.js", "/app/assets/", "/app/assets/unknown", "/app/unknown", "/app/../site/privacy.html", "/unknown"} {
				if rec := request(r, "GET", path, "user"); rec.Code != 404 {
					t.Errorf("unexpected Flutter fallback %s: %d", path, rec.Code)
				}
			}
		})
	}
}

func TestLoginDestinations(t *testing.T) {
	for _, mode := range []string{"legacy", "firebase"} {
		t.Run(mode, func(t *testing.T) {
			r := browserRouter(t, mode, true)
			for _, route := range []string{"/wardrobe", "/outfits", "/stylist", "/stats", "/add", "/welcome", "/settings"} {
				for _, prefix := range []string{"", "/app"} {
					path := prefix + route + "?tab=blue%20jeans&lang=en"
					want := "/app/#" + route + "?tab=blue%20jeans&lang=en"
					login := request(r, "GET", path, "").Header().Get("Location")
					if !strings.HasPrefix(login, "/login?lang=en&next=") {
						t.Fatalf("anonymous %s: location %q", path, login)
					}
					for _, from := range []string{path, login} {
						if got := request(r, "GET", from, "user").Header().Get("Location"); got != want {
							t.Errorf("%s: got %q, want %q", from, got, want)
						}
					}
				}
			}
			for _, next := range []string{"", "https://example.org", "//example.org", "/admin", "/outfits/..", "/app/unknown", "/wardrobe?x=\n"} {
				login := "/login?next=" + url.QueryEscape(next)
				if got := request(r, "GET", login, "user").Header().Get("Location"); got != "/app/" {
					t.Errorf("invalid next %q redirected to %q", next, got)
				}
			}
			if got := request(r, "GET", "/login?next=/outfits", "admin").Header().Get("Location"); got != "/admin" {
				t.Errorf("admin redirected to %q", got)
			}
			if got := request(r, "GET", "/api/logout", "user").Header().Get("Location"); got != "/login" {
				t.Errorf("logout redirected to %q", got)
			}
			page := request(r, "GET", "/login?lang=en&next="+url.QueryEscape("/stats?detail=</script>"), "").Body.String()
			if !strings.Contains(page, `lang="en"`) || !strings.Contains(page, "/app/#/stats?detail=") || strings.Contains(page, "detail=</script>") {
				t.Errorf("unexpected English login page or unsafe script interpolation")
			}
		})
	}
}

func TestFirebaseLoginModes(t *testing.T) {
	r := browserRouter(t, "firebase", true)
	for path, words := range map[string][]string{
		"/login":                     {"Google ile Giriş Yap", "Kayıt ol", "ilk girişinde", "/login?mode=signup"},
		"/login?mode=signup":         {"Google ile Kayıt Ol", "Giriş yap", "ilk girişinde"},
		"/login?lang=en":             {"Sign in with Google", "Sign up", "first Google sign-in", "/login?lang=en&amp;mode=signup"},
		"/login?mode=signup&lang=en": {"Sign up with Google", "Sign in", "first Google sign-in", "/login?lang=en"},
	} {
		page := request(r, "GET", path, "").Body.String()
		for _, word := range append(words, "firebase.auth().signInWithPopup", "/api/session", `"projectId":"test"`, `"/app/"`, "/privacy", "/terms", "/delete-account") {
			if !strings.Contains(page, word) {
				t.Errorf("%s missing %q", path, word)
			}
		}
	}
	t.Setenv("FIREBASE_WEB_CONFIG", "")
	page := request(r, "GET", "/login", "").Body.String()
	if !strings.Contains(page, "null") || strings.Contains(page, "const firebaseConfig =  ||") {
		t.Error("missing Firebase configuration must render valid JavaScript")
	}
}

func TestOldDeploymentWithoutLanding(t *testing.T) {
	for _, mode := range []string{"legacy", "firebase"} {
		t.Run(mode, func(t *testing.T) {
			r := browserRouter(t, mode, false)
			for _, path := range []string{"/", "/story", "/_l/file.js", "/flutter_service_worker.js"} {
				if location := request(r, "GET", path, "").Header().Get("Location"); location != "/login" {
					t.Errorf("unprotected legacy route %s", path)
				}
			}
			if got := request(r, "GET", "/login?next=/wardrobe", "user").Header().Get("Location"); got != "/" {
				t.Errorf("legacy login redirected to %q", got)
			}
			if got := request(r, "GET", "/", "user").Body.String(); got != "Flutter" {
				t.Errorf("legacy root returned %q", got)
			}
			if got := request(r, "GET", "/", "admin").Header().Get("Location"); got != "/admin" {
				t.Errorf("legacy admin redirected to %q", got)
			}
		})
	}
}
