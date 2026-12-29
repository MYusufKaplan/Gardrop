package billing

import (
	"context"
	"database/sql"
	"encoding/base64"
	"encoding/json"
	"errors"
	"fmt"
	"log/slog"
	"strings"
	"time"
)

const (
	StorePlay     = "play_store"
	StoreAppStore = "app_store"

	PurchaseTypeSubscription = "subscription"
	PurchaseTypeConsumable   = "consumable"
)

var (
	plusProductIDs = map[string]bool{
		"ruella_plus_monthly": true,
		"ruella_plus_annual":  true,
	}
	packProductCredits = map[string]int{
		"ruella_credits_20":  20,
		"ruella_credits_60":  60,
		"ruella_credits_150": 150,
	}

	ErrPurchaseInvalid            = errors.New("purchase could not be verified with the store")
	ErrPurchaseOwnedByAnotherUser = errors.New("purchase is already linked to another account")
	ErrPurchaseAccountMismatch    = errors.New("purchase account token does not match user")
	ErrUnknownStoreProduct        = errors.New("unknown store product id")
)

func normalizeProductID(raw string) string {
	s := strings.TrimSpace(raw)
	if i := strings.IndexByte(s, ':'); i >= 0 {
		s = strings.TrimSpace(s[:i])
	}
	return s
}

func IsPlusProduct(productID string) bool {
	return plusProductIDs[normalizeProductID(productID)]
}

func PackCreditsForProduct(productID string) int {
	return packProductCredits[normalizeProductID(productID)]
}

func timeToRFC3339(t *time.Time) string {
	if t == nil || t.IsZero() {
		return ""
	}
	return t.UTC().Format(time.RFC3339)
}

func boolToInt(b bool) int {
	if b {
		return 1
	}
	return 0
}

// PurchaseVerifyResult is returned by POST /api/billing/verify/{play,apple}.
type PurchaseVerifyResult struct {
	OK             bool          `json:"ok"`
	Status         string        `json:"status"` // applied | already_applied | pending | inactive
	ProductID      string        `json:"productId"`
	CreditsGranted int           `json:"creditsGranted"`
	BillingStatus  BillingStatus `json:"billingStatus"`
}

// VerifyPlayPurchase verifies a Google Play subscription or consumable directly with Google Play
// Developer API v3, applies credits/entitlements atomically, and acknowledges/consumes the token.
func (e *Engine) VerifyPlayPurchase(ctx context.Context, owner, email, productID, purchaseToken string) (*PurchaseVerifyResult, error) {
	if e == nil || e.db == nil {
		return nil, errors.New("billing engine not initialized")
	}
	if e.playClient == nil {
		return nil, ErrStoreNotConfigured
	}
	owner = strings.TrimSpace(owner)
	productID = normalizeProductID(productID)
	purchaseToken = strings.TrimSpace(purchaseToken)
	if owner == "" || productID == "" || purchaseToken == "" {
		return nil, ErrPurchaseInvalid
	}

	if plusProductIDs[productID] {
		info, err := e.playClient.GetSubscription(ctx, purchaseToken)
		if err != nil {
			if errors.Is(err, ErrStoreTokenInvalid) {
				return nil, fmt.Errorf("%w: %v", ErrPurchaseInvalid, err)
			}
			return nil, err
		}
		if info.ProductID != "" && info.ProductID != productID {
			return nil, ErrPurchaseInvalid
		}
		if info.ProductID == "" {
			info.ProductID = productID
		}
		status, err := e.applyPlaySubscription(ctx, owner, email, purchaseToken, info)
		if err != nil {
			return nil, err
		}
		if !info.Acknowledged && (info.State == "active" || info.State == "grace" || info.State == "canceled") {
			if aErr := e.playClient.AcknowledgeSubscription(ctx, info.ProductID, purchaseToken); aErr != nil {
				slog.Warn("billing.play_ack_failed", "owner", owner, "productId", info.ProductID, "err", aErr)
			} else {
				_, _ = e.db.ExecContext(ctx, `UPDATE store_purchases SET acknowledged = 1, updated_at = ? WHERE store = ? AND store_token = ?`,
					e.now().Format(time.RFC3339), StorePlay, purchaseToken)
			}
		}
		if info.LinkedPurchaseToken != "" && info.LinkedPurchaseToken != purchaseToken {
			if sErr := e.playClient.StopSubscriptionRenewal(ctx, info.LinkedPurchaseToken); sErr != nil {
				slog.Warn("billing.play_stop_linked_failed", "owner", owner, "err", sErr)
			}
		}
		st, err := e.GetStatus(ctx, owner, email)
		if err != nil {
			return nil, err
		}
		return &PurchaseVerifyResult{
			OK:             status == "applied" || status == "already_applied" || status == "pending",
			Status:         status,
			ProductID:      info.ProductID,
			CreditsGranted: grantedCreditsForSubStatus(status),
			BillingStatus:  st,
		}, nil
	}

	if _, isPack := packProductCredits[productID]; isPack {
		info, err := e.playClient.GetOneTimeProduct(ctx, productID, purchaseToken)
		if err != nil {
			if errors.Is(err, ErrStoreTokenInvalid) {
				return nil, fmt.Errorf("%w: %v", ErrPurchaseInvalid, err)
			}
			return nil, err
		}
		if info.ProductID != "" && info.ProductID != productID {
			return nil, ErrPurchaseInvalid
		}
		if info.ProductID == "" {
			info.ProductID = productID
		}
		status, granted, err := e.applyConsumablePurchase(ctx, owner, email, StorePlay, purchaseToken, info.OrderID, info.ProductID, info.AccountID, info.PurchaseState, info.Consumed, info.TestPurchase)
		if err != nil {
			return nil, err
		}
		if info.PurchaseState == "purchased" && !info.Consumed {
			if cErr := e.playClient.ConsumeProduct(ctx, info.ProductID, purchaseToken); cErr != nil {
				slog.Warn("billing.play_consume_failed", "owner", owner, "productId", info.ProductID, "err", cErr)
			} else {
				_, _ = e.db.ExecContext(ctx, `UPDATE store_purchases SET consumed = 1, acknowledged = 1, updated_at = ? WHERE store = ? AND store_token = ?`,
					e.now().Format(time.RFC3339), StorePlay, purchaseToken)
			}
		}
		st, err := e.GetStatus(ctx, owner, email)
		if err != nil {
			return nil, err
		}
		return &PurchaseVerifyResult{
			OK:             status == "applied" || status == "already_applied" || status == "pending",
			Status:         status,
			ProductID:      info.ProductID,
			CreditsGranted: granted,
			BillingStatus:  st,
		}, nil
	}

	return nil, ErrUnknownStoreProduct
}

