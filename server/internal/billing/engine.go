package billing

import (
	"context"
	"crypto/hmac"
	"crypto/rand"
	"crypto/sha256"
	"database/sql"
	"encoding/base64"
	"encoding/hex"
	"encoding/json"
	"errors"
	"fmt"
	"log/slog"
	"os"
	"strconv"
	"strings"
	"sync"
	"time"

	"github.com/google/uuid"
)

const (
	ModeOff    = "off"
	ModeShadow = "shadow"
	ModeOn     = "on"

	PlanFree      = "free"
	PlanPlus      = "plus"
	PlanUnlimited = "unlimited"

	DefaultDailyBudgetUSD     = 25.0
	DefaultPlusRolloverCap    = 10
	PlusMonthlyCredits        = 30
	WelcomeSignupCredits      = 2
	WelcomeThreeItemsCredits  = 4
	CreditLiabilityUSDPerUnit = 0.038
	MaxHourlyRefunds          = 10

	touchUpTokenTTL = 10 * time.Minute

	QuotaAutoFill      = "auto_fill"
	QuotaExtractColors = "extract_colors"
	QuotaCheckStudio   = "check_studio"
	QuotaStylistChat   = "stylist_chat"
	QuotaFitCheck      = "fit_check"
	QuotaBackfillItems = "backfill_items"

	devFallbackSalt = "ruella-dev-claim-salt-change-in-prod"
)

func QuotaWardrobeAnalysis(feature string) string {
	return "wardrobe_analysis:" + strings.TrimSpace(feature)
}

// Config configures the billing Engine.
type Config struct {
	Mode                   string
	DailyBudgetUSD         float64
	ClaimHashSalt          string
	RolloverCap            int
	ComplimentaryPlusUsers []string
	UnlimitedUsers         []string
	Now                    func() time.Time
}

func LoadConfigFromEnv() Config {
	mode := strings.ToLower(strings.TrimSpace(os.Getenv("BILLING_ENFORCEMENT")))
	switch mode {
	case ModeOn, ModeShadow, ModeOff:
	default:
		// Default to off when unset so local/legacy runs and existing tests remain untouched.
		mode = ModeOff
	}

	budget := DefaultDailyBudgetUSD
	if raw := strings.TrimSpace(os.Getenv("DAILY_AI_BUDGET_USD")); raw != "" {
		if parsed, err := strconv.ParseFloat(raw, 64); err == nil && parsed >= 0 {
			budget = parsed
		}
	}

	rollover := DefaultPlusRolloverCap
	if raw := strings.TrimSpace(os.Getenv("PLUS_ROLLOVER_CAP")); raw != "" {
		if parsed, err := strconv.Atoi(raw); err == nil && parsed >= 0 {
			rollover = parsed
		}
	}

	salt := strings.TrimSpace(os.Getenv("CLAIM_HASH_SALT"))
	if salt == "" {
		if mode == ModeOn {
			slog.Warn("billing.missing_claim_hash_salt", "msg", "CLAIM_HASH_SALT is unset with BILLING_ENFORCEMENT=on; using fallback salt")
		}
		salt = devFallbackSalt
	}

	var compPlusUsers []string
	if raw := strings.TrimSpace(os.Getenv("COMPLIMENTARY_PLUS_USERS")); raw != "" {
		for _, entry := range strings.Split(raw, ",") {
			if uid := strings.TrimSpace(entry); uid != "" {
				compPlusUsers = append(compPlusUsers, uid)
			}
		}
	}

	var unlimitedUsers []string
	if raw := strings.TrimSpace(os.Getenv("UNLIMITED_USERS")); raw != "" {
		for _, entry := range strings.Split(raw, ",") {
			if uid := strings.TrimSpace(entry); uid != "" {
				unlimitedUsers = append(unlimitedUsers, uid)
			}
		}
	}

	return Config{
		Mode:                   mode,
		DailyBudgetUSD:         budget,
		ClaimHashSalt:          salt,
		RolloverCap:            rollover,
		ComplimentaryPlusUsers: compPlusUsers,
		UnlimitedUsers:         unlimitedUsers,
		Now:                    time.Now,
	}
}

// Typed billing errors mapped cleanly to HTTP responses by handlers.

type InsufficientCreditsError struct {
	Required int
	Balance  int
}

func (e *InsufficientCreditsError) Error() string {
	return fmt.Sprintf("insufficient credits: need %d, have %d", e.Required, e.Balance)
}

type PlusRequiredError struct {
	Feature string
}

func (e *PlusRequiredError) Error() string {
	return fmt.Sprintf("ruella plus required for feature %q", e.Feature)
}

type QuotaExceededError struct {
	Bucket   string
	Limit    int
	ResetsAt string
}

func (e *QuotaExceededError) Error() string {
	return fmt.Sprintf("quota exceeded for %q (limit %d, resets %s)", e.Bucket, e.Limit, e.ResetsAt)
}

type ConcurrentGenerationError struct{}

func (e *ConcurrentGenerationError) Error() string {
	return "another image generation is already in progress"
}

type DailyBudgetExceededError struct{}

func (e *DailyBudgetExceededError) Error() string {
	return "daily ai budget exceeded"
}

// QuotaStatus reports usage and limits for one quota bucket.
type QuotaStatus struct {
	Used      int    `json:"used"`
	Limit     int    `json:"limit"`
	Remaining int    `json:"remaining"`
	ResetsAt  string `json:"resetsAt"`
}

var ruellaBillingNS = uuid.MustParse("7e5a8d44-6f91-4d30-9f1a-8c3e7f4b21a0")

// BillingAccountTokenForOwner returns a deterministic opaque UUID v5 tied to the user UID,
// suitable for Google Play obfuscatedAccountId and Apple StoreKit appAccountToken.
func BillingAccountTokenForOwner(owner string) string {
	clean := strings.TrimSpace(owner)
	if clean == "" {
		return ""
	}
	return uuid.NewSHA1(ruellaBillingNS, []byte(clean)).String()
}

// BillingStatus matches GET /api/billing/status in docs/MONETIZATION_PLAN.md.
type BillingStatus struct {
	Plan                string                 `json:"plan"`
	EnforcementMode     string                 `json:"enforcementMode"`
	MonthlyCredits      int                    `json:"monthlyCredits"`
	PackCredits         int                    `json:"packCredits"`
	TotalCredits        int                    `json:"totalCredits"`
	MonthlyCycleEnd     string                 `json:"monthlyCycleEnd"`
	WelcomeStage        int                    `json:"welcomeStage"`
	ItemsNeededForBonus int                    `json:"itemsNeededForBonus"`
	BulkUploadAllowed   bool                   `json:"bulkUploadAllowed"`
	IsUnlimited         bool                   `json:"isUnlimited,omitempty"`
	BillingAccountToken string                 `json:"billingAccountToken"`
	Quotas              map[string]QuotaStatus `json:"quotas"`
}

