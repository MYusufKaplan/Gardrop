package handlers

import (
	"bytes"
	"encoding/json"
	"net/http"
	"net/http/httptest"
	"os"
	"path/filepath"
	"strings"
	"testing"
	"time"

	"gardrop-server/internal/ai"
	"gardrop-server/internal/database"
	authmw "gardrop-server/internal/middleware"
	"gardrop-server/internal/webapp"

	"github.com/go-chi/chi/v5"
)

func TestAnalyticsIngestSanitizationAndOptOut(t *testing.T) {
	db, err := database.Init(filepath.Join(t.TempDir(), "analytics.db"))
	if err != nil {
		t.Fatalf("init db: %v", err)
	}
	defer db.Close()

	h := New(db, t.TempDir(), nil)
	r := chi.NewRouter()
	r.Use(authmw.CookieAuth)
	r.Post("/api/analytics/events", h.IngestAnalyticsEventsAPI)
	r.Get("/api/profile", h.GetProfile)
	r.Put("/api/profile", h.UpdateProfile)

	tok := authmw.SignToken("u_alice")

	// Ingest event containing forbidden PII keys + invalid event name + client error
	body := `{
		"events": [
			{
				"eventName": "item_added",
				"category": "wardrobe",
				"platform": "ios",
				"locale": "tr",
				"screen": "add_item",
				"props": {
					"category": "Üst Giyim",
					"email": "secret@example.com",
					"password": "hunter2",
					"token": "abc",
					"notes": "private note",
					"is_wishlist": false
				}
			},
			{
				"eventName": "BAD NAME!",
				"category": "wardrobe"
			}
		],
		"errors": [
			{
				"platform": "ios",
				"appVersion": "1.0.1+2",
				"screen": "wardrobe",
				"errorType": "StateError",
				"message": "boom",
				"stackSnippet": "at foo.dart:12",
				"fatal": false
			}
		]
	}`
	req := httptest.NewRequest(http.MethodPost, "/api/analytics/events", bytes.NewBufferString(body))
	req.Header.Set("Authorization", "Bearer "+tok)
	rec := httptest.NewRecorder()
	r.ServeHTTP(rec, req)
	if rec.Code != http.StatusAccepted {
		t.Fatalf("expected 202, got %d: %s", rec.Code, rec.Body.String())
	}

	var evCount, errCount int
	db.QueryRow(`SELECT COUNT(*) FROM product_events WHERE owner = 'u_alice'`).Scan(&evCount)
	db.QueryRow(`SELECT COUNT(*) FROM client_errors WHERE owner = 'u_alice'`).Scan(&errCount)
	if evCount != 1 || errCount != 1 {
		t.Fatalf("expected 1 valid event & 1 error, got events=%d errors=%d", evCount, errCount)
	}

	var propsJSON string
	db.QueryRow(`SELECT props_json FROM product_events WHERE owner = 'u_alice'`).Scan(&propsJSON)
	for _, forbidden := range []string{"secret@example.com", "hunter2", "private note", `"email"`, `"password"`, `"token"`, `"notes"`} {
		if strings.Contains(propsJSON, forbidden) {
			t.Fatalf("forbidden PII %q leaked into props_json: %s", forbidden, propsJSON)
		}
	}
	if !strings.Contains(propsJSON, `"category":"Üst Giyim"`) {
		t.Fatalf("expected safe prop preserved, got %s", propsJSON)
	}

	// Update profile analyticsOptOut -> true and verify GET + suppression
	putReq := httptest.NewRequest(http.MethodPut, "/api/profile", bytes.NewBufferString(`{"analyticsOptOut":true}`))
	putReq.Header.Set("Authorization", "Bearer "+tok)
	putRec := httptest.NewRecorder()
	r.ServeHTTP(putRec, putReq)
	if putRec.Code != http.StatusOK || !strings.Contains(putRec.Body.String(), `"analyticsOptOut":true`) {
		t.Fatalf("expected opt-out persisted, got %d: %s", putRec.Code, putRec.Body.String())
	}

	getReq := httptest.NewRequest(http.MethodGet, "/api/profile", nil)
	getReq.Header.Set("Authorization", "Bearer "+tok)
	getRec := httptest.NewRecorder()
	r.ServeHTTP(getRec, getReq)
	if getRec.Code != http.StatusOK || !strings.Contains(getRec.Body.String(), `"analyticsOptOut":true`) {
		t.Fatalf("expected GET /api/profile analyticsOptOut=true, got %d: %s", getRec.Code, getRec.Body.String())
	}

	// Further event ingestion is skipped
	skipReq := httptest.NewRequest(http.MethodPost, "/api/analytics/events", bytes.NewBufferString(`{"events":[{"eventName":"outfit_created","category":"outfit"}]}`))
	skipReq.Header.Set("Authorization", "Bearer "+tok)
	skipRec := httptest.NewRecorder()
	r.ServeHTTP(skipRec, skipReq)
	if skipRec.Code != http.StatusAccepted || !strings.Contains(skipRec.Body.String(), `"skipped":true`) {
		t.Fatalf("expected skipped=true when opted out, got %d: %s", skipRec.Code, skipRec.Body.String())
	}
	db.QueryRow(`SELECT COUNT(*) FROM product_events WHERE owner = 'u_alice'`).Scan(&evCount)
	if evCount != 1 {
		t.Fatalf("expected no extra events stored after opt-out, got %d", evCount)
	}
}

