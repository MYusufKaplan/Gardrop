package billing

import (
	"context"
	"database/sql"
	"errors"
	"fmt"
	"path/filepath"
	"sync"
	"testing"
	"time"

	"gardrop-server/internal/database"
)

func newTestDB(t *testing.T) *sql.DB {
	t.Helper()
	dbPath := filepath.Join(t.TempDir(), "test.db")
	db, err := database.Init(dbPath)
	if err != nil {
		t.Fatalf("database.Init failed: %v", err)
	}
	t.Cleanup(func() { _ = db.Close() })
	return db
}

func insertClothingRow(t *testing.T, db *sql.DB, owner, uid string, archived int) {
	t.Helper()
	now := time.Now().UTC().Format(time.RFC3339)
	_, err := db.Exec(`INSERT INTO clothing_items (uid, owner, name, imagePath, category, isArchived, createdAt, updatedAt)
		VALUES (?, ?, ?, 'x.jpg', 'Üst Giyim', ?, ?, ?)`, uid, owner, "Item "+uid, archived, now, now)
	if err != nil {
		t.Fatalf("insert clothing failed: %v", err)
	}
}

func TestWelcomeDripAndAntiFarming(t *testing.T) {
	db := newTestDB(t)
	now := time.Date(2026, 12, 29, 10, 0, 0, 0, time.UTC)
	eng := NewEngineWithConfig(db, Config{
		Mode:          ModeOn,
		ClaimHashSalt: "test-salt",
		Now:           func() time.Time { return now },
	})
	ctx := context.Background()

	// Signup grants +2 welcome credits (stage 1)
	st, err := eng.GetStatus(ctx, "u1", "alice@example.com")
	if err != nil {
		t.Fatal(err)
	}
	if st.TotalCredits != 2 || st.PackCredits != 2 || st.WelcomeStage != 1 || st.ItemsNeededForBonus != 3 {
		t.Fatalf("unexpected signup status: %+v", st)
	}

	// Archived items must not count toward 3-item bonus
	insertClothingRow(t, db, "u1", "c1", 0)
	insertClothingRow(t, db, "u1", "c2", 0)
	insertClothingRow(t, db, "u1", "c-arch", 1)
	unlocked, err := eng.MaybeUnlockWelcomeBonus(ctx, "u1", "alice@example.com")
	if err != nil || unlocked {
		t.Fatalf("should not unlock with 2 active + 1 archived: unlocked=%v err=%v", unlocked, err)
	}

	// 3rd active item unlocks +4 bonus credits (total 6)
	insertClothingRow(t, db, "u1", "c3", 0)
	unlocked, err = eng.MaybeUnlockWelcomeBonus(ctx, "u1", "alice@example.com")
	if err != nil || !unlocked {
		t.Fatalf("expected unlock on 3rd item: unlocked=%v err=%v", unlocked, err)
	}
	st, _ = eng.GetStatus(ctx, "u1", "alice@example.com")
	if st.TotalCredits != 6 || st.WelcomeStage != 2 || st.ItemsNeededForBonus != 0 {
		t.Fatalf("unexpected post-bonus status: %+v", st)
	}

	// 4th item is idempotent
	insertClothingRow(t, db, "u1", "c4", 0)
	unlocked, err = eng.MaybeUnlockWelcomeBonus(ctx, "u1", "alice@example.com")
	if err != nil || unlocked {
		t.Fatalf("expected no duplicate unlock on 4th item: unlocked=%v err=%v", unlocked, err)
	}

	// Simulate DeleteAccount recording claim hashes, then deleting balance
	tx, err := db.Begin()
	if err != nil {
		t.Fatal(err)
	}
	if err := eng.RecordDeletionClaims(tx, "u1", "Alice@Example.com"); err != nil {
		t.Fatal(err)
	}
	_, _ = tx.Exec(`DELETE FROM credit_balances WHERE owner = 'u1'`)
	_, _ = tx.Exec(`DELETE FROM clothing_items WHERE owner = 'u1'`)
	if err := tx.Commit(); err != nil {
		t.Fatal(err)
	}

	// Re-signing up with same email (even new UID) grants 0 welcome credits
	st2, err := eng.GetStatus(ctx, "u2", "alice@example.com")
	if err != nil {
		t.Fatal(err)
	}
	if st2.TotalCredits != 0 || st2.WelcomeStage != 2 {
		t.Fatalf("expected 0 welcome credits after re-signup, got %+v", st2)
	}
	// Re-signing up with same UID and different email also yields 0
	_, _ = db.Exec(`DELETE FROM credit_balances WHERE owner = 'u1'`)
	st3, err := eng.GetStatus(ctx, "u1", "other@example.com")
	if err != nil {
		t.Fatal(err)
	}
	if st3.TotalCredits != 0 || st3.WelcomeStage != 2 {
		t.Fatalf("expected 0 welcome credits for reused UID, got %+v", st3)
	}
}