// VerifyApplePurchase verifies a StoreKit transaction directly with the App Store Server API v1.
func (e *Engine) VerifyApplePurchase(ctx context.Context, owner, email, productID, transactionID string) (*PurchaseVerifyResult, error) {
	if e == nil || e.db == nil {
		return nil, errors.New("billing engine not initialized")
	}
	if e.appleClient == nil {
		return nil, ErrStoreNotConfigured
	}
	owner = strings.TrimSpace(owner)
	productID = normalizeProductID(productID)
	transactionID = strings.TrimSpace(transactionID)
	if owner == "" || productID == "" || transactionID == "" {
		return nil, ErrPurchaseInvalid
	}

	txInfo, err := e.appleClient.GetTransaction(ctx, transactionID)
	if err != nil {
		if errors.Is(err, ErrStoreTokenInvalid) {
			return nil, fmt.Errorf("%w: %v", ErrPurchaseInvalid, err)
		}
		return nil, err
	}
	if txInfo.BundleID != "" && txInfo.BundleID != e.appleClient.BundleID() {
		return nil, ErrPurchaseInvalid
	}
	if txInfo.ProductID != "" && txInfo.ProductID != productID {
		return nil, ErrPurchaseInvalid
	}
	resolvedPID := txInfo.ProductID
	if resolvedPID == "" {
		resolvedPID = productID
	}

	if plusProductIDs[resolvedPID] {
		if txInfo.OriginalTransactionID == "" {
			return nil, ErrPurchaseInvalid
		}
		sub, err := e.appleClient.GetSubscription(ctx, txInfo.OriginalTransactionID)
		if err != nil {
			if errors.Is(err, ErrStoreTokenInvalid) {
				return nil, fmt.Errorf("%w: %v", ErrPurchaseInvalid, err)
			}
			return nil, err
		}
		if sub.BundleID != "" && sub.BundleID != e.appleClient.BundleID() {
			return nil, ErrPurchaseInvalid
		}
		if sub.ProductID == "" {
			sub.ProductID = resolvedPID
		}
		status, err := e.applyAppleSubscription(ctx, owner, email, sub)
		if err != nil {
			return nil, err
		}
		st, err := e.GetStatus(ctx, owner, email)
		if err != nil {
			return nil, err
		}
		return &PurchaseVerifyResult{
			OK:             status == "applied" || status == "already_applied" || status == "pending",
			Status:         status,
			ProductID:      sub.ProductID,
			CreditsGranted: grantedCreditsForSubStatus(status),
			BillingStatus:  st,
		}, nil
	}

	if _, isPack := packProductCredits[resolvedPID]; isPack {
		pState := "purchased"
		if txInfo.RevocationDate != nil {
			pState = "canceled"
		}
		status, granted, err := e.applyConsumablePurchase(
			ctx, owner, email, StoreAppStore, txInfo.TransactionID, txInfo.TransactionID,
			resolvedPID, txInfo.AppAccountToken, pState, true, txInfo.TestPurchase,
		)
		if err != nil {
			return nil, err
		}
		st, err := e.GetStatus(ctx, owner, email)
		if err != nil {
			return nil, err
		}
		return &PurchaseVerifyResult{
			OK:             status == "applied" || status == "already_applied",
			Status:         status,
			ProductID:      resolvedPID,
			CreditsGranted: granted,
			BillingStatus:  st,
		}, nil
	}

	return nil, ErrUnknownStoreProduct
}

func grantedCreditsForSubStatus(status string) int {
	if status == "applied" {
		return PlusMonthlyCredits
	}
	return 0
}

func (e *Engine) applyPlaySubscription(ctx context.Context, expectedOwner, email, token string, info *PlaySubscriptionInfo) (string, error) {
	return e.applySubscriptionState(
		ctx, expectedOwner, email, StorePlay, token, info.OrderID, info.ProductID,
		info.AccountID, info.State, info.AutoRenewing, info.Acknowledged, info.TestPurchase,
		timeToRFC3339(info.PeriodStart), timeToRFC3339(info.ExpiresAt),
	)
}