// AdminBillingSummary is embedded in GET /api/admin/ai-usage.
type AdminBillingSummary struct {
	EnforcementMode           string  `json:"enforcementMode"`
	ActivePlusUsers           int     `json:"activePlusUsers"`
	ComplimentaryPlusUsers    int     `json:"complimentaryPlusUsers"`
	UnlimitedUsers            int     `json:"unlimitedUsers,omitempty"`
	TotalCreditLiabilityCount int     `json:"totalCreditLiabilityCount"`
	CreditLiabilityUsd        float64 `json:"creditLiabilityUsd"`
	DailyBudgetUsd            float64 `json:"dailyBudgetUsd"`
	TodaySpendUsd             float64 `json:"todaySpendUsd"`
}

// Reservation tracks an in-flight credit deduction so Commit or Refund can settle it atomically.
type Reservation struct {
	engine      *Engine
	Owner       string
	Cost        int
	Reason      string
	FromMonthly int
	FromPack    int
	LedgerIDs   []int64
	IdemBase    string
	Noop        bool

	mu       sync.Mutex
	settled  bool
	released bool
}

func (r *Reservation) Release() {
	if r == nil || r.engine == nil || r.Noop {
		return
	}
	r.mu.Lock()
	if r.released {
		r.mu.Unlock()
		return
	}
	r.released = true
	owner := r.Owner
	r.mu.Unlock()
	r.engine.releaseInflight(owner)
}

// Engine manages SQLite-backed credits, fair-use quotas, welcome drips, anti-farming, and webhooks.
type Engine struct {
	db            *sql.DB
	mode          string
	dailyBudget   float64
	claimSalt     []byte
	rolloverCap   int
	compPlusUsers []string
	unlimitedSet  map[string]bool
	nowFn         func() time.Time

	writeMu sync.Mutex

	inflightMu    sync.Mutex
	inflightImage map[string]struct{}

	playClient  PlayClient
	appleClient AppleClient
}

func NewEngine(db *sql.DB) *Engine {
	return NewEngineWithConfig(db, LoadConfigFromEnv())
}

func NewEngineWithConfig(db *sql.DB, cfg Config) *Engine {
	mode := strings.ToLower(strings.TrimSpace(cfg.Mode))
	switch mode {
	case ModeOn, ModeShadow, ModeOff:
	default:
		mode = ModeOff
	}
	salt := strings.TrimSpace(cfg.ClaimHashSalt)
	if salt == "" {
		salt = devFallbackSalt
	}
	rollover := cfg.RolloverCap
	if rollover < 0 {
		rollover = DefaultPlusRolloverCap
	}
	nowFn := cfg.Now
	if nowFn == nil {
		nowFn = time.Now
	}
	unlimitedSet := make(map[string]bool, len(cfg.UnlimitedUsers))
	for _, u := range cfg.UnlimitedUsers {
		if trimmed := strings.TrimSpace(u); trimmed != "" {
			unlimitedSet[trimmed] = true
		}
	}
	return &Engine{
		db:            db,
		mode:          mode,
		dailyBudget:   cfg.DailyBudgetUSD,
		claimSalt:     []byte(salt),
		rolloverCap:   rollover,
		compPlusUsers: append([]string(nil), cfg.ComplimentaryPlusUsers...),
		unlimitedSet:  unlimitedSet,
		nowFn:         nowFn,
		inflightImage: make(map[string]struct{}),
		playClient:    NewPlayClientFromEnv(),
		appleClient:   NewAppleClientFromEnv(),
	}
}

// SetStoreClients overrides Google Play and App Store Server API clients (primarily for tests).
func (e *Engine) SetStoreClients(play PlayClient, apple AppleClient) {
	if e == nil {
		return
	}
	e.playClient = play
	e.appleClient = apple
}

// SyncUnlimitedUsers idempotently marks configured UIDs as hidden Ruella Unlimited accounts
// with zero credit liability (clearing any previous seed credits).
func (e *Engine) SyncUnlimitedUsers(ctx context.Context) error {
	if e == nil || e.db == nil || len(e.unlimitedSet) == 0 {
		return nil
	}
	now := e.now()
	nowStr := now.Format(time.RFC3339)

	e.writeMu.Lock()
	defer e.writeMu.Unlock()

	tx, err := e.db.BeginTx(ctx, nil)
	if err != nil {
		return err
	}
	defer func() { _ = tx.Rollback() }()

	for uid := range e.unlimitedSet {
		if _, _, _, _, _, _, err := e.ensureAccountTx(tx, uid, "", now); err != nil {
			return err
		}
		if _, err := tx.Exec(`UPDATE credit_balances SET is_unlimited = 1, is_complimentary_plus = 0, monthly_credits = 0, pack_credits = 0, welcome_stage = 2, updated_at = ? WHERE owner = ?`,
			nowStr, uid); err != nil {
			return err
		}
		_, _ = tx.Exec(`UPDATE users SET plan = 'unlimited' WHERE uid = ?`, uid)
	}
	return tx.Commit()
}

// SyncComplimentaryPlusUsers idempotently enables complimentary Ruella Plus and seeds
// one-time starter monthly credits for configured UIDs (e.g., founders/testers).
func (e *Engine) SyncComplimentaryPlusUsers(ctx context.Context) error {
	if e == nil || e.db == nil || len(e.compPlusUsers) == 0 {
		return nil
	}
	now := e.now()
	nowStr := now.Format(time.RFC3339)

	e.writeMu.Lock()
	defer e.writeMu.Unlock()

	tx, err := e.db.BeginTx(ctx, nil)
	if err != nil {
		return err
	}
	defer func() { _ = tx.Rollback() }()

	for _, uid := range e.compPlusUsers {
		uid = strings.TrimSpace(uid)
		if uid == "" {
			continue
		}
		monthly, _, _, _, isUnlim, _, err := e.ensureAccountTx(tx, uid, "", now)
		if err != nil {
			return err
		}
		if e.isUnlimitedTx(uid, isUnlim) {
			continue
		}
		if _, err := tx.Exec(`UPDATE credit_balances SET is_complimentary_plus = 1, updated_at = ? WHERE owner = ?`,
			nowStr, uid); err != nil {
			return err
		}
		if monthly == 0 {
			res, err := tx.Exec(`INSERT OR IGNORE INTO credit_ledger (owner, delta, bucket, reason, status, idempotency_key, ref_id, created_at)
				VALUES (?, ?, 'monthly', 'admin_grant', 'committed', ?, 'complimentary_plus_seed', ?)`,
				uid, PlusMonthlyCredits, "comp_plus_seed:"+uid, nowStr)
			if err == nil {
				if aff, _ := res.RowsAffected(); aff > 0 {
					_, _ = tx.Exec(`UPDATE credit_balances SET monthly_credits = monthly_credits + ?, updated_at = ? WHERE owner = ?`,
						PlusMonthlyCredits, nowStr, uid)
				}
			}
		}
		_, _ = tx.Exec(`UPDATE users SET plan = 'plus' WHERE uid = ?`, uid)
	}
	return tx.Commit()
}