func TestMonthlyBeforePackAndRefundBuckets(t *testing.T) {
	db := newTestDB(t)
	now := time.Date(2026, 12, 29, 10, 0, 0, 0, time.UTC)
	eng := NewEngineWithConfig(db, Config{
		Mode: ModeOn,
		Now:  func() time.Time { return now },
	})
	ctx := context.Background()

	// Signup grants +2 pack credits; grant +1 monthly credit -> total 3
	if _, err := eng.AdminGrantCredits(ctx, "u1", 1, 0, nil, nil, "seed"); err != nil {
		t.Fatal(err)
	}

	// Reserve 2 credits: must spend 1 monthly + 1 pack
	res, err := eng.ReserveCredits(ctx, "u1", "", 2, "mannequin", "req-1")
	if err != nil {
		t.Fatal(err)
	}
	if res.FromMonthly != 1 || res.FromPack != 1 {
		t.Fatalf("expected split (1 monthly, 1 pack), got (%d, %d)", res.FromMonthly, res.FromPack)
	}

	st, _ := eng.GetStatus(ctx, "u1", "")
	if st.MonthlyCredits != 0 || st.PackCredits != 1 {
		t.Fatalf("expected (0 monthly, 1 pack) while reserved, got (%d, %d)", st.MonthlyCredits, st.PackCredits)
	}

	// Refund must restore exact originating buckets
	if err := eng.RefundReservation(ctx, res, "gemini error"); err != nil {
		t.Fatal(err)
	}
	st, _ = eng.GetStatus(ctx, "u1", "")
	if st.MonthlyCredits != 1 || st.PackCredits != 2 {
		t.Fatalf("expected (1 monthly, 2 pack) after refund, got (%d, %d)", st.MonthlyCredits, st.PackCredits)
	}

	// Hourly refund cap stops spam refunds after MaxHourlyRefunds (1 already used above -> i=0..8 succeed, i=9 hits cap)
	for i := 0; i < MaxHourlyRefunds; i++ {
		r, err := eng.ReserveCredits(ctx, "u1", "", 1, "touch_up", fmt.Sprintf("spam-%d", i))
		if err != nil {
			t.Fatalf("reserve %d failed: %v", i, err)
		}
		if err := eng.RefundReservation(ctx, r, "safety_block"); err != nil {
			t.Fatalf("refund %d failed: %v", i, err)
		}
	}
	st, _ = eng.GetStatus(ctx, "u1", "")
	if st.MonthlyCredits != 0 || st.PackCredits != 2 {
		t.Fatalf("expected hourly refund cap to keep 1 monthly credit on 11th refund, got monthly=%d pack=%d", st.MonthlyCredits, st.PackCredits)
	}
}

func TestConcurrentDoubleTapBlocked(t *testing.T) {
	db := newTestDB(t)
	eng := NewEngineWithConfig(db, Config{Mode: ModeOn})
	ctx := context.Background()

	var wg sync.WaitGroup
	errs := make(chan error, 2)
	resCh := make(chan *Reservation, 2)
	for i := 0; i < 2; i++ {
		wg.Add(1)
		go func(idx int) {
			defer wg.Done()
			r, err := eng.ReserveCredits(ctx, "u1", "", 1, "touch_up", fmt.Sprintf("dbl-%d", idx))
			if err != nil {
				errs <- err
				return
			}
			resCh <- r
		}(i)
	}
	wg.Wait()
	close(errs)
	close(resCh)

	if len(resCh) != 1 || len(errs) != 1 {
		t.Fatalf("expected 1 success & 1 concurrent error, got successes=%d errs=%d", len(resCh), len(errs))
	}
	err := <-errs
	var concErr *ConcurrentGenerationError
	if !errors.As(err, &concErr) {
		t.Fatalf("expected ConcurrentGenerationError, got %T: %v", err, err)
	}
	r := <-resCh
	_ = eng.CommitReservation(ctx, r)

	// After commit releases lock, next request succeeds
	r2, err := eng.ReserveCredits(ctx, "u1", "", 1, "touch_up", "after")
	if err != nil {
		t.Fatalf("expected post-commit reserve to succeed, got %v", err)
	}
	_ = eng.CommitReservation(ctx, r2)

	// Now balance is 0 -> InsufficientCreditsError
	_, err = eng.ReserveCredits(ctx, "u1", "", 1, "touch_up", "empty")
	var insErr *InsufficientCreditsError
	if !errors.As(err, &insErr) || insErr.Required != 1 || insErr.Balance != 0 {
		t.Fatalf("expected InsufficientCreditsError(1,0), got %v", err)
	}
}

