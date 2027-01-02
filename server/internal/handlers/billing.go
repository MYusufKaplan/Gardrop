package handlers

import (
	"crypto/subtle"
	"encoding/json"
	"errors"
	"io"
	"log/slog"
	"net/http"
	"os"
	"strings"

	"gardrop-server/internal/billing"
	authmw "gardrop-server/internal/middleware"
)

func (h *Handler) ownerEmail(r *http.Request) string {
	if claims := authmw.ClaimsFromContext(r); claims != nil && strings.TrimSpace(claims.Email) != "" {
		return strings.TrimSpace(claims.Email)
	}
	return ""
}

func (h *Handler) writeBillingError(w http.ResponseWriter, err error) {
	w.Header().Set("Content-Type", "application/json")
	var insErr *billing.InsufficientCreditsError
	if errors.As(err, &insErr) {
		w.WriteHeader(http.StatusPaymentRequired)
		json.NewEncoder(w).Encode(map[string]any{
			"error":    "insufficient_credits",
			"code":     "insufficient_credits",
			"required": insErr.Required,
			"balance":  insErr.Balance,
		})
		return
	}
	var plusErr *billing.PlusRequiredError
	if errors.As(err, &plusErr) {
		w.WriteHeader(http.StatusForbidden)
		json.NewEncoder(w).Encode(map[string]any{
			"error":   "plus_required",
			"code":    "plus_required",
			"feature": plusErr.Feature,
		})
		return
	}
	var quotaErr *billing.QuotaExceededError
	if errors.As(err, &quotaErr) {
		w.WriteHeader(http.StatusTooManyRequests)
		json.NewEncoder(w).Encode(map[string]any{
			"error":    "quota_exceeded",
			"code":     "quota_exceeded",
			"bucket":   quotaErr.Bucket,
			"limit":    quotaErr.Limit,
			"resetsAt": quotaErr.ResetsAt,
		})
		return
	}
	var concErr *billing.ConcurrentGenerationError
	if errors.As(err, &concErr) {
		w.WriteHeader(http.StatusTooManyRequests)
		json.NewEncoder(w).Encode(map[string]any{
			"error": "concurrent_generation",
			"code":  "concurrent_generation",
		})
		return
	}
	var budgetErr *billing.DailyBudgetExceededError
	if errors.As(err, &budgetErr) {
		w.WriteHeader(http.StatusServiceUnavailable)
		json.NewEncoder(w).Encode(map[string]any{
			"error": "daily_budget_exceeded",
			"code":  "daily_budget_exceeded",
		})
		return
	}
	switch {
	case errors.Is(err, billing.ErrStoreNotConfigured):
		w.WriteHeader(http.StatusServiceUnavailable)
		json.NewEncoder(w).Encode(map[string]string{"error": "store_not_configured", "code": "store_not_configured"})
		return
	case errors.Is(err, billing.ErrStoreUnavailable):
		w.WriteHeader(http.StatusBadGateway)
		json.NewEncoder(w).Encode(map[string]string{"error": "store_unavailable", "code": "store_unavailable"})
		return
	case errors.Is(err, billing.ErrPurchaseInvalid), errors.Is(err, billing.ErrUnknownStoreProduct):
		w.WriteHeader(http.StatusBadRequest)
		json.NewEncoder(w).Encode(map[string]string{"error": err.Error(), "code": "invalid_purchase"})
		return
	case errors.Is(err, billing.ErrPurchaseOwnedByAnotherUser), errors.Is(err, billing.ErrPurchaseAccountMismatch):
		w.WriteHeader(http.StatusConflict)
		json.NewEncoder(w).Encode(map[string]string{"error": err.Error(), "code": "purchase_account_mismatch"})
		return
	}
	w.WriteHeader(http.StatusInternalServerError)
	json.NewEncoder(w).Encode(map[string]string{"error": err.Error()})
}