func (e *Engine) Mode() string {
	if e == nil {
		return ModeOff
	}
	return e.mode
}

func (e *Engine) now() time.Time {
	return e.nowFn().UTC()
}

func (e *Engine) hashClaim(claimType, raw string) string {
	mac := hmac.New(sha256.New, e.claimSalt)
	mac.Write([]byte(claimType))
	mac.Write([]byte{':'})
	mac.Write([]byte(raw))
	return hex.EncodeToString(mac.Sum(nil))
}

func (e *Engine) acquireInflight(owner string) bool {
	e.inflightMu.Lock()
	defer e.inflightMu.Unlock()
	if _, busy := e.inflightImage[owner]; busy {
		return false
	}
	e.inflightImage[owner] = struct{}{}
	return true
}

func (e *Engine) releaseInflight(owner string) {
	e.inflightMu.Lock()
	delete(e.inflightImage, owner)
	e.inflightMu.Unlock()
}

func randomHex(n int) string {
	b := make([]byte, n)
	if _, err := rand.Read(b); err != nil {
		return strconv.FormatInt(time.Now().UnixNano(), 16)
	}
	return hex.EncodeToString(b)
}

func monthKey(t time.Time) string {
	return t.UTC().Format("2006-01")
}

func dayKey(t time.Time) string {
	return t.UTC().Format("2006-01-02")
}

func nextMonthReset(t time.Time) string {
	u := t.UTC()
	next := time.Date(u.Year(), u.Month()+1, 1, 0, 0, 0, 0, time.UTC)
	return next.Format(time.RFC3339)
}

func nextDayReset(t time.Time) string {
	u := t.UTC()
	next := time.Date(u.Year(), u.Month(), u.Day()+1, 0, 0, 0, 0, time.UTC)
	return next.Format(time.RFC3339)
}

func (e *Engine) isUnlimitedTx(owner string, isUnlimitedCol bool) bool {
	return isUnlimitedCol || e.unlimitedSet[strings.TrimSpace(owner)]
}

func (e *Engine) ensureAccountTx(tx *sql.Tx, owner, email string, now time.Time) (monthly, pack, welcomeStage int, compPlus, isUnlimited bool, cycleEnd string, err error) {
	var compInt, unlimInt int
	var acctTok string
	err = tx.QueryRow(`SELECT monthly_credits, monthly_cycle_end, pack_credits, welcome_stage, is_complimentary_plus, is_unlimited, billing_account_token
		FROM credit_balances WHERE owner = ?`, owner).Scan(&monthly, &cycleEnd, &pack, &welcomeStage, &compInt, &unlimInt, &acctTok)
	if err == nil {
		if strings.TrimSpace(acctTok) == "" {
			_, _ = tx.Exec(`UPDATE credit_balances SET billing_account_token = ? WHERE owner = ?`,
				BillingAccountTokenForOwner(owner), owner)
		}
		return monthly, pack, welcomeStage, compInt == 1, unlimInt == 1 || e.unlimitedSet[strings.TrimSpace(owner)], cycleEnd, nil
	}
	if !errors.Is(err, sql.ErrNoRows) {
		return 0, 0, 0, false, false, "", err
	}

	acctTok = BillingAccountTokenForOwner(owner)
	if e.unlimitedSet[strings.TrimSpace(owner)] {
		nowStr := now.Format(time.RFC3339)
		if _, err = tx.Exec(`INSERT INTO credit_balances (owner, monthly_credits, monthly_cycle_end, pack_credits, welcome_stage, is_complimentary_plus, is_unlimited, billing_account_token, updated_at)
			VALUES (?, 0, '', 0, 2, 0, 1, ?, ?)`, owner, acctTok, nowStr); err != nil {
			return 0, 0, 0, false, false, "", err
		}
		return 0, 0, 2, false, true, "", nil
	}

	claimed := false
	subHash := e.hashClaim("provider_sub", strings.TrimSpace(owner))
	var dummy int
	if qErr := tx.QueryRow(`SELECT 1 FROM welcome_grant_claims WHERE claim_hash = ?`, subHash).Scan(&dummy); qErr == nil {
		claimed = true
	}
	normEmail := strings.ToLower(strings.TrimSpace(email))
	if !claimed && normEmail != "" {
		emailHash := e.hashClaim("email", normEmail)
		if qErr := tx.QueryRow(`SELECT 1 FROM welcome_grant_claims WHERE claim_hash = ?`, emailHash).Scan(&dummy); qErr == nil {
			claimed = true
		}
	}

	nowStr := now.Format(time.RFC3339)
	if claimed {
		welcomeStage = 2
		pack = 0
	} else {
		welcomeStage = 1
		pack = WelcomeSignupCredits
	}

	if _, err = tx.Exec(`INSERT INTO credit_balances (owner, monthly_credits, monthly_cycle_end, pack_credits, welcome_stage, is_complimentary_plus, is_unlimited, billing_account_token, updated_at)
		VALUES (?, 0, '', ?, ?, 0, 0, ?, ?)`, owner, pack, welcomeStage, acctTok, nowStr); err != nil {
		return 0, 0, 0, false, false, "", err
	}

	if !claimed {
		if _, err = tx.Exec(`INSERT OR IGNORE INTO credit_ledger (owner, delta, bucket, reason, status, idempotency_key, ref_id, created_at)
			VALUES (?, ?, 'welcome', 'welcome_signup', 'committed', ?, '', ?)`,
			owner, WelcomeSignupCredits, "welcome_signup:"+owner, nowStr); err != nil {
			return 0, 0, 0, false, false, "", err
		}
	}
	return 0, pack, welcomeStage, false, false, "", nil
}

// EnsureAccount lazily creates a credit_balances row and grants +2 signup Welcome Credits if unclaimed.
func (e *Engine) EnsureAccount(ctx context.Context, owner, email string) error {
	if e == nil || e.db == nil {
		return nil
	}
	owner = strings.TrimSpace(owner)
	if owner == "" {
		return nil
	}
	e.writeMu.Lock()
	defer e.writeMu.Unlock()

	tx, err := e.db.BeginTx(ctx, nil)
	if err != nil {
		return err
	}
	defer func() { _ = tx.Rollback() }()

	if _, _, _, _, _, _, err := e.ensureAccountTx(tx, owner, email, e.now()); err != nil {
		return err
	}
	return tx.Commit()
}