func (e *Engine) applyAppleSubscription(ctx context.Context, expectedOwner, email string, info *AppleSubscriptionInfo) (string, error) {
	return e.applySubscriptionState(
		ctx, expectedOwner, email, StoreAppStore, info.OriginalTransactionID, info.TransactionID, info.ProductID,
		info.AppAccountToken, info.State, info.AutoRenewing, true, info.TestPurchase,
		timeToRFC3339(info.PeriodStart), timeToRFC3339(info.ExpiresAt),
	)
}

func (e *Engine) resolveOwnerForStoreTx(tx *sql.Tx, expectedOwner, store, storeToken, accountToken string) (string, error) {
	var existingOwner string
	err := tx.QueryRow(`SELECT owner FROM store_purchases WHERE store = ? AND store_token = ?`, store, storeToken).Scan(&existingOwner)
	if err == nil && existingOwner != "" {
		if expectedOwner != "" && existingOwner != expectedOwner {
			return "", ErrPurchaseOwnedByAnotherUser
		}
		return existingOwner, nil
	}
	if err != nil && !errors.Is(err, sql.ErrNoRows) {
		return "", err
	}

	cleanAcct := strings.ToLower(strings.TrimSpace(accountToken))
	if expectedOwner != "" {
		if cleanAcct != "" && !strings.EqualFold(cleanAcct, BillingAccountTokenForOwner(expectedOwner)) {
			return "", ErrPurchaseAccountMismatch
		}
		return expectedOwner, nil
	}

	if cleanAcct != "" {
		var foundOwner string
		if qErr := tx.QueryRow(`SELECT owner FROM credit_balances WHERE LOWER(billing_account_token) = ?`, cleanAcct).Scan(&foundOwner); qErr == nil && foundOwner != "" {
			return foundOwner, nil
		}
	}
	return "", nil
}

func (e *Engine) applySubscriptionState(
	ctx context.Context,
	expectedOwner, email, store, storeToken, txID, productID, accountToken, state string,
	autoRenew, acked, isTest bool,
	periodStart, periodEnd string,
) (string, error) {
	if !plusProductIDs[productID] {
		return "inactive", ErrUnknownStoreProduct
	}
	now := e.now()
	nowStr := now.Format(time.RFC3339)

	e.writeMu.Lock()
	defer e.writeMu.Unlock()

	tx, err := e.db.BeginTx(ctx, nil)
	if err != nil {
		return "", err
	}
	defer func() { _ = tx.Rollback() }()

	owner, err := e.resolveOwnerForStoreTx(tx, strings.TrimSpace(expectedOwner), store, storeToken, accountToken)
	if err != nil {
		return "", err
	}
	if owner == "" {
		// Notification for an account not on this server — acknowledge cleanly.
		return "inactive", tx.Commit()
	}

	monthly, _, _, compPlus, isUnlim, _, err := e.ensureAccountTx(tx, owner, email, now)
	if err != nil {
		return "", err
	}

	resultStatus := "inactive"
	grantedCredits := 0
	entStatus := "expired"
	entPlan := PlanFree

	switch state {
	case "pending":
		resultStatus = "pending"
		entStatus = "pending"

	case "active", "grace", "canceled":
		entPlan = PlanPlus
		entStatus = "active"
		if state == "grace" {
			entStatus = "grace"
		}
		idemKey := fmt.Sprintf("%s_sub:%s", store, firstNonEmptyStr(txID, storeToken))
		res, err := tx.Exec(`INSERT OR IGNORE INTO credit_ledger (owner, delta, bucket, reason, status, idempotency_key, ref_id, created_at)
			VALUES (?, ?, 'monthly', 'plus_cycle_grant', 'committed', ?, ?, ?)`,
			owner, PlusMonthlyCredits, idemKey, firstNonEmptyStr(txID, storeToken), nowStr)
		if err != nil {
			return "", err
		}
		aff, _ := res.RowsAffected()
		if aff > 0 {
			carry := monthly
			if carry > e.rolloverCap {
				carry = e.rolloverCap
			}
			newMonthly := carry + PlusMonthlyCredits
			if _, err := tx.Exec(`UPDATE credit_balances SET monthly_credits = ?, monthly_cycle_end = ?, updated_at = ? WHERE owner = ?`,
				newMonthly, periodEnd, nowStr, owner); err != nil {
				return "", err
			}
			resultStatus = "applied"
			grantedCredits = PlusMonthlyCredits
		} else {
			if periodEnd != "" {
				_, _ = tx.Exec(`UPDATE credit_balances SET monthly_cycle_end = ?, updated_at = ? WHERE owner = ?`,
					periodEnd, nowStr, owner)
			}
			resultStatus = "already_applied"
		}
		if _, err := tx.Exec(`INSERT INTO subscription_entitlements (owner, plan, store, product_id, status, current_period_start, current_period_end, rc_original_app_user_id, updated_at)
			VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)
			ON CONFLICT(owner) DO UPDATE SET plan=excluded.plan, store=excluded.store, product_id=excluded.product_id,
				status=excluded.status, current_period_start=excluded.current_period_start, current_period_end=excluded.current_period_end,
				rc_original_app_user_id=excluded.rc_original_app_user_id, updated_at=excluded.updated_at`,
			owner, entPlan, store, productID, entStatus, periodStart, periodEnd, storeToken, nowStr); err != nil {
			return "", err
		}

	case "on_hold", "expired":
		if _, err := tx.Exec(`UPDATE credit_balances SET monthly_credits = 0, monthly_cycle_end = '', updated_at = ? WHERE owner = ?`,
			nowStr, owner); err != nil {
			return "", err
		}
		_, _ = tx.Exec(`INSERT INTO subscription_entitlements (owner, plan, store, product_id, status, current_period_start, current_period_end, rc_original_app_user_id, updated_at)
			VALUES (?, 'free', ?, ?, 'expired', ?, ?, ?, ?)
			ON CONFLICT(owner) DO UPDATE SET plan='free', status='expired', store=excluded.store, product_id=excluded.product_id,
				current_period_end=excluded.current_period_end, updated_at=excluded.updated_at`,
			owner, store, productID, periodStart, periodEnd, storeToken, nowStr)
		resultStatus = "inactive"
	}

	if _, err := tx.Exec(`INSERT INTO store_purchases
		(owner, store, purchase_type, product_id, store_token, latest_tx_id, state, auto_renew, acknowledged, consumed, credits_granted, is_test, period_start, period_end, created_at, updated_at)
		VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, 0, ?, ?, ?, ?, ?, ?)
		ON CONFLICT(store, store_token) DO UPDATE SET
			product_id=excluded.product_id,
			latest_tx_id=CASE WHEN excluded.latest_tx_id != '' THEN excluded.latest_tx_id ELSE store_purchases.latest_tx_id END,
			state=excluded.state,
			auto_renew=excluded.auto_renew,
			acknowledged=CASE WHEN excluded.acknowledged = 1 THEN 1 ELSE store_purchases.acknowledged END,
			credits_granted=store_purchases.credits_granted + excluded.credits_granted,
			is_test=excluded.is_test,
			period_start=CASE WHEN excluded.period_start != '' THEN excluded.period_start ELSE store_purchases.period_start END,
			period_end=CASE WHEN excluded.period_end != '' THEN excluded.period_end ELSE store_purchases.period_end END,
			updated_at=excluded.updated_at`,
		owner, store, PurchaseTypeSubscription, productID, storeToken, txID, state,
		boolToInt(autoRenew), boolToInt(acked), grantedCredits, boolToInt(isTest), periodStart, periodEnd, nowStr, nowStr); err != nil {
		return "", err
	}

	plan := PlanFree
	if e.isUnlimitedTx(owner, isUnlim) {
		plan = PlanUnlimited
	} else if e.isPlusTx(tx, owner, compPlus, false, now) {
		plan = PlanPlus
	}
	_, _ = tx.Exec(`UPDATE users SET plan = ? WHERE uid = ?`, plan, owner)

	if err := tx.Commit(); err != nil {
		return "", err
	}
	return resultStatus, nil
}