func TestPublicAnalyticsAllowlistAndRateLimit(t *testing.T) {
	db, err := database.Init(filepath.Join(t.TempDir(), "pub.db"))
	if err != nil {
		t.Fatalf("init db: %v", err)
	}
	defer db.Close()

	// Reset global limiter buckets cleanly for test determinism
	publicLimiter = newIPRateLimiter(60, 3, time.Minute)
	t.Cleanup(func() { publicLimiter = newIPRateLimiter(60, 20, time.Minute) })

	h := New(db, t.TempDir(), nil)
	body := `{"events":[
		{"eventName":"landing_story_started","anonId":"a1","platform":"landing","utmSource":"ig","utmCampaign":"launch"},
		{"eventName":"item_added","anonId":"a1","platform":"ios"},
		{"eventName":"login_page_viewed","anonId":"a1","platform":"web"}
	]}`
	for i := 0; i < 3; i++ {
		req := httptest.NewRequest(http.MethodPost, "/api/analytics/public", bytes.NewBufferString(body))
		req.RemoteAddr = "198.51.100.42:1234"
		rec := httptest.NewRecorder()
		h.IngestPublicAnalyticsAPI(rec, req)
		if rec.Code != http.StatusAccepted {
			t.Fatalf("req %d expected 202, got %d", i, rec.Code)
		}
	}
	// 4th request exceeds burst=3 -> 429
	overReq := httptest.NewRequest(http.MethodPost, "/api/analytics/public", bytes.NewBufferString(body))
	overReq.RemoteAddr = "198.51.100.42:1234"
	overRec := httptest.NewRecorder()
	h.IngestPublicAnalyticsAPI(overRec, overReq)
	if overRec.Code != http.StatusTooManyRequests {
		t.Fatalf("expected 429 rate limited, got %d", overRec.Code)
	}

	var kept int
	db.QueryRow(`SELECT COUNT(*) FROM product_events WHERE event_name IN ('landing_story_started','login_page_viewed')`).Scan(&kept)
	if kept != 6 {
		t.Fatalf("expected 6 allowed public events across 3 requests, got %d", kept)
	}
	var blocked int
	db.QueryRow(`SELECT COUNT(*) FROM product_events WHERE event_name = 'item_added'`).Scan(&blocked)
	if blocked != 0 {
		t.Fatalf("expected non-allowlisted event rejected, got %d", blocked)
	}
}