func TestShadowModeVsOnModeAndQuotas(t *testing.T) {
	db := newTestDB(t)
	now := time.Date(2026, 12, 29, 10, 0, 0, 0, time.UTC)
	shadow := NewEngineWithConfig(db, Config{
		Mode: ModeShadow,
		Now:  func() time.Time { return now },
	})
	ctx := context.Background()

	// Shadow mode never blocks or drains credits even beyond limit
	for i := 0; i < 12; i++ {
		if err := shadow.ConsumeQuota(ctx, "u1", "", QuotaAutoFill, 1, false); err != nil {
			t.Fatalf("shadow mode must not block: %v", err)
		}
	}
	if err := shadow.ConsumeQuota(ctx, "u1", "", QuotaWardrobeAnalysis("style_dna"), 1, true); err != nil {
		t.Fatalf("shadow mode must not block plus-only: %v", err)
	}
	r, err := shadow.ReserveCredits(ctx, "u1", "", 99, "mannequin", "sh-1")
	if err != nil || !r.Noop {
		t.Fatalf("shadow reserve should be noop: err=%v noop=%v", err, r.Noop)
	}

	// Switch to ON mode on same DB
	on := NewEngineWithConfig(db, Config{
		Mode: ModeOn,
		Now:  func() time.Time { return now },
	})
	err = on.ConsumeQuota(ctx, "u1", "", QuotaAutoFill, 1, false)
	var qErr *QuotaExceededError
	if !errors.As(err, &qErr) || qErr.Limit != 10 {
		t.Fatalf("expected QuotaExceededError(10), got %v", err)
	}

	err = on.ConsumeQuota(ctx, "u1", "", QuotaWardrobeAnalysis("style_dna"), 1, true)
	var pErr *PlusRequiredError
	if !errors.As(err, &pErr) || pErr.Feature != "style_dna" {
		t.Fatalf("expected PlusRequiredError(style_dna), got %v", err)
	}

	// Free backfill_items is also Plus-only
	rem, isPlus, err := on.RemainingQuota(ctx, "u1", "", QuotaBackfillItems)
	if err != nil || isPlus || rem != 0 {
		t.Fatalf("expected Free backfill remaining=0, got rem=%d isPlus=%v err=%v", rem, isPlus, err)
	}

	// Complimentary Plus unlocks both
	comp := true
	if _, err := on.AdminGrantCredits(ctx, "u1", 0, 0, &comp, nil, "founder"); err != nil {
		t.Fatal(err)
	}
	if err := on.ConsumeQuota(ctx, "u1", "", QuotaWardrobeAnalysis("style_dna"), 1, true); err != nil {
		t.Fatalf("expected Plus to allow style_dna, got %v", err)
	}
}