func (h *Handler) requireQuota(w http.ResponseWriter, r *http.Request, bucket string, count int, requiresPlus bool) bool {
	if h.billing == nil {
		return true
	}
	owner := authmw.UserFromContext(r)
	if err := h.billing.ConsumeQuota(r.Context(), owner, h.ownerEmail(r), bucket, count, requiresPlus); err != nil {
		h.writeBillingError(w, err)
		return false
	}
	return true
}

func (h *Handler) reserveCredits(w http.ResponseWriter, r *http.Request, cost int, reason string) (*billing.Reservation, bool) {
	if h.billing == nil {
		return nil, true
	}
	owner := authmw.UserFromContext(r)
	idemKey := strings.TrimSpace(r.Header.Get("X-Idempotency-Key"))
	res, err := h.billing.ReserveCredits(r.Context(), owner, h.ownerEmail(r), cost, reason, idemKey)
	if err != nil {
		h.writeBillingError(w, err)
		return nil, false
	}
	return res, true
}

// BillingStatusAPI returns the authenticated user's live plan, credits, welcome stage, and quotas.
func (h *Handler) BillingStatusAPI(w http.ResponseWriter, r *http.Request) {
	if h.billing == nil {
		w.Header().Set("Content-Type", "application/json")
		w.WriteHeader(http.StatusServiceUnavailable)
		w.Write([]byte(`{"error":"billing not configured"}`))
		return
	}
	owner := authmw.UserFromContext(r)
	st, err := h.billing.GetStatus(r.Context(), owner, h.ownerEmail(r))
	if err != nil {
		w.Header().Set("Content-Type", "application/json")
		w.WriteHeader(http.StatusInternalServerError)
		json.NewEncoder(w).Encode(map[string]string{"error": err.Error()})
		return
	}
	w.Header().Set("Content-Type", "application/json")
	json.NewEncoder(w).Encode(st)
}

// VerifyPlayPurchaseAPI verifies a Google Play subscription or consumable token directly with Google Play.
func (h *Handler) VerifyPlayPurchaseAPI(w http.ResponseWriter, r *http.Request) {
	if h.billing == nil {
		w.Header().Set("Content-Type", "application/json")
		w.WriteHeader(http.StatusServiceUnavailable)
		w.Write([]byte(`{"error":"billing not configured"}`))
		return
	}
	var req struct {
		ProductID     string `json:"productId"`
		PurchaseToken string `json:"purchaseToken"`
	}
	if err := json.NewDecoder(io.LimitReader(r.Body, 1<<16)).Decode(&req); err != nil {
		w.Header().Set("Content-Type", "application/json")
		w.WriteHeader(http.StatusBadRequest)
		w.Write([]byte(`{"error":"invalid body"}`))
		return
	}
	if strings.TrimSpace(req.ProductID) == "" || strings.TrimSpace(req.PurchaseToken) == "" {
		w.Header().Set("Content-Type", "application/json")
		w.WriteHeader(http.StatusBadRequest)
		w.Write([]byte(`{"error":"productId and purchaseToken required"}`))
		return
	}
	owner := authmw.UserFromContext(r)
	res, err := h.billing.VerifyPlayPurchase(r.Context(), owner, h.ownerEmail(r), req.ProductID, req.PurchaseToken)
	if err != nil {
		h.writeBillingError(w, err)
		return
	}
	h.RecordProductEvent(owner, "billing", "server_purchase_verified", "server", map[string]any{
		"store":      "play",
		"product_id": req.ProductID,
	})
	w.Header().Set("Content-Type", "application/json")
	json.NewEncoder(w).Encode(res)
}

