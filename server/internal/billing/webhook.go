package billing

import (
	"context"
	"encoding/json"
	"errors"
	"fmt"
	"strings"
	"time"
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
)

type revenueCatPayload struct {
	Event struct {
		ID                 string `json:"id"`
		Type               string `json:"type"`
		AppUserID          string `json:"app_user_id"`
		OriginalAppUserID  string `json:"original_app_user_id"`
		ProductID          string `json:"product_id"`
		NewProductID       string `json:"new_product_id"`
		Store              string `json:"store"`
		PurchasedAtMs      int64  `json:"purchased_at_ms"`
		ExpirationAtMs     int64  `json:"expiration_at_ms"`
		CancelReason       string `json:"cancel_reason"`
		TransactionID      string `json:"transaction_id"`
		OriginalTxID       string `json:"original_transaction_id"`
	} `json:"event"`
}

func normalizeProductID(raw string) string {
	s := strings.TrimSpace(raw)
	if i := strings.IndexByte(s, ':'); i >= 0 {
		s = strings.TrimSpace(s[:i])
	}
	return s
}

func normalizeStore(raw string) string {
	switch strings.ToUpper(strings.TrimSpace(raw)) {
	case "APP_STORE", "MAC_APP_STORE":
		return "app_store"
	case "PLAY_STORE":
		return "play_store"
	default:
		return strings.ToLower(strings.TrimSpace(raw))
	}
}

func msToRFC3339(ms int64) string {
	if ms <= 0 {
		return ""
	}
	return time.UnixMilli(ms).UTC().Format(time.RFC3339)
}