// MaybeUnlockWelcomeBonus grants the +4 Welcome Bonus Credits when an account at welcome_stage=1
// reaches at least 3 non-archived clothing items.
func (e *Engine) MaybeUnlockWelcomeBonus(ctx context.Context, owner, email string) (bool, error) {
	if e == nil || e.db == nil {
		return false, nil
	}
	owner = strings.TrimSpace(owner)
	if owner == "" {
		return false, nil
	}
	e.writeMu.Lock()
	defer e.writeMu.Unlock()

	now := e.now()
	nowStr := now.Format(time.RFC3339)

	tx, err := e.db.BeginTx(ctx, nil)
	if err != nil {
		return false, err
	}
	defer func() { _ = tx.Rollback() }()

	_, _, welcomeStage, _, isUnlim, _, err := e.ensureAccountTx(tx, owner, email, now)
	if err != nil {
		return false, err
	}
	if e.isUnlimitedTx(owner, isUnlim) || welcomeStage != 1 {
		return false, tx.Commit()
	}

	var count int
	if err := tx.QueryRow(`SELECT COUNT(*) FROM clothing_items WHERE owner = ? AND isArchived = 0`, owner).Scan(&count); err != nil {
		return false, err
	}
	if count < 3 {
		return false, tx.Commit()
	}

	res, err := tx.Exec(`INSERT OR IGNORE INTO credit_ledger (owner, delta, bucket, reason, status, idempotency_key, ref_id, created_at)
		VALUES (?, ?, 'welcome', 'welcome_3_items', 'committed', ?, '', ?)`,
		owner, WelcomeThreeItemsCredits, "welcome_3_items:"+owner, nowStr)
	if err != nil {
		return false, err
	}
	affected, _ := res.RowsAffected()
	if affected == 0 {
		return false, tx.Commit()
	}
	if _, err := tx.Exec(`UPDATE credit_balances SET pack_credits = pack_credits + ?, welcome_stage = 2, updated_at = ? WHERE owner = ?`,
		WelcomeThreeItemsCredits, nowStr, owner); err != nil {
		return false, err
	}
	if err := tx.Commit(); err != nil {
		return false, err
	}
	return true, nil
}

// RecordDeletionClaims inserts salted HMAC hashes of the user's UID and email so deleting and
// re-creating the account cannot farm Welcome Credits. Must be invoked inside DeleteAccount's tx.
func (e *Engine) RecordDeletionClaims(tx *sql.Tx, uid, email string) error {
	if e == nil || tx == nil {
		return nil
	}
	nowStr := e.now().Format(time.RFC3339)
	uid = strings.TrimSpace(uid)
	if uid != "" {
		if _, err := tx.Exec(`INSERT OR IGNORE INTO welcome_grant_claims (claim_hash, claim_type, claimed_at) VALUES (?, 'provider_sub', ?)`,
			e.hashClaim("provider_sub", uid), nowStr); err != nil {
			return err
		}
	}
	normEmail := strings.ToLower(strings.TrimSpace(email))
	if normEmail != "" {
		if _, err := tx.Exec(`INSERT OR IGNORE INTO welcome_grant_claims (claim_hash, claim_type, claimed_at) VALUES (?, 'email', ?)`,
			e.hashClaim("email", normEmail), nowStr); err != nil {
			return err
		}
	}
	return nil
}

func (e *Engine) isPlusTx(tx *sql.Tx, owner string, compPlus, isUnlimited bool, now time.Time) bool {
	if isUnlimited || compPlus {
		return true
	}
	var plan, status, periodEnd string
	err := tx.QueryRow(`SELECT plan, status, current_period_end FROM subscription_entitlements WHERE owner = ?`, owner).
		Scan(&plan, &status, &periodEnd)
	if err != nil {
		return false
	}
	if plan != PlanPlus || (status != "active" && status != "grace") {
		return false
	}
	if strings.TrimSpace(periodEnd) == "" {
		return true
	}
	endTime, pErr := time.Parse(time.RFC3339, periodEnd)
	if pErr != nil {
		return false
	}
	return endTime.After(now)
}

func (e *Engine) todaySpendMicros(ctx context.Context, now time.Time) (int64, error) {
	start := time.Date(now.Year(), now.Month(), now.Day(), 0, 0, 0, 0, time.UTC).Format(time.RFC3339)
	var total sql.NullInt64
	if err := e.db.QueryRowContext(ctx, `SELECT COALESCE(SUM(cost_micros_usd), 0) FROM ai_usage_events WHERE created_at >= ?`, start).Scan(&total); err != nil {
		return 0, err
	}
	return total.Int64, nil
}

func (e *Engine) checkDailyBudgetForFree(ctx context.Context, isPlus bool, now time.Time) error {
	if isPlus || e.dailyBudget <= 0 {
		return nil
	}
	spent, err := e.todaySpendMicros(ctx, now)
	if err != nil {
		// Fail open on transient query error rather than breaking paid/normal usage.
		return nil
	}
	limitMicros := int64(e.dailyBudget * 1_000_000.0)
	if spent >= limitMicros {
		slog.Warn("billing.daily_budget_exceeded", "spentUsd", float64(spent)/1_000_000.0, "budgetUsd", e.dailyBudget)
		return &DailyBudgetExceededError{}
	}
	return nil
}