func (e *Engine) applyConsumablePurchase(
	ctx context.Context,
	expectedOwner, email, store, storeToken, orderID, productID, accountToken, purchaseState string,
	consumed, isTest bool,
) (string, int, error) {
	packAmount, ok := packProductCredits[productID]
	if !ok {
		return "inactive", 0, ErrUnknownStoreProduct
	}
	now := e.now()
	nowStr := now.Format(time.RFC3339)

	e.writeMu.Lock()
	defer e.writeMu.Unlock()

	tx, err := e.db.BeginTx(ctx, nil)
	if err != nil {
		return "", 0, err
	}
	defer func() { _ = tx.Rollback() }()

	owner, err := e.resolveOwnerForStoreTx(tx, strings.TrimSpace(expectedOwner), store, storeToken, accountToken)
	if err != nil {
		return "", 0, err
	}
	if owner == "" {
		return "inactive", 0, tx.Commit()
	}

	_, pack, _, _, _, _, err := e.ensureAccountTx(tx, owner, email, now)
	if err != nil {
		return "", 0, err
	}

	switch purchaseState {
	case "pending":
		if _, err := tx.Exec(`INSERT INTO store_purchases
			(owner, store, purchase_type, product_id, store_token, latest_tx_id, state, auto_renew, acknowledged, consumed, credits_granted, is_test, period_start, period_end, created_at, updated_at)
			VALUES (?, ?, ?, ?, ?, ?, 'pending', 0, 0, 0, 0, ?, '', '', ?, ?)
			ON CONFLICT(store, store_token) DO UPDATE SET state='pending', updated_at=excluded.updated_at`,
			owner, store, PurchaseTypeConsumable, productID, storeToken, orderID, boolToInt(isTest), nowStr, nowStr); err != nil {
			return "", 0, err
		}
		return "pending", 0, tx.Commit()

	case "canceled":
		if err := e.clawbackTokenTx(tx, store, storeToken, owner, pack, productID, PurchaseTypeConsumable, packAmount, "store_refund_clawback", nowStr); err != nil {
			return "", 0, err
		}
		return "inactive", 0, tx.Commit()

	case "purchased":
		idemKey := fmt.Sprintf("%s_pack:%s", store, storeToken)
		res, err := tx.Exec(`INSERT OR IGNORE INTO credit_ledger (owner, delta, bucket, reason, status, idempotency_key, ref_id, created_at)
			VALUES (?, ?, 'pack', 'pack_purchase', 'committed', ?, ?, ?)`,
			owner, packAmount, idemKey, firstNonEmptyStr(orderID, storeToken), nowStr)
		if err != nil {
			return "", 0, err
		}
		aff, _ := res.RowsAffected()
		status := "already_applied"
		granted := 0
		if aff > 0 {
			if _, err := tx.Exec(`UPDATE credit_balances SET pack_credits = pack_credits + ?, updated_at = ? WHERE owner = ?`,
				packAmount, nowStr, owner); err != nil {
				return "", 0, err
			}
			status = "applied"
			granted = packAmount
		}
		if _, err := tx.Exec(`INSERT INTO store_purchases
			(owner, store, purchase_type, product_id, store_token, latest_tx_id, state, auto_renew, acknowledged, consumed, credits_granted, is_test, period_start, period_end, created_at, updated_at)
			VALUES (?, ?, ?, ?, ?, ?, 'active', 0, ?, ?, ?, ?, '', '', ?, ?)
			ON CONFLICT(store, store_token) DO UPDATE SET
				latest_tx_id=CASE WHEN excluded.latest_tx_id != '' THEN excluded.latest_tx_id ELSE store_purchases.latest_tx_id END,
				state='active',
				acknowledged=CASE WHEN excluded.acknowledged = 1 THEN 1 ELSE store_purchases.acknowledged END,
				consumed=CASE WHEN excluded.consumed = 1 THEN 1 ELSE store_purchases.consumed END,
				credits_granted=CASE WHEN store_purchases.credits_granted > 0 THEN store_purchases.credits_granted ELSE excluded.credits_granted END,
				updated_at=excluded.updated_at`,
			owner, store, PurchaseTypeConsumable, productID, storeToken, orderID,
			boolToInt(consumed), boolToInt(consumed), packAmount, boolToInt(isTest), nowStr, nowStr); err != nil {
			return "", 0, err
		}
		return status, granted, tx.Commit()
	}

	return "inactive", 0, tx.Commit()
}