func TestAdminProductAnalyticsAggregationExportAndAuth(t *testing.T) {
	t.Setenv("ADMIN_USERS", "")
	t.Setenv("GA4_MEASUREMENT_ID", "G-TEST12345")

	db, err := database.Init(filepath.Join(t.TempDir(), "agg.db"))
	if err != nil {
		t.Fatalf("init db: %v", err)
	}
	defer db.Close()

	now := time.Now().UTC()
	nowStr := now.Format(time.RFC3339)
	yesterdayStr := now.AddDate(0, 0, -1).Format(time.RFC3339)

	// Seed users, closet, outfit, calendar, AI usage, product events, errors
	seedStmts := []string{
		`INSERT INTO users (uid, email, display_name, provider, role, plan, created_at, last_seen_at) VALUES ('u1', 'u1@x.com', 'U1', 'google.com', 'user', 'plus', '` + yesterdayStr + `', '` + nowStr + `')`,
		`INSERT INTO users (uid, email, display_name, provider, role, plan, created_at, last_seen_at) VALUES ('u2', 'u2@x.com', 'U2', 'apple.com', 'user', 'free', '` + nowStr + `', '` + nowStr + `')`,
		`INSERT INTO clothing_items (uid, owner, name, imagePath, category, createdAt, updatedAt) VALUES ('c1','u1','A','p','Üst Giyim','` + nowStr + `','` + nowStr + `'), ('c2','u1','B','p','Alt Giyim','` + nowStr + `','` + nowStr + `'), ('c3','u1','C','p','Ayakkabı','` + nowStr + `','` + nowStr + `')`,
		`INSERT INTO outfits (uid, owner, name, clothingItemUids, createdAt, updatedAt) VALUES ('o1','u1','O1','c1,c2','` + nowStr + `','` + nowStr + `')`,
		`INSERT INTO calendar_entries (uid, owner, date, outfitUid, createdAt) VALUES ('cal1','u1','` + now.Format("2006-01-02") + `','o1','` + nowStr + `')`,
		`INSERT INTO subscription_entitlements (owner, plan, status, updated_at) VALUES ('u1','plus','active','` + nowStr + `')`,
		`INSERT INTO product_events (owner, anon_id, event_name, category, platform, locale, screen, props_json, created_at) VALUES ('u1','','screen_view','navigation','ios','tr','wardrobe','{"screen_name":"wardrobe","previous_duration_ms":4200}','` + nowStr + `')`,
		`INSERT INTO product_events (owner, anon_id, event_name, category, platform, locale, screen, props_json, created_at) VALUES ('u1','','paywall_viewed','billing','ios','tr','settings','{"kind":"plus","trigger_feature":"bulk_upload"}','` + nowStr + `')`,
		`INSERT INTO product_events (owner, anon_id, event_name, category, platform, locale, screen, props_json, created_at) VALUES ('u1','','purchase','billing','ios','tr','settings','{"product_id":"ruella_plus_monthly"}','` + nowStr + `')`,
		`INSERT INTO product_events (owner, anon_id, event_name, category, platform, locale, screen, props_json, utm_source, utm_medium, utm_campaign, referrer, created_at) VALUES ('','vis1','landing_story_started','acquisition','landing','en','/','{}','instagram','social','launch','instagram.com','` + nowStr + `')`,
		`INSERT INTO product_events (owner, anon_id, event_name, category, platform, locale, screen, props_json, utm_source, utm_medium, utm_campaign, referrer, created_at) VALUES ('','vis1','landing_story_completed','acquisition','landing','en','/','{}','instagram','social','launch','instagram.com','` + nowStr + `')`,
		`INSERT INTO product_events (owner, anon_id, event_name, category, platform, locale, screen, props_json, utm_source, utm_medium, utm_campaign, referrer, created_at) VALUES ('','vis1','landing_cta_clicked','acquisition','landing','en','/download','{"target":"app_store"}','instagram','social','launch','instagram.com','` + nowStr + `')`,
		`INSERT INTO client_errors (owner, platform, app_version, screen, error_type, message, fatal, created_at) VALUES ('u2','web','1.0.1+2','stats','TypeError','null ref',0,'` + nowStr + `')`,
	}
	for _, s := range seedStmts {
		if _, err := db.Exec(s); err != nil {
			t.Fatalf("seed failed: %v\nSQL: %s", err, s)
		}
	}
	RecordAIUsage(db, ai.UsageEvent{Owner: "u1", Feature: "auto_tag", Model: "gemini-3.5-flash-lite", Status: "ok", CreatedAt: now})

	h := New(db, t.TempDir(), nil)
	r := chi.NewRouter()
	r.Use(authmw.CookieAuth)
	r.With(authmw.RequireAdmin).Get("/api/admin/product-analytics", h.AdminProductAnalyticsAPI)
	r.With(authmw.RequireAdmin).Get("/api/admin/product-analytics/export", h.AdminProductAnalyticsExportAPI)

	// Non-admin -> 403
	userTok := authmw.SignToken("u1")
	for _, path := range []string{"/api/admin/product-analytics", "/api/admin/product-analytics/export"} {
		req := httptest.NewRequest(http.MethodGet, path, nil)
		req.Header.Set("Authorization", "Bearer "+userTok)
		rec := httptest.NewRecorder()
		r.ServeHTTP(rec, req)
		if rec.Code != http.StatusForbidden {
			t.Fatalf("expected 403 for non-admin on %s, got %d", path, rec.Code)
		}
	}

	// Admin JSON
	adminTok := authmw.SignToken("yusufadmin")
	req := httptest.NewRequest(http.MethodGet, "/api/admin/product-analytics?range=30d", nil)
	req.Header.Set("Authorization", "Bearer "+adminTok)
	rec := httptest.NewRecorder()
	r.ServeHTTP(rec, req)
	if rec.Code != http.StatusOK {
		t.Fatalf("expected 200, got %d: %s", rec.Code, rec.Body.String())
	}

	var resp adminProductAnalyticsResponse
	if err := json.Unmarshal(rec.Body.Bytes(), &resp); err != nil {
		t.Fatalf("decode: %v", err)
	}
	if !resp.GA4.Configured || resp.GA4.MeasurementID != "G-TEST12345" {
		t.Fatalf("unexpected GA4 status: %+v", resp.GA4)
	}
	if resp.Overview.TotalUsers != 2 || resp.Overview.DAU != 1 || resp.Overview.MAU != 1 {
		t.Fatalf("unexpected overview: %+v", resp.Overview)
	}
	if resp.Overview.TotalErrors != 1 || len(resp.ErrorSummary) != 1 {
		t.Fatalf("unexpected errors: total=%d summary=%+v", resp.Overview.TotalErrors, resp.ErrorSummary)
	}
	if len(resp.ActivationFunnel) != 7 || resp.ActivationFunnel[2].Users != 1 || resp.ActivationFunnel[6].Users != 1 {
		t.Fatalf("unexpected activation funnel: %+v", resp.ActivationFunnel)
	}
	if resp.LandingFunnel.UniqueVisitors != 1 || resp.LandingFunnel.StoryCompleted != 1 || resp.LandingFunnel.AppStoreClicks != 1 {
		t.Fatalf("unexpected landing funnel: %+v", resp.LandingFunnel)
	}
	if resp.MonetizationFunnel.PaywallViews != 1 || resp.MonetizationFunnel.Purchases != 1 {
		t.Fatalf("unexpected monetization funnel: %+v", resp.MonetizationFunnel)
	}
	if len(resp.Cohorts) == 0 || resp.Cohorts[0].Size != 2 {
		t.Fatalf("unexpected cohorts: %+v", resp.Cohorts)
	}

	// Admin CSV export
	csvReq := httptest.NewRequest(http.MethodGet, "/api/admin/product-analytics/export?range=30d", nil)
	csvReq.Header.Set("Authorization", "Bearer "+adminTok)
	csvRec := httptest.NewRecorder()
	r.ServeHTTP(csvRec, csvReq)
	if csvRec.Code != http.StatusOK || !strings.Contains(csvRec.Header().Get("Content-Type"), "text/csv") {
		t.Fatalf("expected CSV 200, got %d %q", csvRec.Code, csvRec.Header().Get("Content-Type"))
	}
	if !strings.Contains(csvRec.Body.String(), "feature_adoption") || !strings.Contains(csvRec.Body.String(), "ai:auto_tag") {
		t.Fatalf("CSV missing expected rows: %s", csvRec.Body.String())
	}
}