// ReserveCredits atomically deducts cost (monthly_credits first, pack_credits second) and locks
// single-flight image generation for owner. In off/shadow mode, returns a no-op reservation.
func (e *Engine) ReserveCredits(ctx context.Context, owner, email string, cost int, reason, idempotencyKey string) (*Reservation, error) {
	if e == nil || e.db == nil || e.mode == ModeOff || cost <= 0 {
		return &Reservation{engine: e, Owner: owner, Cost: cost, Reason: reason, Noop: true}, nil
	}
	owner = strings.TrimSpace(owner)
	if strings.TrimSpace(idempotencyKey) == "" {
		idempotencyKey = fmt.Sprintf("%s:%s:%s", reason, owner, randomHex(8))
	}

	if e.mode == ModeOn {
		if !e.acquireInflight(owner) {
			return nil, &ConcurrentGenerationError{}
		}
	}
	releaseOnErr := e.mode == ModeOn
	defer func() {
		if releaseOnErr {
			e.releaseInflight(owner)
		}
	}()

	now := e.now()
	nowStr := now.Format(time.RFC3339)

	e.writeMu.Lock()
	tx, err := e.db.BeginTx(ctx, nil)
	if err != nil {
		e.writeMu.Unlock()
		return nil, err
	}

	monthly, pack, _, compPlus, isUnlim, _, err := e.ensureAccountTx(tx, owner, email, now)
	if err != nil {
		_ = tx.Rollback()
		e.writeMu.Unlock()
		return nil, err
	}
	if e.isUnlimitedTx(owner, isUnlim) {
		_ = tx.Commit()
		e.writeMu.Unlock()
		releaseOnErr = true
		return &Reservation{engine: e, Owner: owner, Cost: cost, Reason: reason, Noop: true}, nil
	}
	isPlus := e.isPlusTx(tx, owner, compPlus, false, now)
	balance := monthly + pack

	if e.mode == ModeShadow {
		_ = tx.Commit()
		e.writeMu.Unlock()
		budgetErr := e.checkDailyBudgetForFree(ctx, isPlus, now)
		slog.Info("billing.shadow_decision",
			"kind", "credits",
			"owner", owner,
			"reason", reason,
			"cost", cost,
			"balance", balance,
			"isPlus", isPlus,
			"wouldAllow", balance >= cost && budgetErr == nil,
		)
		return &Reservation{engine: e, Owner: owner, Cost: cost, Reason: reason, Noop: true}, nil
	}

	_ = tx.Rollback()
	e.writeMu.Unlock()

	if err := e.checkDailyBudgetForFree(ctx, isPlus, now); err != nil {
		return nil, err
	}

	e.writeMu.Lock()
	defer e.writeMu.Unlock()

	tx, err = e.db.BeginTx(ctx, nil)
	if err != nil {
		return nil, err
	}
	defer func() { _ = tx.Rollback() }()

	monthly, pack, _, _, _, _, err = e.ensureAccountTx(tx, owner, email, now)
	if err != nil {
		return nil, err
	}
	balance = monthly + pack
	if balance < cost {
		return nil, &InsufficientCreditsError{Required: cost, Balance: balance}
	}

	fromMonthly := cost
	if fromMonthly > monthly {
		fromMonthly = monthly
	}
	fromPack := cost - fromMonthly

	if _, err := tx.Exec(`UPDATE credit_balances SET monthly_credits = monthly_credits - ?, pack_credits = pack_credits - ?, updated_at = ? WHERE owner = ?`,
		fromMonthly, fromPack, nowStr, owner); err != nil {
		return nil, err
	}

	var ledgerIDs []int64
	if fromMonthly > 0 {
		key := idempotencyKey
		if fromPack > 0 {
			key = idempotencyKey + ":m"
		}
		res, err := tx.Exec(`INSERT INTO credit_ledger (owner, delta, bucket, reason, status, idempotency_key, ref_id, created_at)
			VALUES (?, ?, 'monthly', ?, 'pending', ?, '', ?)`, owner, -fromMonthly, reason, key, nowStr)
		if err != nil {
			return nil, err
		}
		if id, iErr := res.LastInsertId(); iErr == nil {
			ledgerIDs = append(ledgerIDs, id)
		}
	}
	if fromPack > 0 {
		key := idempotencyKey
		if fromMonthly > 0 {
			key = idempotencyKey + ":p"
		}
		res, err := tx.Exec(`INSERT INTO credit_ledger (owner, delta, bucket, reason, status, idempotency_key, ref_id, created_at)
			VALUES (?, ?, 'pack', ?, 'pending', ?, '', ?)`, owner, -fromPack, reason, key, nowStr)
		if err != nil {
			return nil, err
		}
		if id, iErr := res.LastInsertId(); iErr == nil {
			ledgerIDs = append(ledgerIDs, id)
		}
	}

	if err := tx.Commit(); err != nil {
		return nil, err
	}

	releaseOnErr = false
	return &Reservation{
		engine:      e,
		Owner:       owner,
		Cost:        cost,
		Reason:      reason,
		FromMonthly: fromMonthly,
		FromPack:    fromPack,
		LedgerIDs:   ledgerIDs,
		IdemBase:    idempotencyKey,
	}, nil
}

// CommitReservation marks the reservation's ledger rows committed and releases the in-flight lock.
func (e *Engine) CommitReservation(ctx context.Context, res *Reservation) error {
	if e == nil || res == nil || res.Noop {
		return nil
	}
	defer res.Release()

	res.mu.Lock()
	if res.settled {
		res.mu.Unlock()
		return nil
	}
	res.settled = true
	ids := append([]int64(nil), res.LedgerIDs...)
	res.mu.Unlock()

	if len(ids) == 0 {
		return nil
	}
	e.writeMu.Lock()
	defer e.writeMu.Unlock()

	tx, err := e.db.BeginTx(ctx, nil)
	if err != nil {
		return err
	}
	defer func() { _ = tx.Rollback() }()

	for _, id := range ids {
		if _, err := tx.Exec(`UPDATE credit_ledger SET status = 'committed' WHERE id = ?`, id); err != nil {
			return err
		}
	}
	return tx.Commit()
}

// RefundReservation returns exact monthly/pack buckets after an AI failure, bounded by MaxHourlyRefunds.
func (e *Engine) RefundReservation(ctx context.Context, res *Reservation, errReason string) error {
	if e == nil || res == nil || res.Noop {
		return nil
	}
	defer res.Release()

	res.mu.Lock()
	if res.settled {
		res.mu.Unlock()
		return nil
	}
	res.settled = true
	ids := append([]int64(nil), res.LedgerIDs...)
	fromMonthly := res.FromMonthly
	fromPack := res.FromPack
	owner := res.Owner
	idemBase := res.IdemBase
	res.mu.Unlock()

	now := e.now()
	nowStr := now.Format(time.RFC3339)
	hourAgo := now.Add(-time.Hour).Format(time.RFC3339)

	e.writeMu.Lock()
	defer e.writeMu.Unlock()

	tx, err := e.db.BeginTx(ctx, nil)
	if err != nil {
		return err
	}
	defer func() { _ = tx.Rollback() }()

	var recentRefunds int
	if err := tx.QueryRow(`SELECT COUNT(DISTINCT CASE WHEN instr(idempotency_key, ':refund:') > 0 THEN substr(idempotency_key, 1, instr(idempotency_key, ':refund:') - 1) ELSE idempotency_key END)
		FROM credit_ledger WHERE owner = ? AND reason = 'refund_error' AND created_at >= ?`,
		owner, hourAgo).Scan(&recentRefunds); err == nil && recentRefunds >= MaxHourlyRefunds {
		slog.Warn("billing.refund_cap_hit", "owner", owner, "recentRefunds", recentRefunds, "errReason", errReason)
		for _, id := range ids {
			_, _ = tx.Exec(`UPDATE credit_ledger SET status = 'committed' WHERE id = ?`, id)
		}
		return tx.Commit()
	}

	if _, err := tx.Exec(`UPDATE credit_balances SET monthly_credits = monthly_credits + ?, pack_credits = pack_credits + ?, updated_at = ? WHERE owner = ?`,
		fromMonthly, fromPack, nowStr, owner); err != nil {
		return err
	}
	for _, id := range ids {
		if _, err := tx.Exec(`UPDATE credit_ledger SET status = 'refunded' WHERE id = ?`, id); err != nil {
			return err
		}
	}
	if fromMonthly > 0 {
		_, _ = tx.Exec(`INSERT OR IGNORE INTO credit_ledger (owner, delta, bucket, reason, status, idempotency_key, ref_id, created_at)
			VALUES (?, ?, 'monthly', 'refund_error', 'committed', ?, ?, ?)`,
			owner, fromMonthly, idemBase+":refund:m", truncate(errReason, 120), nowStr)
	}
	if fromPack > 0 {
		_, _ = tx.Exec(`INSERT OR IGNORE INTO credit_ledger (owner, delta, bucket, reason, status, idempotency_key, ref_id, created_at)
			VALUES (?, ?, 'pack', 'refund_error', 'committed', ?, ?, ?)`,
			owner, fromPack, idemBase+":refund:p", truncate(errReason, 120), nowStr)
	}
	return tx.Commit()
}