func (e *Engine) clawbackTokenTx(tx *sql.Tx, store, storeToken, owner string, currentPack int, productID, purchaseType string, packAmount int, reason, nowStr string) error {
	idemKey := fmt.Sprintf("%s_refund:%s", store, storeToken)
	res, err := tx.Exec(`INSERT OR IGNORE INTO billing_webhook_events (event_id, event_type, owner, processed_at, payload_json)
		VALUES (?, 'REFUND_CLAWBACK', ?, ?, '{}')`, idemKey, owner, nowStr)
	if err != nil {
		return err
	}
	if aff, _ := res.RowsAffected(); aff == 0 {
		return nil
	}

	if purchaseType == PurchaseTypeConsumable || packProductCredits[productID] > 0 {
		deduct := packAmount
		if deduct <= 0 {
			deduct = packProductCredits[productID]
		}
		if deduct > currentPack {
			deduct = currentPack
		}
		if _, err := tx.Exec(`UPDATE credit_balances SET pack_credits = pack_credits - ?, updated_at = ? WHERE owner = ?`,
			deduct, nowStr, owner); err != nil {
			return err
		}
		if deduct > 0 {
			_, _ = tx.Exec(`INSERT OR IGNORE INTO credit_ledger (owner, delta, bucket, reason, status, idempotency_key, ref_id, created_at)
				VALUES (?, ?, 'pack', ?, 'committed', ?, ?, ?)`,
				owner, -deduct, reason, idemKey+":p", storeToken, nowStr)
		}
	} else {
		var monthly int
		_ = tx.QueryRow(`SELECT monthly_credits FROM credit_balances WHERE owner = ?`, owner).Scan(&monthly)
		if _, err := tx.Exec(`UPDATE credit_balances SET monthly_credits = 0, monthly_cycle_end = '', updated_at = ? WHERE owner = ?`,
			nowStr, owner); err != nil {
			return err
		}
		_, _ = tx.Exec(`UPDATE subscription_entitlements SET plan='free', status='refunded', updated_at=? WHERE owner=?`, nowStr, owner)
		if monthly > 0 {
			_, _ = tx.Exec(`INSERT OR IGNORE INTO credit_ledger (owner, delta, bucket, reason, status, idempotency_key, ref_id, created_at)
				VALUES (?, ?, 'monthly', ?, 'committed', ?, ?, ?)`,
				owner, -monthly, reason, idemKey+":m", storeToken, nowStr)
		}
		var compInt, unlimInt int
		_ = tx.QueryRow(`SELECT is_complimentary_plus, is_unlimited FROM credit_balances WHERE owner = ?`, owner).Scan(&compInt, &unlimInt)
		plan := PlanFree
		if e.isUnlimitedTx(owner, unlimInt == 1) {
			plan = PlanUnlimited
		} else if compInt == 1 {
			plan = PlanPlus
		}
		_, _ = tx.Exec(`UPDATE users SET plan = ? WHERE uid = ?`, plan, owner)
	}

	_, _ = tx.Exec(`UPDATE store_purchases SET state = 'refunded', auto_renew = 0, updated_at = ? WHERE store = ? AND store_token = ?`,
		nowStr, store, storeToken)
	return nil
}