// VerifyApplePurchaseAPI verifies a StoreKit transaction directly with the App Store Server API.
func (h *Handler) VerifyApplePurchaseAPI(w http.ResponseWriter, r *http.Request) {
	if h.billing == nil {
		w.Header().Set("Content-Type", "application/json")
		w.WriteHeader(http.StatusServiceUnavailable)
		w.Write([]byte(`{"error":"billing not configured"}`))
		return
	}
	var req struct {
		ProductID     string `json:"productId"`
		TransactionID string `json:"transactionId"`
	}
	if err := json.NewDecoder(io.LimitReader(r.Body, 1<<16)).Decode(&req); err != nil {
		w.Header().Set("Content-Type", "application/json")
		w.WriteHeader(http.StatusBadRequest)
		w.Write([]byte(`{"error":"invalid body"}`))
		return
	}
	if strings.TrimSpace(req.ProductID) == "" || strings.TrimSpace(req.TransactionID) == "" {
		w.Header().Set("Content-Type", "application/json")
		w.WriteHeader(http.StatusBadRequest)
		w.Write([]byte(`{"error":"productId and transactionId required"}`))
		return
	}
	owner := authmw.UserFromContext(r)
	res, err := h.billing.VerifyApplePurchase(r.Context(), owner, h.ownerEmail(r), req.ProductID, req.TransactionID)
	if err != nil {
		h.writeBillingError(w, err)
		return
	}
	h.RecordProductEvent(owner, "billing", "server_purchase_verified", "server", map[string]any{
		"store":      "apple",
		"product_id": req.ProductID,
	})
	w.Header().Set("Content-Type", "application/json")
	json.NewEncoder(w).Encode(res)
}

// PlayRTDNWebhookAPI handles Google Play Real-Time Developer Notifications pushed via Cloud Pub/Sub.
func (h *Handler) PlayRTDNWebhookAPI(w http.ResponseWriter, r *http.Request) {
	expected := strings.TrimSpace(os.Getenv("PLAY_RTDN_PUSH_TOKEN"))
	if expected == "" {
		w.Header().Set("Content-Type", "application/json")
		w.WriteHeader(http.StatusServiceUnavailable)
		w.Write([]byte(`{"error":"rtdn push token not configured"}`))
		return
	}
	provided := strings.TrimSpace(r.URL.Query().Get("token"))
	if provided == "" {
		authHeader := strings.TrimSpace(r.Header.Get("Authorization"))
		if len(authHeader) > 7 && strings.EqualFold(authHeader[:7], "Bearer ") {
			provided = strings.TrimSpace(authHeader[7:])
		}
	}
	if provided == "" || subtle.ConstantTimeCompare([]byte(provided), []byte(expected)) != 1 {
		w.Header().Set("Content-Type", "application/json")
		w.WriteHeader(http.StatusUnauthorized)
		w.Write([]byte(`{"error":"unauthorized"}`))
		return
	}
	if h.billing == nil {
		w.WriteHeader(http.StatusServiceUnavailable)
		return
	}
	raw, err := io.ReadAll(io.LimitReader(r.Body, 1<<20))
	if err != nil || len(raw) == 0 {
		w.WriteHeader(http.StatusNoContent)
		return
	}
	if err := h.billing.HandlePlayRTDN(r.Context(), raw); err != nil {
		slog.Warn("billing.play_rtdn_retry", "err", err)
		w.Header().Set("Content-Type", "application/json")
		w.WriteHeader(http.StatusServiceUnavailable)
		json.NewEncoder(w).Encode(map[string]string{"error": err.Error()})
		return
	}
	w.WriteHeader(http.StatusNoContent)
}

// AppleNotificationsAPI handles App Store Server Notifications V2 hints (re-fetching state from Apple).
func (h *Handler) AppleNotificationsAPI(w http.ResponseWriter, r *http.Request) {
	var payload struct {
		SignedPayload string `json:"signedPayload"`
	}
	if err := json.NewDecoder(io.LimitReader(r.Body, 1<<20)).Decode(&payload); err != nil || strings.TrimSpace(payload.SignedPayload) == "" {
		w.WriteHeader(http.StatusOK)
		return
	}
	if h.billing == nil {
		w.WriteHeader(http.StatusOK)
		return
	}
	if err := h.billing.HandleAppleNotification(r.Context(), payload.SignedPayload); err != nil {
		slog.Warn("billing.apple_notification_retry", "err", err)
		w.Header().Set("Content-Type", "application/json")
		w.WriteHeader(http.StatusServiceUnavailable)
		json.NewEncoder(w).Encode(map[string]string{"error": err.Error()})
		return
	}
	w.WriteHeader(http.StatusOK)
}