type quotaPolicy struct {
	monthly int
	daily   int
	plusReq bool
	counter string // normalized counter bucket name
}

func resolveQuotaPolicy(bucket string, isPlus bool) quotaPolicy {
	b := strings.TrimSpace(bucket)
	switch {
	case b == QuotaAutoFill:
		if isPlus {
			return quotaPolicy{monthly: 300, daily: 50, counter: QuotaAutoFill}
		}
		return quotaPolicy{monthly: 10, daily: 0, counter: QuotaAutoFill}
	case b == QuotaExtractColors:
		if isPlus {
			return quotaPolicy{monthly: 300, daily: 50, counter: QuotaExtractColors}
		}
		return quotaPolicy{monthly: 10, daily: 0, counter: QuotaExtractColors}
	case b == QuotaCheckStudio:
		if isPlus {
			return quotaPolicy{monthly: 0, daily: 100, counter: QuotaCheckStudio}
		}
		return quotaPolicy{monthly: 0, daily: 20, counter: QuotaCheckStudio}
	case b == QuotaStylistChat:
		if isPlus {
			return quotaPolicy{monthly: 300, daily: 30, counter: QuotaStylistChat}
		}
		return quotaPolicy{monthly: 15, daily: 5, counter: QuotaStylistChat}
	case b == QuotaFitCheck:
		if isPlus {
			// Plus shares the 300/mo & 30/day stylist pool.
			return quotaPolicy{monthly: 300, daily: 30, counter: QuotaStylistChat}
		}
		return quotaPolicy{monthly: 5, daily: 0, counter: QuotaFitCheck}
	case b == QuotaBackfillItems:
		return quotaPolicy{monthly: 100, daily: 0, plusReq: true, counter: QuotaBackfillItems}
	case strings.HasPrefix(b, "wardrobe_analysis:"):
		return quotaPolicy{monthly: 10, daily: 0, plusReq: true, counter: b}
	default:
		return quotaPolicy{monthly: 30, daily: 0, counter: b}
	}
}

func (e *Engine) getCounterTx(tx *sql.Tx, owner, bucket, periodKey string) int {
	var c int
	if err := tx.QueryRow(`SELECT count FROM feature_usage_counters WHERE owner = ? AND bucket = ? AND period_key = ?`,
		owner, bucket, periodKey).Scan(&c); err != nil {
		return 0
	}
	return c
}

func (e *Engine) incCounterTx(tx *sql.Tx, owner, bucket, periodKey string, delta int) error {
	_, err := tx.Exec(`INSERT INTO feature_usage_counters (owner, bucket, period_key, count)
		VALUES (?, ?, ?, ?)
		ON CONFLICT(owner, bucket, period_key) DO UPDATE SET count = count + excluded.count`,
		owner, bucket, periodKey, delta)
	return err
}

// RemainingQuota returns remaining allowed count for bucket (0 if Plus is required and user is Free).
func (e *Engine) RemainingQuota(ctx context.Context, owner, email, bucket string) (remaining int, isPlus bool, err error) {
	if e == nil || e.db == nil {
		return 1000, true, nil
	}
	owner = strings.TrimSpace(owner)
	now := e.now()
	mk := monthKey(now)
	dk := dayKey(now)

	e.writeMu.Lock()
	defer e.writeMu.Unlock()

	tx, err := e.db.BeginTx(ctx, nil)
	if err != nil {
		return 0, false, err
	}
	defer func() { _ = tx.Rollback() }()

	_, _, _, compPlus, isUnlim, _, err := e.ensureAccountTx(tx, owner, email, now)
	if err != nil {
		return 0, false, err
	}
	if e.isUnlimitedTx(owner, isUnlim) {
		_ = tx.Commit()
		return 999999, true, nil
	}
	isPlus = e.isPlusTx(tx, owner, compPlus, false, now)
	if e.mode == ModeOff {
		_ = tx.Commit()
		return 1000, true, nil
	}
	pol := resolveQuotaPolicy(bucket, isPlus)
	if pol.plusReq && !isPlus {
		_ = tx.Commit()
		if e.mode == ModeShadow {
			return 1000, false, nil
		}
		return 0, false, nil
	}

	rem := 1000
	if pol.monthly > 0 {
		used := e.getCounterTx(tx, owner, pol.counter, mk)
		r := pol.monthly - used
		if r < 0 {
			r = 0
		}
		rem = r
	}
	if pol.daily > 0 {
		used := e.getCounterTx(tx, owner, pol.counter, dk)
		r := pol.daily - used
		if r < 0 {
			r = 0
		}
		if r < rem {
			rem = r
		}
	}
	return rem, isPlus, tx.Commit()
}