// HandlePlayRTDN handles a Cloud Pub/Sub push message from Google Play Real-Time Developer Notifications.
// The notification is treated as an untrusted hint; state is always re-fetched from Google Play over TLS.
func (e *Engine) HandlePlayRTDN(ctx context.Context, rawPubSubBody []byte) error {
	var envelope struct {
		Message struct {
			Data      string `json:"data"`
			MessageID string `json:"messageId"`
		} `json:"message"`
	}
	if err := json.Unmarshal(rawPubSubBody, &envelope); err != nil {
		slog.Warn("billing.play_rtdn_bad_envelope", "err", err)
		return nil
	}
	if strings.TrimSpace(envelope.Message.Data) == "" {
		return nil
	}
	decoded, err := base64.StdEncoding.DecodeString(envelope.Message.Data)
	if err != nil {
		slog.Warn("billing.play_rtdn_bad_base64", "messageId", envelope.Message.MessageID)
		return nil
	}
	var note struct {
		PackageName              string `json:"packageName"`
		TestNotification         any    `json:"testNotification"`
		SubscriptionNotification *struct {
			NotificationType int    `json:"notificationType"`
			PurchaseToken    string `json:"purchaseToken"`
			SubscriptionID   string `json:"subscriptionId"`
		} `json:"subscriptionNotification"`
		OneTimeProductNotification *struct {
			NotificationType int    `json:"notificationType"`
			PurchaseToken    string `json:"purchaseToken"`
			SKU              string `json:"sku"`
		} `json:"oneTimeProductNotification"`
		VoidedPurchaseNotification *struct {
			PurchaseToken string `json:"purchaseToken"`
			OrderID       string `json:"orderId"`
			ProductType   int    `json:"productType"`
		} `json:"voidedPurchaseNotification"`
	}
	if err := json.Unmarshal(decoded, &note); err != nil {
		slog.Warn("billing.play_rtdn_bad_payload", "messageId", envelope.Message.MessageID)
		return nil
	}
	if note.TestNotification != nil {
		slog.Info("billing.play_rtdn_test_ok", "packageName", note.PackageName)
		return nil
	}
	if e.playClient == nil {
		return ErrStoreNotConfigured
	}
	if note.PackageName != "" && note.PackageName != e.playClient.PackageName() {
		slog.Warn("billing.play_rtdn_wrong_package", "got", note.PackageName)
		return nil
	}

	if sub := note.SubscriptionNotification; sub != nil && strings.TrimSpace(sub.PurchaseToken) != "" {
		tok := strings.TrimSpace(sub.PurchaseToken)
		info, err := e.playClient.GetSubscription(ctx, tok)
		if err != nil {
			if errors.Is(err, ErrStoreTokenInvalid) {
				return nil
			}
			return err
		}
		if info.ProductID == "" {
			info.ProductID = normalizeProductID(sub.SubscriptionID)
		}
		if sub.NotificationType == 12 { // SUBSCRIPTION_REVOKED
			return e.clawbackByTokenOrOrder(ctx, StorePlay, tok, info.OrderID, info.ProductID, PurchaseTypeSubscription)
		}
		if _, err := e.applyPlaySubscription(ctx, "", "", tok, info); err != nil {
			if errors.Is(err, ErrUnknownStoreProduct) {
				return nil
			}
			return err
		}
		if !info.Acknowledged && (info.State == "active" || info.State == "grace" || info.State == "canceled") {
			if aErr := e.playClient.AcknowledgeSubscription(ctx, info.ProductID, tok); aErr != nil {
				slog.Warn("billing.play_rtdn_ack_failed", "err", aErr)
			} else {
				_, _ = e.db.ExecContext(ctx, `UPDATE store_purchases SET acknowledged = 1, updated_at = ? WHERE store = ? AND store_token = ?`,
					e.now().Format(time.RFC3339), StorePlay, tok)
			}
		}
		return nil
	}

	if otp := note.OneTimeProductNotification; otp != nil && strings.TrimSpace(otp.PurchaseToken) != "" {
		tok := strings.TrimSpace(otp.PurchaseToken)
		pid := normalizeProductID(otp.SKU)
		info, err := e.playClient.GetOneTimeProduct(ctx, pid, tok)
		if err != nil {
			if errors.Is(err, ErrStoreTokenInvalid) {
				return nil
			}
			return err
		}
		if info.ProductID == "" {
			info.ProductID = pid
		}
		_, _, err = e.applyConsumablePurchase(ctx, "", "", StorePlay, tok, info.OrderID, info.ProductID, info.AccountID, info.PurchaseState, info.Consumed, info.TestPurchase)
		if err != nil {
			if errors.Is(err, ErrUnknownStoreProduct) {
				return nil
			}
			return err
		}
		if info.PurchaseState == "purchased" && !info.Consumed {
			if cErr := e.playClient.ConsumeProduct(ctx, info.ProductID, tok); cErr != nil {
				slog.Warn("billing.play_rtdn_consume_failed", "err", cErr)
			} else {
				_, _ = e.db.ExecContext(ctx, `UPDATE store_purchases SET consumed = 1, acknowledged = 1, updated_at = ? WHERE store = ? AND store_token = ?`,
					e.now().Format(time.RFC3339), StorePlay, tok)
			}
		}
		return nil
	}

	if vp := note.VoidedPurchaseNotification; vp != nil {
		return e.clawbackByTokenOrOrder(ctx, StorePlay, strings.TrimSpace(vp.PurchaseToken), strings.TrimSpace(vp.OrderID), "", "")
	}

	return nil
}