// BillingSyncAPI refreshes active subscriptions daily (invoked by Cloud Scheduler).
func (h *Handler) BillingSyncAPI(w http.ResponseWriter, r *http.Request) {
	expected := strings.TrimSpace(os.Getenv("BILLING_SYNC_SECRET"))
	if expected == "" {
		w.Header().Set("Content-Type", "application/json")
		w.WriteHeader(http.StatusServiceUnavailable)
		w.Write([]byte(`{"error":"sync secret not configured"}`))
		return
	}
	authHeader := strings.TrimSpace(r.Header.Get("Authorization"))
	provided := ""
	if len(authHeader) > 7 && strings.EqualFold(authHeader[:7], "Bearer ") {
		provided = strings.TrimSpace(authHeader[7:])
	}
	if provided == "" || subtle.ConstantTimeCompare([]byte(provided), []byte(expected)) != 1 {
		w.Header().Set("Content-Type", "application/json")
		w.WriteHeader(http.StatusUnauthorized)
		w.Write([]byte(`{"error":"unauthorized"}`))
		return
	}
	if h.billing == nil {
		w.Header().Set("Content-Type", "application/json")
		w.WriteHeader(http.StatusServiceUnavailable)
		w.Write([]byte(`{"error":"billing not configured"}`))
		return
	}
	synced, err := h.billing.SyncActiveSubscriptions(r.Context())
	if err != nil {
		w.Header().Set("Content-Type", "application/json")
		w.WriteHeader(http.StatusInternalServerError)
		json.NewEncoder(w).Encode(map[string]string{"error": err.Error()})
		return
	}
	w.Header().Set("Content-Type", "application/json")
	json.NewEncoder(w).Encode(map[string]any{"ok": true, "synced": synced})
}

// AdminGrantCreditsAPI allows admins to grant/deduct credits or toggle complimentary Plus.
func (h *Handler) AdminGrantCreditsAPI(w http.ResponseWriter, r *http.Request) {
	if h.billing == nil {
		w.Header().Set("Content-Type", "application/json")
		w.WriteHeader(http.StatusServiceUnavailable)
		w.Write([]byte(`{"error":"billing not configured"}`))
		return
	}
	var req struct {
		Owner             string `json:"owner"`
		MonthlyDelta      int    `json:"monthlyDelta"`
		PackDelta         int    `json:"packDelta"`
		ComplimentaryPlus *bool  `json:"complimentaryPlus"`
		Unlimited         *bool  `json:"unlimited"`
		Note              string `json:"note"`
	}
	if err := json.NewDecoder(r.Body).Decode(&req); err != nil || strings.TrimSpace(req.Owner) == "" {
		w.Header().Set("Content-Type", "application/json")
		w.WriteHeader(http.StatusBadRequest)
		w.Write([]byte(`{"error":"owner required"}`))
		return
	}
	st, err := h.billing.AdminGrantCredits(r.Context(), req.Owner, req.MonthlyDelta, req.PackDelta, req.ComplimentaryPlus, req.Unlimited, req.Note)
	if err != nil {
		w.Header().Set("Content-Type", "application/json")
		w.WriteHeader(http.StatusInternalServerError)
		json.NewEncoder(w).Encode(map[string]string{"error": err.Error()})
		return
	}
	w.Header().Set("Content-Type", "application/json")
	json.NewEncoder(w).Encode(st)
}