// ConsumeQuota checks Plus gating & monthly/daily limits, incrementing counters atomically.
func (e *Engine) ConsumeQuota(ctx context.Context, owner, email, bucket string, count int, requiresPlus bool) error {
	if e == nil || e.db == nil || e.mode == ModeOff || count <= 0 {
		return nil
	}
	owner = strings.TrimSpace(owner)
	now := e.now()
	mk := monthKey(now)
	dk := dayKey(now)

	e.writeMu.Lock()
	defer e.writeMu.Unlock()

	tx, err := e.db.BeginTx(ctx, nil)
	if err != nil {
		return err
	}
	defer func() { _ = tx.Rollback() }()

	_, _, _, compPlus, isUnlim, _, err := e.ensureAccountTx(tx, owner, email, now)
	if err != nil {
		return err
	}
	if e.isUnlimitedTx(owner, isUnlim) {
		return tx.Commit()
	}
	isPlus := e.isPlusTx(tx, owner, compPlus, false, now)
	pol := resolveQuotaPolicy(bucket, isPlus)
	needPlus := requiresPlus || pol.plusReq

	var blockErr error
	if needPlus && !isPlus {
		feat := strings.TrimPrefix(bucket, "wardrobe_analysis:")
		blockErr = &PlusRequiredError{Feature: feat}
	} else {
		if pol.monthly > 0 {
			used := e.getCounterTx(tx, owner, pol.counter, mk)
			if used+count > pol.monthly {
				blockErr = &QuotaExceededError{Bucket: bucket, Limit: pol.monthly, ResetsAt: nextMonthReset(now)}
			}
		}
		if blockErr == nil && pol.daily > 0 {
			used := e.getCounterTx(tx, owner, pol.counter, dk)
			if used+count > pol.daily {
				blockErr = &QuotaExceededError{Bucket: bucket, Limit: pol.daily, ResetsAt: nextDayReset(now)}
			}
		}
	}

	if e.mode == ModeShadow {
		// Always track counters in shadow mode so admin/logs observe realistic volume.
		if pol.monthly > 0 {
			_ = e.incCounterTx(tx, owner, pol.counter, mk, count)
		}
		if pol.daily > 0 {
			_ = e.incCounterTx(tx, owner, pol.counter, dk, count)
		}
		_ = tx.Commit()
		slog.Info("billing.shadow_decision",
			"kind", "quota",
			"owner", owner,
			"bucket", bucket,
			"count", count,
			"isPlus", isPlus,
			"wouldAllow", blockErr == nil,
			"reason", errString(blockErr),
		)
		return nil
	}

	if blockErr != nil {
		_ = tx.Commit()
		return blockErr
	}

	if pol.monthly > 0 {
		if err := e.incCounterTx(tx, owner, pol.counter, mk, count); err != nil {
			return err
		}
	}
	if pol.daily > 0 {
		if err := e.incCounterTx(tx, owner, pol.counter, dk, count); err != nil {
			return err
		}
	}
	return tx.Commit()
}

func errString(err error) string {
	if err == nil {
		return ""
	}
	return err.Error()
}

// GetStatus returns the live BillingStatus snapshot for owner.
func (e *Engine) GetStatus(ctx context.Context, owner, email string) (BillingStatus, error) {
	now := e.now()
	if e == nil || e.db == nil {
		return BillingStatus{Plan: PlanFree, EnforcementMode: ModeOff, Quotas: map[string]QuotaStatus{}}, nil
	}
	owner = strings.TrimSpace(owner)
	mk := monthKey(now)
	mReset := nextMonthReset(now)

	e.writeMu.Lock()
	defer e.writeMu.Unlock()

	tx, err := e.db.BeginTx(ctx, nil)
	if err != nil {
		return BillingStatus{}, err
	}
	defer func() { _ = tx.Rollback() }()

	monthly, pack, welcomeStage, compPlus, isUnlim, cycleEnd, err := e.ensureAccountTx(tx, owner, email, now)
	if err != nil {
		return BillingStatus{}, err
	}
	if e.isUnlimitedTx(owner, isUnlim) {
		if err := tx.Commit(); err != nil {
			return BillingStatus{}, err
		}
		return BillingStatus{
			Plan:                PlanUnlimited,
			EnforcementMode:     e.mode,
			MonthlyCredits:      0,
			PackCredits:         0,
			TotalCredits:        0,
			MonthlyCycleEnd:     "",
			WelcomeStage:        2,
			ItemsNeededForBonus: 0,
			BulkUploadAllowed:   true,
			IsUnlimited:         true,
			BillingAccountToken: BillingAccountTokenForOwner(owner),
			Quotas:              map[string]QuotaStatus{},
		}, nil
	}
	isPlus := e.isPlusTx(tx, owner, compPlus, false, now)
	plan := PlanFree
	if isPlus {
		plan = PlanPlus
	}

	itemsNeeded := 0
	if welcomeStage == 1 {
		var itemCount int
		_ = tx.QueryRow(`SELECT COUNT(*) FROM clothing_items WHERE owner = ? AND isArchived = 0`, owner).Scan(&itemCount)
		if itemCount < 3 {
			itemsNeeded = 3 - itemCount
		}
	}

	makeQuota := func(bucket string) QuotaStatus {
		pol := resolveQuotaPolicy(bucket, isPlus)
		used := e.getCounterTx(tx, owner, pol.counter, mk)
		rem := pol.monthly - used
		if rem < 0 {
			rem = 0
		}
		return QuotaStatus{
			Used:      used,
			Limit:     pol.monthly,
			Remaining: rem,
			ResetsAt:  mReset,
		}
	}

	quotas := map[string]QuotaStatus{
		"autoFill":      makeQuota(QuotaAutoFill),
		"extractColors": makeQuota(QuotaExtractColors),
		"stylistChat":   makeQuota(QuotaStylistChat),
		"fitCheck":      makeQuota(QuotaFitCheck),
	}
	if isPlus {
		quotas["backfillItems"] = makeQuota(QuotaBackfillItems)
	}

	if err := tx.Commit(); err != nil {
		return BillingStatus{}, err
	}

	return BillingStatus{
		Plan:                plan,
		EnforcementMode:     e.mode,
		MonthlyCredits:      monthly,
		PackCredits:         pack,
		TotalCredits:        monthly + pack,
		MonthlyCycleEnd:     cycleEnd,
		WelcomeStage:        welcomeStage,
		ItemsNeededForBonus: itemsNeeded,
		BulkUploadAllowed:   isPlus,
		BillingAccountToken: BillingAccountTokenForOwner(owner),
		Quotas:              quotas,
	}, nil
}