func TestRevenueCatWebhookRolloverAndClawback(t *testing.T) {
	db := newTestDB(t)
	now := time.Date(2026, 12, 29, 10, 0, 0, 0, time.UTC)
	eng := NewEngineWithConfig(db, Config{
		Mode:        ModeOn,
		RolloverCap: 10,
		Now:         func() time.Time { return now },
	})
	ctx := context.Background()
	endMs := now.AddDate(0, 1, 0).UnixMilli()

	initPayload := fmt.Sprintf(`{"event":{"id":"ev-1","type":"INITIAL_PURCHASE","app_user_id":"u1","product_id":"ruella_plus_monthly","store":"PLAY_STORE","purchased_at_ms":%d,"expiration_at_ms":%d,"transaction_id":"tx-1"}}`, now.UnixMilli(), endMs)
	applied, err := eng.ApplyRevenueCatWebhook(ctx, []byte(initPayload))
	if err != nil || !applied {
		t.Fatalf("initial purchase failed: applied=%v err=%v", applied, err)
	}
	// Duplicate webhook is a safe no-op
	applied, err = eng.ApplyRevenueCatWebhook(ctx, []byte(initPayload))
	if err != nil || applied {
		t.Fatalf("expected duplicate webhook skip: applied=%v err=%v", applied, err)
	}

	st, _ := eng.GetStatus(ctx, "u1", "")
	if st.Plan != PlanPlus || st.MonthlyCredits != 30 || st.PackCredits != 2 {
		t.Fatalf("unexpected after initial purchase: %+v", st)
	}

	// Spend 5 credits (from monthly -> 25 remaining)
	res, err := eng.ReserveCredits(ctx, "u1", "", 5, "touch_up", "use-5")
	if err != nil {
		t.Fatal(err)
	}
	_ = eng.CommitReservation(ctx, res)

	// Renewal with 25 unused monthly credits caps rollover at 10 -> 10 + 30 = 40
	renewPayload := fmt.Sprintf(`{"event":{"id":"ev-2","type":"RENEWAL","app_user_id":"u1","product_id":"ruella_plus_monthly","store":"PLAY_STORE","purchased_at_ms":%d,"expiration_at_ms":%d}}`, now.UnixMilli(), now.AddDate(0, 2, 0).UnixMilli())
	if _, err := eng.ApplyRevenueCatWebhook(ctx, []byte(renewPayload)); err != nil {
		t.Fatal(err)
	}
	st, _ = eng.GetStatus(ctx, "u1", "")
	if st.MonthlyCredits != 40 || st.PackCredits != 2 {
		t.Fatalf("expected rollover cap 40 monthly / 2 pack, got (%d, %d)", st.MonthlyCredits, st.PackCredits)
	}

	// Buy 20-credit pack -> pack_credits 22
	packPayload := `{"event":{"id":"ev-3","type":"NON_RENEWING_PURCHASE","app_user_id":"u1","product_id":"ruella_credits_20","store":"APP_STORE"}}`
	if _, err := eng.ApplyRevenueCatWebhook(ctx, []byte(packPayload)); err != nil {
		t.Fatal(err)
	}
	st, _ = eng.GetStatus(ctx, "u1", "")
	if st.PackCredits != 22 {
		t.Fatalf("expected 22 pack credits, got %d", st.PackCredits)
	}

	// Expiration zeroes monthly but preserves pack credits
	expPayload := `{"event":{"id":"ev-4","type":"EXPIRATION","app_user_id":"u1","product_id":"ruella_plus_monthly","store":"PLAY_STORE"}}`
	if _, err := eng.ApplyRevenueCatWebhook(ctx, []byte(expPayload)); err != nil {
		t.Fatal(err)
	}
	st, _ = eng.GetStatus(ctx, "u1", "")
	if st.Plan != PlanFree || st.MonthlyCredits != 0 || st.PackCredits != 22 {
		t.Fatalf("expected free / 0 monthly / 22 pack on expiration, got %+v", st)
	}

	// Refund on 150-credit pack when user only has 22 floors at 0
	refPayload := `{"event":{"id":"ev-5","type":"REFUND","app_user_id":"u1","product_id":"ruella_credits_150","store":"APP_STORE"}}`
	if _, err := eng.ApplyRevenueCatWebhook(ctx, []byte(refPayload)); err != nil {
		t.Fatal(err)
	}
	st, _ = eng.GetStatus(ctx, "u1", "")
	if st.PackCredits != 0 {
		t.Fatalf("expected pack credits floored at 0 on clawback, got %d", st.PackCredits)
	}
}

