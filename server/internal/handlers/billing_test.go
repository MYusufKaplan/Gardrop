package handlers

import (
	"bytes"
	"context"
	"encoding/json"
	"fmt"
	"net/http"
	"net/http/httptest"
	"os"
	"path/filepath"
	"testing"
	"time"

	"gardrop-server/internal/ai"
	"gardrop-server/internal/billing"
	"gardrop-server/internal/database"
	authmw "gardrop-server/internal/middleware"
)

func newBillingTestHandler(t *testing.T, mode string) (*Handler, string) {
	t.Helper()
	tmp := t.TempDir()
	db, err := database.Init(filepath.Join(tmp, "billing.db"))
	if err != nil {
		t.Fatal(err)
	}
	t.Cleanup(func() { _ = db.Close() })

	uploadsDir := filepath.Join(tmp, "uploads")
	_ = os.MkdirAll(uploadsDir, 0755)
	// Minimal valid JPEG file header so readUploadedImage succeeds
	imgBytes := []byte{0xFF, 0xD8, 0xFF, 0xE0, 0x00, 0x10, 'J', 'F', 'I', 'F', 0x00, 0x01, 0x01, 0x00, 0x00, 0x01, 0x00, 0x01, 0x00, 0x00, 0xFF, 0xD9}
	_ = os.WriteFile(filepath.Join(uploadsDir, "sample.jpg"), imgBytes, 0644)

	t.Setenv("VERTEX_PROJECT", "test-proj")
	gemini := ai.NewGeminiClient()
	h := New(db, uploadsDir, gemini)
	h.SetBilling(billing.NewEngineWithConfig(db, billing.Config{
		Mode:          mode,
		ClaimHashSalt: "http-test-salt",
		Now:           func() time.Time { return time.Date(2026, 12, 29, 12, 0, 0, 0, time.UTC) },
	}))
	return h, uploadsDir
}

func withAuthUser(req *http.Request, uid string) *http.Request {
	return req.WithContext(authmw.WithUser(req.Context(), uid))
}