func (e *Engine) clawbackByTokenOrOrder(ctx context.Context, store, storeToken, orderID, fallbackProductID, fallbackType string) error {
	nowStr := e.now().Format(time.RFC3339)
	e.writeMu.Lock()
	defer e.writeMu.Unlock()

	tx, err := e.db.BeginTx(ctx, nil)
	if err != nil {
		return err
	}
	defer func() { _ = tx.Rollback() }()

	var owner, pType, pID, tok string
	var creditsGranted int
	if storeToken != "" {
		err = tx.QueryRow(`SELECT owner, purchase_type, product_id, store_token, credits_granted FROM store_purchases WHERE store = ? AND store_token = ?`,
			store, storeToken).Scan(&owner, &pType, &pID, &tok, &creditsGranted)
	} else {
		err = sql.ErrNoRows
	}
	if errors.Is(err, sql.ErrNoRows) && orderID != "" {
		err = tx.QueryRow(`SELECT owner, purchase_type, product_id, store_token, credits_granted FROM store_purchases WHERE store = ? AND latest_tx_id = ?`,
			store, orderID).Scan(&owner, &pType, &pID, &tok, &creditsGranted)
	}
	if errors.Is(err, sql.ErrNoRows) {
		return tx.Commit()
	}
	if err != nil {
		return err
	}
	if pID == "" {
		pID = fallbackProductID
	}
	if pType == "" {
		pType = fallbackType
	}
	var pack int
	_ = tx.QueryRow(`SELECT pack_credits FROM credit_balances WHERE owner = ?`, owner).Scan(&pack)
	if err := e.clawbackTokenTx(tx, store, tok, owner, pack, pID, pType, creditsGranted, "store_refund_clawback", nowStr); err != nil {
		return err
	}
	return tx.Commit()
}

// HandleAppleNotification processes an App Store Server Notification V2 hint,
// including automatic Apple Consumption API replies for CONSUMPTION_REQUEST events.
func (e *Engine) HandleAppleNotification(ctx context.Context, signedPayload string) error {
	hint, err := DecodeAppleNotificationHint(signedPayload)
	if err != nil {
		slog.Warn("billing.apple_notification_unreadable", "err", err)
		return nil
	}
	if hint.NotificationType == "TEST" || (hint.TransactionID == "" && hint.OriginalTransactionID == "") {
		slog.Info("billing.apple_notification_noop", "type", hint.NotificationType)
		return nil
	}
	if e.appleClient == nil {
		return ErrStoreNotConfigured
	}
	if hint.BundleID != "" && hint.BundleID != e.appleClient.BundleID() {
		slog.Warn("billing.apple_notification_wrong_bundle", "got", hint.BundleID)
		return nil
	}

	if hint.NotificationType == "CONSUMPTION_REQUEST" {
		return e.handleAppleConsumptionRequest(ctx, hint)
	}

	// Consumable refund or transaction event
	if packProductCredits[hint.ProductID] > 0 || strings.EqualFold(hint.Type, "Consumable") {
		if hint.TransactionID == "" {
			return nil
		}
		txInfo, err := e.appleClient.GetTransaction(ctx, hint.TransactionID)
		if err != nil {
			if errors.Is(err, ErrStoreTokenInvalid) {
				return nil
			}
			return err
		}
		if txInfo.RevocationDate != nil {
			return e.clawbackByTokenOrOrder(ctx, StoreAppStore, txInfo.TransactionID, txInfo.TransactionID, txInfo.ProductID, PurchaseTypeConsumable)
		}
		_, _, err = e.applyConsumablePurchase(ctx, "", "", StoreAppStore, txInfo.TransactionID, txInfo.TransactionID, txInfo.ProductID, txInfo.AppAccountToken, "purchased", true, txInfo.TestPurchase)
		if errors.Is(err, ErrUnknownStoreProduct) {
			return nil
		}
		return err
	}

	// Subscription event: always re-read live status from Apple
	otid := firstNonEmptyStr(hint.OriginalTransactionID, hint.TransactionID)
	if otid == "" {
		return nil
	}
	sub, err := e.appleClient.GetSubscription(ctx, otid)
	if err != nil {
		if errors.Is(err, ErrStoreTokenInvalid) {
			return nil
		}
		return err
	}
	if hint.NotificationType == "REFUND" || hint.NotificationType == "REVOKE" {
		return e.clawbackByTokenOrOrder(ctx, StoreAppStore, otid, sub.TransactionID, sub.ProductID, PurchaseTypeSubscription)
	}
	if _, err := e.applyAppleSubscription(ctx, "", "", sub); err != nil {
		if errors.Is(err, ErrUnknownStoreProduct) {
			return nil
		}
		return err
	}
	return nil
}