func TestRevenueCatWebhookPlayColonSuffix(t *testing.T) {
	db := newTestDB(t)
	now := time.Date(2026, 12, 29, 10, 0, 0, 0, time.UTC)
	eng := NewEngineWithConfig(db, Config{
		Mode:        ModeOn,
		RolloverCap: 10,
		Now:         func() time.Time { return now },
	})
	ctx := context.Background()
	endMs := now.AddDate(0, 1, 0).UnixMilli()
	annualEndMs := now.AddDate(1, 0, 0).UnixMilli()

	// Play Billing v5+ sends subscription_id:base_plan_id
	initPayload := fmt.Sprintf(`{"event":{"id":"play-1","type":"INITIAL_PURCHASE","app_user_id":"p1","product_id":"ruella_plus_monthly:monthly","store":"PLAY_STORE","purchased_at_ms":%d,"expiration_at_ms":%d,"transaction_id":"tx-p1"}}`, now.UnixMilli(), endMs)
	if applied, err := eng.ApplyRevenueCatWebhook(ctx, []byte(initPayload)); err != nil || !applied {
		t.Fatalf("play initial purchase failed: applied=%v err=%v", applied, err)
	}
	st, err := eng.GetStatus(ctx, "p1", "")
	if err != nil {
		t.Fatal(err)
	}
	if st.Plan != PlanPlus || st.MonthlyCredits != 30 || st.PackCredits != 2 {
		t.Fatalf("unexpected after play initial purchase: %+v", st)
	}

	// Product change to annual colon format
	changePayload := fmt.Sprintf(`{"event":{"id":"play-2","type":"PRODUCT_CHANGE","app_user_id":"p1","product_id":"ruella_plus_monthly:monthly","new_product_id":"ruella_plus_annual:annual","store":"PLAY_STORE","purchased_at_ms":%d,"expiration_at_ms":%d}}`, now.UnixMilli(), annualEndMs)
	if _, err := eng.ApplyRevenueCatWebhook(ctx, []byte(changePayload)); err != nil {
		t.Fatal(err)
	}
	var storedProd string
	if err := db.QueryRow(`SELECT product_id FROM subscription_entitlements WHERE owner = 'p1'`).Scan(&storedProd); err != nil {
		t.Fatal(err)
	}
	if storedProd != "ruella_plus_annual" {
		t.Fatalf("expected canonical product_id ruella_plus_annual, got %q", storedProd)
	}

	// One-time product with purchase option suffix
	packPayload := `{"event":{"id":"play-3","type":"NON_RENEWING_PURCHASE","app_user_id":"p1","product_id":"ruella_credits_20:default","store":"PLAY_STORE"}}`
	if _, err := eng.ApplyRevenueCatWebhook(ctx, []byte(packPayload)); err != nil {
		t.Fatal(err)
	}
	st, _ = eng.GetStatus(ctx, "p1", "")
	if st.PackCredits != 22 {
		t.Fatalf("expected 22 pack credits after colon-suffixed pack, got %d", st.PackCredits)
	}

	// Refund on annual colon format -> clawback
	refundPayload := `{"event":{"id":"play-4","type":"REFUND","app_user_id":"p1","product_id":"ruella_plus_annual:annual","store":"PLAY_STORE"}}`
	if _, err := eng.ApplyRevenueCatWebhook(ctx, []byte(refundPayload)); err != nil {
		t.Fatal(err)
	}
	st, _ = eng.GetStatus(ctx, "p1", "")
	if st.Plan != PlanFree || st.MonthlyCredits != 0 {
		t.Fatalf("expected free / 0 monthly after play refund clawback, got %+v", st)
	}
}

func TestDailyBudgetCircuitBreaker(t *testing.T) {
	db := newTestDB(t)
	now := time.Date(2026, 12, 29, 10, 0, 0, 0, time.UTC)
	eng := NewEngineWithConfig(db, Config{
		Mode:           ModeOn,
		DailyBudgetUSD: 1.0,
		Now:            func() time.Time { return now },
	})
	ctx := context.Background()

	// Seed $1.50 spend today
	_, err := db.Exec(`INSERT INTO ai_usage_events (owner, feature, model, cost_micros_usd, created_at)
		VALUES ('someone', 'mannequin', 'gemini-3.1-flash-image', 1500000, ?)`, now.Format(time.RFC3339))
	if err != nil {
		t.Fatal(err)
	}

	// Free user is blocked by circuit breaker
	_, err = eng.ReserveCredits(ctx, "free-user", "", 1, "touch_up", "cb-free")
	var cbErr *DailyBudgetExceededError
	if !errors.As(err, &cbErr) {
		t.Fatalf("expected DailyBudgetExceededError for free user, got %v", err)
	}

	// Plus user is NOT blocked by circuit breaker
	comp := true
	if _, err := eng.AdminGrantCredits(ctx, "plus-user", 5, 0, &comp, nil, "plus"); err != nil {
		t.Fatal(err)
	}
	res, err := eng.ReserveCredits(ctx, "plus-user", "", 1, "touch_up", "cb-plus")
	if err != nil {
		t.Fatalf("expected plus user allowed past daily breaker, got %v", err)
	}
	_ = eng.CommitReservation(ctx, res)
}