func TestBillingStatusAndWebhookHTTP(t *testing.T) {
	h, _ := newBillingTestHandler(t, billing.ModeOn)

	// 1. GET /api/billing/status grants +2 signup welcome credits
	req := withAuthUser(httptest.NewRequest(http.MethodGet, "/api/billing/status", nil), "u-http")
	rr := httptest.NewRecorder()
	h.BillingStatusAPI(rr, req)
	if rr.Code != http.StatusOK {
		t.Fatalf("status=%d body=%s", rr.Code, rr.Body.String())
	}
	var st billing.BillingStatus
	if err := json.Unmarshal(rr.Body.Bytes(), &st); err != nil {
		t.Fatal(err)
	}
	if st.TotalCredits != 2 || st.Plan != "free" || st.BulkUploadAllowed {
		t.Fatalf("unexpected status: %+v", st)
	}

	// 2. Play RTDN fails closed 503 when token unset, 401 on wrong token, 204 on testNotification
	t.Setenv("PLAY_RTDN_PUSH_TOKEN", "")
	rr = httptest.NewRecorder()
	h.PlayRTDNWebhookAPI(rr, httptest.NewRequest(http.MethodPost, "/api/billing/play/rtdn", bytes.NewBufferString(`{}`)))
	if rr.Code != http.StatusServiceUnavailable {
		t.Fatalf("expected 503 without RTDN token, got %d", rr.Code)
	}

	t.Setenv("PLAY_RTDN_PUSH_TOKEN", "rtdn-secret")
	rr = httptest.NewRecorder()
	h.PlayRTDNWebhookAPI(rr, httptest.NewRequest(http.MethodPost, "/api/billing/play/rtdn?token=wrong", bytes.NewBufferString(`{}`)))
	if rr.Code != http.StatusUnauthorized {
		t.Fatalf("expected 401 for wrong RTDN token, got %d", rr.Code)
	}

	rtdnBody := `{"message":{"messageId":"m1","data":"eyJwYWNrYWdlTmFtZSI6ImFwcC5ydWVsbGEubW9iaWxlIiwidGVzdE5vdGlmaWNhdGlvbiI6eyJ2ZXJzaW9uIjoiMS4wIn19"}}`
	rr = httptest.NewRecorder()
	h.PlayRTDNWebhookAPI(rr, httptest.NewRequest(http.MethodPost, "/api/billing/play/rtdn?token=rtdn-secret", bytes.NewBufferString(rtdnBody)))
	if rr.Code != http.StatusNoContent {
		t.Fatalf("expected 204 for valid RTDN testNotification, got %d: %s", rr.Code, rr.Body.String())
	}

	// 3. Apple Notifications returns 200 on unreadable/empty body
	rr = httptest.NewRecorder()
	h.AppleNotificationsAPI(rr, httptest.NewRequest(http.MethodPost, "/api/billing/apple/notifications", bytes.NewBufferString(`{"signedPayload":""}`)))
	if rr.Code != http.StatusOK {
		t.Fatalf("expected 200 on empty apple notification, got %d", rr.Code)
	}

	// 4. Daily BillingSync fails closed 503 / 401 / 200
	t.Setenv("BILLING_SYNC_SECRET", "")
	rr = httptest.NewRecorder()
	h.BillingSyncAPI(rr, httptest.NewRequest(http.MethodPost, "/api/internal/billing-sync", nil))
	if rr.Code != http.StatusServiceUnavailable {
		t.Fatalf("expected 503 without sync secret, got %d", rr.Code)
	}
	t.Setenv("BILLING_SYNC_SECRET", "sync-secret")
	badSync := httptest.NewRequest(http.MethodPost, "/api/internal/billing-sync", nil)
	badSync.Header.Set("Authorization", "Bearer nope")
	rr = httptest.NewRecorder()
	h.BillingSyncAPI(rr, badSync)
	if rr.Code != http.StatusUnauthorized {
		t.Fatalf("expected 401 for wrong sync secret, got %d", rr.Code)
	}
	okSync := httptest.NewRequest(http.MethodPost, "/api/internal/billing-sync", nil)
	okSync.Header.Set("Authorization", "Bearer sync-secret")
	rr = httptest.NewRecorder()
	h.BillingSyncAPI(rr, okSync)
	if rr.Code != http.StatusOK {
		t.Fatalf("expected 200 for valid sync, got %d: %s", rr.Code, rr.Body.String())
	}

	// 5. Admin grant complimentary Plus + check /api/admin/ai-usage billing block
	grantBody := `{"owner":"u-http","monthlyDelta":5,"packDelta":0,"complimentaryPlus":true,"note":"vip"}`
	gReq := withAuthUser(httptest.NewRequest(http.MethodPost, "/api/admin/credits/grant", bytes.NewBufferString(grantBody)), "admin")
	rr = httptest.NewRecorder()
	h.AdminGrantCreditsAPI(rr, gReq)
	if rr.Code != http.StatusOK {
		t.Fatalf("admin grant failed: %d %s", rr.Code, rr.Body.String())
	}

	rr = httptest.NewRecorder()
	h.AdminAIUsageAPI(rr, withAuthUser(httptest.NewRequest(http.MethodGet, "/api/admin/ai-usage", nil), "admin"))
	if rr.Code != http.StatusOK {
		t.Fatalf("admin usage failed: %d %s", rr.Code, rr.Body.String())
	}
	var usageResp adminAIUsageResponse
	_ = json.Unmarshal(rr.Body.Bytes(), &usageResp)
	if usageResp.Billing == nil || usageResp.Billing.ComplimentaryPlusUsers != 1 || usageResp.Billing.TotalCreditLiabilityCount != 7 {
		t.Fatalf("unexpected admin billing summary: %+v", usageResp.Billing)
	}
}

func TestCreateClothingWelcomeBonusAndDeleteAntiFarming(t *testing.T) {
	h, _ := newBillingTestHandler(t, billing.ModeOn)

	_ = database.UpsertUser(h.db, database.UserRecord{
		UID:   "u-drip",
		Email: "drip@example.com",
	})

	for i := 1; i <= 3; i++ {
		payload := fmt.Sprintf(`{"uid":"it-%d","name":"Shirt %d","imagePath":"","category":"Üst Giyim","isArchived":0,"createdAt":"2026-12-29T12:00:00Z","updatedAt":"2026-12-29T12:00:00Z"}`, i, i)
		req := withAuthUser(httptest.NewRequest(http.MethodPost, "/api/clothing/", bytes.NewBufferString(payload)), "u-drip")
		rr := httptest.NewRecorder()
		h.CreateClothing(rr, req)
		if rr.Code != http.StatusCreated {
			t.Fatalf("create %d failed: %d %s", i, rr.Code, rr.Body.String())
		}
		var created ClothingItem
		_ = json.Unmarshal(rr.Body.Bytes(), &created)
		if i == 3 && !created.WelcomeBonusUnlocked {
			t.Fatalf("expected welcomeBonusUnlocked=true on 3rd item")
		}
		if i < 3 && created.WelcomeBonusUnlocked {
			t.Fatalf("unexpected early unlock on item %d", i)
		}
	}

	// DeleteAccount writes claim hashes, deletes balances, anonymizes credit_ledger
	delReq := withAuthUser(httptest.NewRequest(http.MethodDelete, "/api/account", nil), "u-drip")
	delReq.Header.Set("X-Confirm-Delete", "DELETE")
	rr := httptest.NewRecorder()
	h.DeleteAccount(rr, delReq)
	if rr.Code != http.StatusOK {
		t.Fatalf("delete failed: %d %s", rr.Code, rr.Body.String())
	}

	var claimCount, ledgerAnonCount int
	_ = h.db.QueryRow(`SELECT COUNT(*) FROM welcome_grant_claims`).Scan(&claimCount)
	_ = h.db.QueryRow(`SELECT COUNT(*) FROM credit_ledger WHERE owner = ?`, anonymizeDeletedOwner("u-drip")).Scan(&ledgerAnonCount)
	if claimCount < 2 || ledgerAnonCount < 2 {
		t.Fatalf("expected claims>=2 and anonymized ledger>=2, got claims=%d ledger=%d", claimCount, ledgerAnonCount)
	}

	// Re-signup gets 0 welcome credits
	st, err := h.billing.GetStatus(context.Background(), "u-drip-2", "drip@example.com")
	if err != nil {
		t.Fatal(err)
	}
	if st.TotalCredits != 0 {
		t.Fatalf("expected 0 welcome credits on re-signup, got %d", st.TotalCredits)
	}
}