func (e *Engine) handleAppleConsumptionRequest(ctx context.Context, hint *AppleNotificationHint) error {
	txID := firstNonEmptyStr(hint.TransactionID, hint.OriginalTransactionID)
	if txID == "" {
		return nil
	}
	txInfo, err := e.appleClient.GetTransaction(ctx, txID)
	if err != nil {
		if errors.Is(err, ErrStoreTokenInvalid) {
			return nil
		}
		return err
	}

	var owner, pType string
	var creditsGranted int
	err = e.db.QueryRowContext(ctx, `SELECT owner, purchase_type, credits_granted FROM store_purchases WHERE store = ? AND (store_token = ? OR latest_tx_id = ?) LIMIT 1`,
		StoreAppStore, txInfo.TransactionID, txInfo.TransactionID).Scan(&owner, &pType, &creditsGranted)
	if errors.Is(err, sql.ErrNoRows) && txInfo.OriginalTransactionID != "" {
		err = e.db.QueryRowContext(ctx, `SELECT owner, purchase_type, credits_granted FROM store_purchases WHERE store = ? AND store_token = ? LIMIT 1`,
			StoreAppStore, txInfo.OriginalTransactionID).Scan(&owner, &pType, &creditsGranted)
	}
	if errors.Is(err, sql.ErrNoRows) && txInfo.AppAccountToken != "" {
		_ = e.db.QueryRowContext(ctx, `SELECT owner FROM credit_balances WHERE LOWER(billing_account_token) = ?`,
			strings.ToLower(txInfo.AppAccountToken)).Scan(&owner)
	}
	if owner == "" {
		slog.Warn("billing.apple_consumption_unknown_owner", "txId", txInfo.TransactionID)
		return nil
	}

	since := ""
	if txInfo.PurchaseDate != nil {
		since = txInfo.PurchaseDate.UTC().Format(time.RFC3339)
	}
	var spent int
	if since != "" {
		_ = e.db.QueryRowContext(ctx, `SELECT COALESCE(SUM(ABS(delta)), 0) FROM credit_ledger
			WHERE owner = ? AND delta < 0 AND reason IN ('touch_up','wardrobe_fit_touch_up','mannequin','wardrobe_fit_mannequin') AND created_at >= ?`,
			owner, since).Scan(&spent)
	} else {
		_ = e.db.QueryRowContext(ctx, `SELECT COALESCE(SUM(ABS(delta)), 0) FROM credit_ledger
			WHERE owner = ? AND delta < 0 AND reason IN ('touch_up','wardrobe_fit_touch_up','mannequin','wardrobe_fit_mannequin')`,
			owner).Scan(&spent)
	}
	var monthly, pack int
	_ = e.db.QueryRowContext(ctx, `SELECT monthly_credits, pack_credits FROM credit_balances WHERE owner = ?`, owner).Scan(&monthly, &pack)
	currentBalance := monthly + pack

	target := creditsGranted
	if target <= 0 {
		if packProductCredits[txInfo.ProductID] > 0 {
			target = packProductCredits[txInfo.ProductID]
		} else {
			target = PlusMonthlyCredits
		}
	}

	status := 1 // not consumed
	pref := 3   // no preference
	if spent >= target || (spent > 0 && currentBalance == 0) {
		status = 3 // fully consumed
		pref = 2   // decline refund
	} else if spent > 0 {
		status = 2 // partially consumed
		pref = 2   // decline refund
	}

	req := AppleConsumptionRequest{
		CustomerConsented:     true,
		ConsumptionStatus:     status,
		Platform:              1, // Apple
		SampleContentProvided: true,
		DeliveryStatus:        0, // delivered
		RefundPreference:      pref,
	}
	if err := e.appleClient.SendConsumption(ctx, txInfo.TransactionID, req); err != nil {
		return err
	}
	slog.Info("billing.apple_consumption_sent", "owner", owner, "txId", txInfo.TransactionID, "status", status, "pref", pref, "spent", spent, "target", target)
	return nil
}

// SyncActiveSubscriptions re-verifies all active/grace/canceled subscriptions directly against Google Play / Apple.
func (e *Engine) SyncActiveSubscriptions(ctx context.Context) (int, error) {
	if e == nil || e.db == nil {
		return 0, nil
	}
	rows, err := e.db.QueryContext(ctx, `SELECT store, store_token, product_id FROM store_purchases
		WHERE purchase_type = ? AND state IN ('pending','active','grace','canceled')`, PurchaseTypeSubscription)
	if err != nil {
		return 0, err
	}
	type subRow struct {
		store     string
		token     string
		productID string
	}
	var list []subRow
	for rows.Next() {
		var r subRow
		if err := rows.Scan(&r.store, &r.token, &r.productID); err == nil {
			list = append(list, r)
		}
	}
	rows.Close()

	synced := 0
	for _, r := range list {
		switch r.store {
		case StorePlay:
			if e.playClient == nil {
				continue
			}
			info, err := e.playClient.GetSubscription(ctx, r.token)
			if err != nil {
				slog.Warn("billing.sync_play_failed", "err", err)
				continue
			}
			if info.ProductID == "" {
				info.ProductID = r.productID
			}
			if _, err := e.applyPlaySubscription(ctx, "", "", r.token, info); err == nil {
				synced++
				if !info.Acknowledged && (info.State == "active" || info.State == "grace" || info.State == "canceled") {
					_ = e.playClient.AcknowledgeSubscription(ctx, info.ProductID, r.token)
				}
			}
		case StoreAppStore:
			if e.appleClient == nil {
				continue
			}
			sub, err := e.appleClient.GetSubscription(ctx, r.token)
			if err != nil {
				slog.Warn("billing.sync_apple_failed", "err", err)
				continue
			}
			if sub.ProductID == "" {
				sub.ProductID = r.productID
			}
			if _, err := e.applyAppleSubscription(ctx, "", "", sub); err == nil {
				synced++
			}
		}
	}
	return synced, nil
}

// StopUserPlayRenewals best-effort stops auto-renewal on Google Play subscriptions when an account is deleted.
func (e *Engine) StopUserPlayRenewals(ctx context.Context, owner string) {
	if e == nil || e.db == nil || e.playClient == nil {
		return
	}
	rows, err := e.db.QueryContext(ctx, `SELECT store_token FROM store_purchases
		WHERE owner = ? AND store = ? AND purchase_type = ? AND state IN ('active','grace')`,
		strings.TrimSpace(owner), StorePlay, PurchaseTypeSubscription)
	if err != nil {
		return
	}
	var tokens []string
	for rows.Next() {
		var tok string
		if rows.Scan(&tok) == nil && tok != "" {
			tokens = append(tokens, tok)
		}
	}
	rows.Close()
	for _, tok := range tokens {
		if err := e.playClient.StopSubscriptionRenewal(ctx, tok); err != nil {
			slog.Warn("billing.stop_play_renewal_on_delete_failed", "owner", owner, "err", err)
		}
	}
}

func firstNonEmptyStr(vals ...string) string {
	for _, v := range vals {
		if s := strings.TrimSpace(v); s != "" {
			return s
		}
	}
	return ""
}