func TestTouchUpTokenLifecycle(t *testing.T) {
	db := newTestDB(t)
	cur := time.Date(2026, 12, 29, 10, 0, 0, 0, time.UTC)
	eng := NewEngineWithConfig(db, Config{
		Mode:          ModeOn,
		ClaimHashSalt: "tok-salt",
		Now:           func() time.Time { return cur },
	})
	tok := eng.IssueTouchUpToken("u1", "users/u1/abc.jpg")
	if !eng.VerifyTouchUpToken(tok, "u1", "users/u1/abc.jpg") {
		t.Fatal("expected valid touchUpToken")
	}
	if eng.VerifyTouchUpToken(tok, "u2", "users/u1/abc.jpg") {
		t.Fatal("expected wrong owner rejection")
	}
	if eng.VerifyTouchUpToken(tok, "u1", "users/u1/other.jpg") {
		t.Fatal("expected wrong path rejection")
	}
	cur = cur.Add(11 * time.Minute)
	if eng.VerifyTouchUpToken(tok, "u1", "users/u1/abc.jpg") {
		t.Fatal("expected expired token rejection")
	}
}

func TestSyncComplimentaryPlusUsers(t *testing.T) {
	db := newTestDB(t)
	eng := NewEngineWithConfig(db, Config{
		Mode:                   ModeShadow,
		ComplimentaryPlusUsers: []string{"yusuf-uid", "yusra-uid"},
	})
	ctx := context.Background()

	if err := eng.SyncComplimentaryPlusUsers(ctx); err != nil {
		t.Fatal(err)
	}
	// Second run must be idempotent (must not double-grant monthly credits)
	if err := eng.SyncComplimentaryPlusUsers(ctx); err != nil {
		t.Fatal(err)
	}

	st, err := eng.GetStatus(ctx, "yusuf-uid", "")
	if err != nil {
		t.Fatal(err)
	}
	if st.Plan != PlanPlus || st.MonthlyCredits != PlusMonthlyCredits || st.PackCredits != WelcomeSignupCredits {
		t.Fatalf("unexpected comp Plus status: %+v", st)
	}
}

func TestHiddenUnlimitedAccount(t *testing.T) {
	db := newTestDB(t)
	now := time.Date(2026, 12, 29, 10, 0, 0, 0, time.UTC)
	eng := NewEngineWithConfig(db, Config{
		Mode:           ModeOn,
		DailyBudgetUSD: 0.50,
		UnlimitedUsers: []string{"yusuf-uid", "yusra-uid"},
		Now:            func() time.Time { return now },
	})
	ctx := context.Background()

	if err := eng.SyncUnlimitedUsers(ctx); err != nil {
		t.Fatal(err)
	}
	// Exceed daily AI budget
	_, _ = db.Exec(`INSERT INTO ai_usage_events (owner, feature, model, cost_micros_usd, created_at)
		VALUES ('other', 'mannequin', 'gemini-3.1-flash-image', 2000000, ?)`, now.Format(time.RFC3339))

	st, err := eng.GetStatus(ctx, "yusuf-uid", "")
	if err != nil {
		t.Fatal(err)
	}
	if st.Plan != PlanUnlimited || !st.IsUnlimited || !st.BulkUploadAllowed || st.TotalCredits != 0 {
		t.Fatalf("unexpected unlimited status: %+v", st)
	}

	res, err := eng.ReserveCredits(ctx, "yusuf-uid", "", 100, "mannequin", "u-1")
	if err != nil || !res.Noop {
		t.Fatalf("expected unlimited reserve noop success, got err=%v noop=%v", err, res.Noop)
	}
	if err := eng.ConsumeQuota(ctx, "yusuf-uid", "", QuotaAutoFill, 500, false); err != nil {
		t.Fatalf("expected unlimited auto_fill bypass, got %v", err)
	}
	if err := eng.ConsumeQuota(ctx, "yusuf-uid", "", QuotaWardrobeAnalysis("style_dna"), 1, true); err != nil {
		t.Fatalf("expected unlimited style_dna bypass, got %v", err)
	}

	summary, err := eng.GetAdminSummary(ctx)
	if err != nil {
		t.Fatal(err)
	}
	if summary.UnlimitedUsers != 2 || summary.TotalCreditLiabilityCount != 0 {
		t.Fatalf("expected 2 unlimited and 0 credit liability, got %+v", summary)
	}
}
