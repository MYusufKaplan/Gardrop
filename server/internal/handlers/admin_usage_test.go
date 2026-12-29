package handlers

import (
	"encoding/json"
	"net/http"
	"net/http/httptest"
	"path/filepath"
	"strings"
	"testing"
	"time"

	"gardrop-server/internal/ai"
	"gardrop-server/internal/database"
	authmw "gardrop-server/internal/middleware"

	"github.com/go-chi/chi/v5"
)

func TestIsAdminDefaultsAndEnv(t *testing.T) {
	t.Setenv("ADMIN_USERS", "")
	if !authmw.IsAdmin("yusufadmin") {
		t.Fatal("expected yusufadmin to be admin by default")
	}
	if !authmw.IsAdmin("YusufAdmin") {
		t.Fatal("expected case-insensitive admin check")
	}
	if authmw.IsAdmin("admin") {
		t.Fatal("default must NEVER grant admin role to generic 'admin' username")
	}
	if authmw.IsAdmin("yusra") {
		t.Fatal("expected yusra not to be admin")
	}

	t.Setenv("ADMIN_USERS", "ops_owner, yusufadmin ")
	if !authmw.IsAdmin("ops_owner") {
		t.Fatal("expected ops_owner to be admin via ADMIN_USERS")
	}
}

func TestAdminAIUsageRoutesAndAggregation(t *testing.T) {
	t.Setenv("ADMIN_USERS", "")
	dbPath := filepath.Join(t.TempDir(), "test.db")
	db, err := database.Init(dbPath)
	if err != nil {
		t.Fatalf("init db: %v", err)
	}
	defer db.Close()

	now := time.Now().UTC()
	prevMonth := now.AddDate(0, -1, 0)

	RecordAIUsage(db, ai.UsageEvent{
		Owner: "yusra", Feature: "mannequin", Model: "gemini-3.1-flash-image",
		Status: "ok", PromptImageTokens: 1120, OutputImageTokens: 1120,
		ImagesGenerated: 1, CostMicrosUSD: 67760, LatencyMs: 4200, CreatedAt: now,
	})
	RecordAIUsage(db, ai.UsageEvent{
		Owner: "yusra", Feature: "auto_tag", Model: "gemini-3.5-flash-lite",
		Status: "ok", PromptTextTokens: 500, OutputTextTokens: 200,
		CostMicrosUSD: 650, LatencyMs: 650, CreatedAt: now,
	})
	RecordAIUsage(db, ai.UsageEvent{
		Owner: "yusuf", Feature: "touch_up", Model: "gemini-3.1-flash-lite-image",
		Status: "error", LatencyMs: 1200, CostMicrosUSD: 0, CreatedAt: now,
	})
	RecordAIUsage(db, ai.UsageEvent{
		Owner: "yusra", Feature: "auto_tag", Model: "gemini-3.5-flash-lite",
		Status: "ok", PromptTextTokens: 400, OutputTextTokens: 100,
		CostMicrosUSD: 370, LatencyMs: 500, CreatedAt: prevMonth,
	})

	h := New(db, t.TempDir(), nil)
	r := chi.NewRouter()
	r.Use(authmw.CookieAuth)
	r.With(authmw.RequireAdmin).Get("/api/admin/ai-usage", h.AdminAIUsageAPI)
	r.With(authmw.RequireAdmin).Get("/admin", h.AdminDashboardPage)

	// Non-admin rejected with 403 on both API and HTML dashboard
	yusraToken := authmw.SignToken("yusra")
	for _, path := range []string{"/api/admin/ai-usage", "/admin"} {
		req := httptest.NewRequest(http.MethodGet, path, nil)
		req.Header.Set("Authorization", "Bearer "+yusraToken)
		rec := httptest.NewRecorder()
		r.ServeHTTP(rec, req)
		if rec.Code != http.StatusForbidden {
			t.Fatalf("expected 403 for yusra on %s, got %d", path, rec.Code)
		}
	}

	// Admin gets 200 JSON with current month aggregation
	adminToken := authmw.SignToken("yusufadmin")
	req := httptest.NewRequest(http.MethodGet, "/api/admin/ai-usage?range=month&month="+now.Format("2006-01"), nil)
	req.Header.Set("Authorization", "Bearer "+adminToken)
	rec := httptest.NewRecorder()
	r.ServeHTTP(rec, req)
	if rec.Code != http.StatusOK {
		t.Fatalf("expected 200 for yusufadmin, got %d: %s", rec.Code, rec.Body.String())
	}

	var resp adminAIUsageResponse
	if err := json.Unmarshal(rec.Body.Bytes(), &resp); err != nil {
		t.Fatalf("decode response: %v", err)
	}
	if resp.Summary.TotalCalls != 3 {
		t.Fatalf("expected 3 calls in current month, got %d", resp.Summary.TotalCalls)
	}
	if resp.Summary.ErrorCalls != 1 {
		t.Fatalf("expected 1 error call, got %d", resp.Summary.ErrorCalls)
	}
	if resp.Summary.TotalCostMicros != 68410 {
		t.Fatalf("expected 68410 micros, got %d", resp.Summary.TotalCostMicros)
	}
	if len(resp.ByUser) != 2 || resp.ByUser[0].Owner != "yusra" {
		t.Fatalf("expected yusra ranked #1, got %+v", resp.ByUser)
	}
	if resp.ByUser[0].TopFeature != "mannequin" {
		t.Fatalf("expected top feature mannequin, got %s", resp.ByUser[0].TopFeature)
	}
	if len(resp.ByFeature) != 3 || resp.ByFeature[0].Feature != "mannequin" {
		t.Fatalf("expected mannequin top feature, got %+v", resp.ByFeature)
	}

	// Admin gets 200 HTML dashboard
	htmlReq := httptest.NewRequest(http.MethodGet, "/admin", nil)
	htmlReq.Header.Set("Authorization", "Bearer "+adminToken)
	htmlRec := httptest.NewRecorder()
	r.ServeHTTP(htmlRec, htmlReq)
	if htmlRec.Code != http.StatusOK || !strings.Contains(htmlRec.Body.String(), "Ruella · Maliyet") {
		t.Fatalf("expected 200 HTML dashboard, got %d", htmlRec.Code)
	}
}