func TestDeleteAccountAnonymizesProductEventsAndErrors(t *testing.T) {
	db, err := database.Init(filepath.Join(t.TempDir(), "del.db"))
	if err != nil {
		t.Fatalf("init db: %v", err)
	}
	defer db.Close()

	uid := "uid_gone_99"
	db.Exec(`INSERT INTO users (uid, created_at, last_seen_at) VALUES (?, '2026-01-01', '2026-01-01')`, uid)
	db.Exec(`INSERT INTO product_events (owner, event_name, created_at) VALUES (?, 'item_added', '2026-01-01T00:00:00Z')`, uid)
	db.Exec(`INSERT INTO client_errors (owner, error_type, message, created_at) VALUES (?, 'Err', 'oops', '2026-01-01T00:00:00Z')`, uid)

	h := New(db, t.TempDir(), nil)
	req := httptest.NewRequest(http.MethodDelete, "/api/account", nil)
	req.Header.Set("X-Confirm-Delete", "DELETE")
	req = req.WithContext(authmw.WithUser(req.Context(), uid))
	rec := httptest.NewRecorder()
	h.DeleteAccount(rec, req)
	if rec.Code != http.StatusOK {
		t.Fatalf("expected 200, got %d: %s", rec.Code, rec.Body.String())
	}

	anon := anonymizeDeletedOwner(uid)
	var peRaw, peAnon, ceRaw, ceAnon int
	db.QueryRow(`SELECT COUNT(*) FROM product_events WHERE owner = ?`, uid).Scan(&peRaw)
	db.QueryRow(`SELECT COUNT(*) FROM product_events WHERE owner = ?`, anon).Scan(&peAnon)
	db.QueryRow(`SELECT COUNT(*) FROM client_errors WHERE owner = ?`, uid).Scan(&ceRaw)
	db.QueryRow(`SELECT COUNT(*) FROM client_errors WHERE owner = ?`, anon).Scan(&ceAnon)
	if peRaw != 0 || peAnon != 1 || ceRaw != 0 || ceAnon != 1 {
		t.Fatalf("expected anonymized rows, got peRaw=%d peAnon=%d ceRaw=%d ceAnon=%d", peRaw, peAnon, ceRaw, ceAnon)
	}
}