func TestAIGatesErrorCodesAndTouchUpToken(t *testing.T) {
	h, _ := newBillingTestHandler(t, billing.ModeOn)
	// Drain signup 2 credits to test 402
	_, _ = h.billing.AdminGrantCredits(context.Background(), "u-gate", 0, -2, nil, nil, "drain")

	// 1. touch-up returns 402 insufficient_credits
	req := withAuthUser(httptest.NewRequest(http.MethodPost, "/api/ai/touch-up", bytes.NewBufferString(`{"imagePath":"sample.jpg"}`)), "u-gate")
	rr := httptest.NewRecorder()
	h.AITouchUpImage(rr, req)
	if rr.Code != http.StatusPaymentRequired {
		t.Fatalf("expected 402 on touch-up, got %d: %s", rr.Code, rr.Body.String())
	}

	// 2. mannequin returns 402 insufficient_credits
	req = withAuthUser(httptest.NewRequest(http.MethodPost, "/api/ai/mannequin", bytes.NewBufferString(`{"pieceUids":["x"]}`)), "u-gate")
	rr = httptest.NewRecorder()
	h.AIGenerateMannequin(rr, req)
	if rr.Code != http.StatusPaymentRequired {
		t.Fatalf("expected 402 on mannequin, got %d: %s", rr.Code, rr.Body.String())
	}

	// 3. style-dna returns 403 plus_required for Free
	req = withAuthUser(httptest.NewRequest(http.MethodPost, "/api/ai/style-dna", bytes.NewBufferString(`{}`)), "u-gate")
	rr = httptest.NewRecorder()
	h.AIStyleDNA(rr, req)
	if rr.Code != http.StatusForbidden {
		t.Fatalf("expected 403 on style-dna, got %d: %s", rr.Code, rr.Body.String())
	}

	// 4. backfill-missing returns 403 plus_required for Free
	req = withAuthUser(httptest.NewRequest(http.MethodPost, "/api/ai/backfill-missing", bytes.NewBufferString(`{}`)), "u-gate")
	rr = httptest.NewRecorder()
	h.AIBackfillMissing(rr, req)
	if rr.Code != http.StatusForbidden {
		t.Fatalf("expected 403 on backfill-missing, got %d: %s", rr.Code, rr.Body.String())
	}

	// 5. Exhaust auto_fill (10/mo), then 11th call returns 429; paired touchUpToken bypasses 429!
	for i := 0; i < 10; i++ {
		if err := h.billing.ConsumeQuota(context.Background(), "u-gate", "", billing.QuotaAutoFill, 1, false); err != nil {
			t.Fatal(err)
		}
	}
	req = withAuthUser(httptest.NewRequest(http.MethodPost, "/api/ai/auto-tag", bytes.NewBufferString(`{"imagePath":"sample.jpg"}`)), "u-gate")
	rr = httptest.NewRecorder()
	h.AIAutoTag(rr, req)
	if rr.Code != http.StatusTooManyRequests {
		t.Fatalf("expected 429 on 11th auto-tag, got %d: %s", rr.Code, rr.Body.String())
	}

	tok := h.billing.IssueTouchUpToken("u-gate", "sample.jpg")
	tokBody := fmt.Sprintf(`{"imagePath":"sample.jpg","touchUpToken":%q}`, tok)
	req = withAuthUser(httptest.NewRequest(http.MethodPost, "/api/ai/auto-tag", bytes.NewBufferString(tokBody)), "u-gate")
	rr = httptest.NewRecorder()
	h.AIAutoTag(rr, req)
	// With fake VERTEX_PROJECT it proceeds past quota gate and fails at Gemini call (502), NOT 429!
	if rr.Code == http.StatusTooManyRequests {
		t.Fatalf("expected valid touchUpToken to waive 429 quota, got 429: %s", rr.Body.String())
	}
}