// ApplyRevenueCatWebhook validates, deduplicates, and applies a RevenueCat webhook event atomically.
// Returns (applied, err) where applied=false indicates a duplicate event_id that was safely skipped.
func (e *Engine) ApplyRevenueCatWebhook(ctx context.Context, rawBody []byte) (bool, error) {
	if e == nil || e.db == nil {
		return false, errors.New("billing engine not initialized")
	}
	var payload revenueCatPayload
	if err := json.Unmarshal(rawBody, &payload); err != nil {
		return false, fmt.Errorf("invalid revenuecat payload: %w", err)
	}
	ev := payload.Event
	eventID := strings.TrimSpace(ev.ID)
	eventType := strings.ToUpper(strings.TrimSpace(ev.Type))
	owner := strings.TrimSpace(ev.AppUserID)
	if eventID == "" || eventType == "" {
		return false, errors.New("missing event id or type")
	}
	if owner == "" {
		owner = strings.TrimSpace(ev.OriginalAppUserID)
	}
	if owner == "" {
		return false, errors.New("missing app_user_id")
	}

	now := e.now()
	nowStr := now.Format(time.RFC3339)
	store := normalizeStore(ev.Store)
	productID := normalizeProductID(ev.ProductID)
	startStr := msToRFC3339(ev.PurchasedAtMs)
	endStr := msToRFC3339(ev.ExpirationAtMs)
	txRef := strings.TrimSpace(ev.TransactionID)
	if txRef == "" {
		txRef = eventID
	}

	e.writeMu.Lock()
	defer e.writeMu.Unlock()

	tx, err := e.db.BeginTx(ctx, nil)
	if err != nil {
		return false, err
	}
	defer func() { _ = tx.Rollback() }()

	// Deduplicate idempotently via billing_webhook_events primary key.
	res, err := tx.Exec(`INSERT OR IGNORE INTO billing_webhook_events (event_id, event_type, owner, processed_at, payload_json)
		VALUES (?, ?, ?, ?, ?)`, eventID, eventType, owner, nowStr, string(rawBody))
	if err != nil {
		return false, err
	}
	rows, _ := res.RowsAffected()
	if rows == 0 {
		return false, tx.Commit()
	}

	monthly, pack, _, compPlus, isUnlim, _, err := e.ensureAccountTx(tx, owner, "", now)
	if err != nil {
		return false, err
	}

	applyClawback := func(targetProduct, reason string) error {
		if packAmount, isPack := packProductCredits[targetProduct]; isPack {
			deduct := packAmount
			if deduct > pack {
				deduct = pack
			}
			pack -= deduct
			if _, err := tx.Exec(`UPDATE credit_balances SET pack_credits = ?, updated_at = ? WHERE owner = ?`, pack, nowStr, owner); err != nil {
				return err
			}
			_, err = tx.Exec(`INSERT OR IGNORE INTO credit_ledger (owner, delta, bucket, reason, status, idempotency_key, ref_id, created_at)
				VALUES (?, ?, 'pack', 'store_refund_clawback', 'committed', ?, ?, ?)`,
				owner, -deduct, "rc_refund:"+eventID+":p", reason, nowStr)
			return err
		}
		if plusProductIDs[targetProduct] {
			deduct := monthly
			monthly = 0
			if _, err := tx.Exec(`UPDATE credit_balances SET monthly_credits = 0, monthly_cycle_end = '', updated_at = ? WHERE owner = ?`, nowStr, owner); err != nil {
				return err
			}
			_, _ = tx.Exec(`INSERT INTO subscription_entitlements (owner, plan, store, product_id, status, current_period_start, current_period_end, rc_original_app_user_id, updated_at)
				VALUES (?, 'free', ?, ?, 'refunded', ?, ?, ?, ?)
				ON CONFLICT(owner) DO UPDATE SET plan='free', status='refunded', store=excluded.store, product_id=excluded.product_id, updated_at=excluded.updated_at`,
				owner, store, targetProduct, startStr, nowStr, ev.OriginalAppUserID, nowStr)
			if deduct > 0 {
				_, _ = tx.Exec(`INSERT OR IGNORE INTO credit_ledger (owner, delta, bucket, reason, status, idempotency_key, ref_id, created_at)
					VALUES (?, ?, 'monthly', 'store_refund_clawback', 'committed', ?, ?, ?)`,
					owner, -deduct, "rc_refund:"+eventID+":m", reason, nowStr)
			}
		}
		return nil
	}

	switch eventType {
	case "INITIAL_PURCHASE", "RENEWAL":
		if plusProductIDs[productID] {
			carry := 0
			if eventType == "RENEWAL" {
				carry = monthly
				if carry > e.rolloverCap {
					carry = e.rolloverCap
				}
			} else {
				// Initial purchase preserves any existing admin/pre-granted monthly credits up to rollover cap.
				carry = monthly
				if carry > e.rolloverCap {
					carry = e.rolloverCap
				}
			}
			newMonthly := carry + PlusMonthlyCredits
			if _, err := tx.Exec(`UPDATE credit_balances SET monthly_credits = ?, monthly_cycle_end = ?, updated_at = ? WHERE owner = ?`,
				newMonthly, endStr, nowStr, owner); err != nil {
				return false, err
			}
			if _, err := tx.Exec(`INSERT INTO subscription_entitlements (owner, plan, store, product_id, status, current_period_start, current_period_end, rc_original_app_user_id, updated_at)
				VALUES (?, 'plus', ?, ?, 'active', ?, ?, ?, ?)
				ON CONFLICT(owner) DO UPDATE SET plan='plus', store=excluded.store, product_id=excluded.product_id,
					status='active', current_period_start=excluded.current_period_start, current_period_end=excluded.current_period_end,
					rc_original_app_user_id=excluded.rc_original_app_user_id, updated_at=excluded.updated_at`,
				owner, store, productID, startStr, endStr, ev.OriginalAppUserID, nowStr); err != nil {
				return false, err
			}
			_, _ = tx.Exec(`INSERT OR IGNORE INTO credit_ledger (owner, delta, bucket, reason, status, idempotency_key, ref_id, created_at)
				VALUES (?, ?, 'monthly', 'plus_cycle_grant', 'committed', ?, ?, ?)`,
				owner, PlusMonthlyCredits, "rc_sub:"+eventID, txRef, nowStr)
		}

	case "NON_RENEWING_PURCHASE":
		if credits, ok := packProductCredits[productID]; ok {
			if _, err := tx.Exec(`UPDATE credit_balances SET pack_credits = pack_credits + ?, updated_at = ? WHERE owner = ?`,
				credits, nowStr, owner); err != nil {
				return false, err
			}
			_, _ = tx.Exec(`INSERT OR IGNORE INTO credit_ledger (owner, delta, bucket, reason, status, idempotency_key, ref_id, created_at)
				VALUES (?, ?, 'pack', 'pack_purchase', 'committed', ?, ?, ?)`,
				owner, credits, "rc_pack:"+eventID, txRef, nowStr)
		}

	case "PRODUCT_CHANGE":
		nextProd := normalizeProductID(ev.NewProductID)
		if nextProd == "" {
			nextProd = productID
		}
		if plusProductIDs[nextProd] {
			_, _ = tx.Exec(`INSERT INTO subscription_entitlements (owner, plan, store, product_id, status, current_period_start, current_period_end, rc_original_app_user_id, updated_at)
				VALUES (?, 'plus', ?, ?, 'active', ?, ?, ?, ?)
				ON CONFLICT(owner) DO UPDATE SET plan='plus', product_id=excluded.product_id, status='active',
					current_period_end=CASE WHEN excluded.current_period_end != '' THEN excluded.current_period_end ELSE subscription_entitlements.current_period_end END,
					updated_at=excluded.updated_at`,
				owner, store, nextProd, startStr, endStr, ev.OriginalAppUserID, nowStr)
		}

	case "UNCANCELLATION":
		_, _ = tx.Exec(`UPDATE subscription_entitlements SET status='active', updated_at=? WHERE owner=?`, nowStr, owner)

	case "BILLING_ISSUE":
		_, _ = tx.Exec(`UPDATE subscription_entitlements SET status='grace', updated_at=? WHERE owner=?`, nowStr, owner)

	case "CANCELLATION":
		// RevenueCat marks immediate refunds with cancel_reason == CUSTOMER_SUPPORT.
		if strings.EqualFold(strings.TrimSpace(ev.CancelReason), "CUSTOMER_SUPPORT") {
			if err := applyClawback(productID, "cancellation_customer_support"); err != nil {
				return false, err
			}
		}
		// Standard user cancellation keeps Plus active until current_period_end / EXPIRATION.

	case "EXPIRATION":
		if _, err := tx.Exec(`UPDATE credit_balances SET monthly_credits = 0, monthly_cycle_end = '', updated_at = ? WHERE owner = ?`, nowStr, owner); err != nil {
			return false, err
		}
		_, _ = tx.Exec(`UPDATE subscription_entitlements SET plan='free', status='expired', updated_at=? WHERE owner=?`, nowStr, owner)

	case "REFUND":
		if err := applyClawback(productID, "store_refund"); err != nil {
			return false, err
		}
	}

	// Keep users.plan synced for visibility if row exists (never downgrade hidden Unlimited accounts).
	plan := PlanFree
	if e.isUnlimitedTx(owner, isUnlim) {
		plan = PlanUnlimited
	} else if e.isPlusTx(tx, owner, compPlus, false, now) {
		plan = PlanPlus
	}
	_, _ = tx.Exec(`UPDATE users SET plan = ? WHERE uid = ?`, plan, owner)

	if err := tx.Commit(); err != nil {
		return false, err
	}
	return true, nil
}