func TestServeHTMLWithAnalyticsInjection(t *testing.T) {
	dir := t.TempDir()
	htmlFile := filepath.Join(dir, "real.html")
	rawFile := filepath.Join(dir, "fixture.html")
	os.WriteFile(htmlFile, []byte("<!doctype html><html><head><title>Hi</title></head><body>ok</body></html>"), 0o644)
	os.WriteFile(rawFile, []byte("landing"), 0o644)

	// Without GA4 ID -> verbatim
	t.Setenv("GA4_MEASUREMENT_ID", "")
	t.Setenv("FIREBASE_WEB_CONFIG", "")
	rec1 := httptest.NewRecorder()
	webapp.ServeHTMLWithAnalytics(rec1, httptest.NewRequest(http.MethodGet, "/", nil), htmlFile, false)
	if strings.Contains(rec1.Body.String(), "googletagmanager") {
		t.Fatalf("did not expect gtag injection when GA4_MEASUREMENT_ID is unset")
	}

	// With GA4 ID -> injects privacy-first snippet into HTML, leaves bare fixture verbatim
	t.Setenv("GA4_MEASUREMENT_ID", "G-RUELLA99")
	rec2 := httptest.NewRecorder()
	webapp.ServeHTMLWithAnalytics(rec2, httptest.NewRequest(http.MethodGet, "/", nil), htmlFile, false)
	body2 := rec2.Body.String()
	for _, want := range []string{"G-RUELLA99", "googletagmanager.com/gtag/js?id=G-RUELLA99", "allow_google_signals:false", "allow_ad_personalization_signals:false", "anonymize_ip:true", "send_page_view:false"} {
		if !strings.Contains(body2, want) {
			t.Fatalf("missing %q in injected HTML: %s", want, body2)
		}
	}

	rec3 := httptest.NewRecorder()
	webapp.ServeHTMLWithAnalytics(rec3, httptest.NewRequest(http.MethodGet, "/", nil), rawFile, false)
	if rec3.Body.String() != "landing" {
		t.Fatalf("expected bare fixture untouched, got %q", rec3.Body.String())
	}
}

func TestLoginPageInjectsPrivacyFirstGA4(t *testing.T) {
	t.Setenv("GA4_MEASUREMENT_ID", "G-LOGIN123")
	t.Setenv("FIREBASE_WEB_CONFIG", `{"projectId":"ruella-test"}`)

	h := New(nil, t.TempDir(), nil)
	h.SetAuthMode("firebase")
	req := httptest.NewRequest(http.MethodGet, "/login?lang=en", nil)
	rec := httptest.NewRecorder()
	h.LoginPage(rec, req)

	if rec.Code != http.StatusOK {
		t.Fatalf("expected 200, got %d", rec.Code)
	}
	body := rec.Body.String()
	for _, want := range []string{
		`window.__RUELLA_GA_ID__="G-LOGIN123"`,
		`https://www.googletagmanager.com/gtag/js?id=G-LOGIN123`,
		`allow_google_signals:false`,
	} {
		if !strings.Contains(body, want) {
			t.Fatalf("login HTML missing %q", want)
		}
	}
}