// AdminGrantCredits adjusts credits and/or toggles complimentary Ruella Plus or hidden Unlimited for an account.
func (e *Engine) AdminGrantCredits(ctx context.Context, owner string, monthlyDelta, packDelta int, compPlus, unlimited *bool, note string) (BillingStatus, error) {
	owner = strings.TrimSpace(owner)
	if owner == "" {
		return BillingStatus{}, errors.New("owner is required")
	}
	now := e.now()
	nowStr := now.Format(time.RFC3339)

	e.writeMu.Lock()
	tx, err := e.db.BeginTx(ctx, nil)
	if err != nil {
		e.writeMu.Unlock()
		return BillingStatus{}, err
	}
	monthly, pack, _, curComp, curUnlim, _, err := e.ensureAccountTx(tx, owner, "", now)
	if err != nil {
		_ = tx.Rollback()
		e.writeMu.Unlock()
		return BillingStatus{}, err
	}

	newMonthly := monthly + monthlyDelta
	if newMonthly < 0 {
		newMonthly = 0
	}
	newPack := pack + packDelta
	if newPack < 0 {
		newPack = 0
	}
	newComp := curComp
	if compPlus != nil {
		newComp = *compPlus
	}
	newUnlim := curUnlim
	if unlimited != nil {
		newUnlim = *unlimited
	}
	compInt := 0
	if newComp {
		compInt = 1
	}
	unlimInt := 0
	if newUnlim {
		unlimInt = 1
	}

	if _, err := tx.Exec(`UPDATE credit_balances SET monthly_credits = ?, pack_credits = ?, is_complimentary_plus = ?, is_unlimited = ?, updated_at = ? WHERE owner = ?`,
		newMonthly, newPack, compInt, unlimInt, nowStr, owner); err != nil {
		_ = tx.Rollback()
		e.writeMu.Unlock()
		return BillingStatus{}, err
	}

	idemBase := "admin_grant:" + owner + ":" + randomHex(8)
	if monthlyDelta != 0 {
		_, _ = tx.Exec(`INSERT INTO credit_ledger (owner, delta, bucket, reason, status, idempotency_key, ref_id, created_at)
			VALUES (?, ?, 'monthly', 'admin_grant', 'committed', ?, ?, ?)`,
			owner, monthlyDelta, idemBase+":m", truncate(note, 120), nowStr)
	}
	if packDelta != 0 {
		_, _ = tx.Exec(`INSERT INTO credit_ledger (owner, delta, bucket, reason, status, idempotency_key, ref_id, created_at)
			VALUES (?, ?, 'pack', 'admin_grant', 'committed', ?, ?, ?)`,
			owner, packDelta, idemBase+":p", truncate(note, 120), nowStr)
	}

	// Keep users.plan synced for visibility if the row exists.
	if compPlus != nil || unlimited != nil {
		plan := PlanFree
		if newUnlim {
			plan = PlanUnlimited
		} else if e.isPlusTx(tx, owner, newComp, false, now) {
			plan = PlanPlus
		}
		_, _ = tx.Exec(`UPDATE users SET plan = ? WHERE uid = ?`, plan, owner)
	}

	if err := tx.Commit(); err != nil {
		e.writeMu.Unlock()
		return BillingStatus{}, err
	}
	e.writeMu.Unlock()

	return e.GetStatus(ctx, owner, "")
}

// GetAdminSummary aggregates active Plus counts, hidden Unlimited counts, credit liability, and today's Vertex AI spend.
func (e *Engine) GetAdminSummary(ctx context.Context) (*AdminBillingSummary, error) {
	if e == nil || e.db == nil {
		return nil, nil
	}
	now := e.now()
	nowStr := now.Format(time.RFC3339)

	var totalUnits sql.NullInt64
	_ = e.db.QueryRowContext(ctx, `SELECT COALESCE(SUM(monthly_credits + pack_credits), 0) FROM credit_balances WHERE is_unlimited = 0`).Scan(&totalUnits)

	var compCount int
	_ = e.db.QueryRowContext(ctx, `SELECT COUNT(*) FROM credit_balances WHERE is_complimentary_plus = 1 AND is_unlimited = 0`).Scan(&compCount)

	var unlimCount int
	_ = e.db.QueryRowContext(ctx, `SELECT COUNT(*) FROM credit_balances WHERE is_unlimited = 1`).Scan(&unlimCount)

	var activePaidPlus int
	_ = e.db.QueryRowContext(ctx, `SELECT COUNT(*) FROM subscription_entitlements
		WHERE plan = 'plus' AND status IN ('active', 'grace')
		AND (current_period_end = '' OR current_period_end > ?)`, nowStr).Scan(&activePaidPlus)

	todayMicros, _ := e.todaySpendMicros(ctx, now)

	return &AdminBillingSummary{
		EnforcementMode:           e.mode,
		ActivePlusUsers:           activePaidPlus,
		ComplimentaryPlusUsers:    compCount,
		UnlimitedUsers:            unlimCount,
		TotalCreditLiabilityCount: int(totalUnits.Int64),
		CreditLiabilityUsd:        float64(totalUnits.Int64) * CreditLiabilityUSDPerUnit,
		DailyBudgetUsd:            e.dailyBudget,
		TodaySpendUsd:             float64(todayMicros) / 1_000_000.0,
	}, nil
}

// IssueTouchUpToken creates a short-lived HMAC-signed token waiving auto_fill quota for the paired auto_tag call.
func (e *Engine) IssueTouchUpToken(owner, imagePath string) string {
	if e == nil {
		return ""
	}
	payloadBytes, _ := json.Marshal(struct {
		O string `json:"o"`
		P string `json:"p"`
		E int64  `json:"e"`
	}{
		O: strings.TrimSpace(owner),
		P: strings.TrimSpace(imagePath),
		E: e.now().Add(touchUpTokenTTL).Unix(),
	})
	enc := base64.RawURLEncoding.EncodeToString(payloadBytes)
	mac := hmac.New(sha256.New, e.claimSalt)
	mac.Write([]byte("touchup:"))
	mac.Write([]byte(enc))
	sig := base64.RawURLEncoding.EncodeToString(mac.Sum(nil))
	return enc + "." + sig
}

// VerifyTouchUpToken validates owner, imagePath, HMAC signature, and TTL.
func (e *Engine) VerifyTouchUpToken(token, owner, imagePath string) bool {
	if e == nil {
		return false
	}
	parts := strings.Split(strings.TrimSpace(token), ".")
	if len(parts) != 2 {
		return false
	}
	mac := hmac.New(sha256.New, e.claimSalt)
	mac.Write([]byte("touchup:"))
	mac.Write([]byte(parts[0]))
	expected := base64.RawURLEncoding.EncodeToString(mac.Sum(nil))
	if !hmac.Equal([]byte(parts[1]), []byte(expected)) {
		return false
	}
	raw, err := base64.RawURLEncoding.DecodeString(parts[0])
	if err != nil {
		return false
	}
	var payload struct {
		O string `json:"o"`
		P string `json:"p"`
		E int64  `json:"e"`
	}
	if err := json.Unmarshal(raw, &payload); err != nil {
		return false
	}
	if e.now().Unix() > payload.E {
		return false
	}
	return payload.O == strings.TrimSpace(owner) && payload.P == strings.TrimSpace(imagePath)
}

func truncate(s string, maxLen int) string {
	s = strings.TrimSpace(s)
	if len(s) <= maxLen {
		return s
	}
	return s[:maxLen]
}
