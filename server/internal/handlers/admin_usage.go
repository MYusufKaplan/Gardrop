package handlers

import (
	"database/sql"
	"encoding/json"
	"fmt"
	"log/slog"
	"net/http"
	"sort"
	"strings"
	"time"

	"gardrop-server/internal/ai"
	"gardrop-server/internal/billing"
)

// RecordAIUsage inserts an immutable AI usage event row into ai_usage_events.
// Logging failures never abort user-facing requests.
func RecordAIUsage(db *sql.DB, ev ai.UsageEvent) {
	if db == nil {
		return
	}
	owner := strings.TrimSpace(ev.Owner)
	if owner == "" {
		owner = "unknown"
	}
	feature := strings.TrimSpace(ev.Feature)
	if feature == "" {
		feature = "unknown"
	}
	status := strings.TrimSpace(ev.Status)
	if status == "" {
		status = "ok"
	}
	attempts := ev.Attempts
	if attempts < 1 {
		attempts = 1
	}
	pricingVer := strings.TrimSpace(ev.PricingVersion)
	if pricingVer == "" {
		pricingVer = ai.PricingVersion
	}
	created := ev.CreatedAt
	if created.IsZero() {
		created = time.Now().UTC()
	}

	_, err := db.Exec(`INSERT INTO ai_usage_events (
		owner, feature, model, status, attempts,
		prompt_text_tokens, prompt_image_tokens,
		output_text_tokens, output_image_tokens,
		thought_tokens, cached_tokens, images_generated,
		cost_micros_usd, pricing_version, latency_ms, created_at
	) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)`,
		owner, feature, ev.Model, status, attempts,
		ev.PromptTextTokens, ev.PromptImageTokens,
		ev.OutputTextTokens, ev.OutputImageTokens,
		ev.ThoughtTokens, ev.CachedTokens, ev.ImagesGenerated,
		ev.CostMicrosUSD, pricingVer, ev.LatencyMs, created.UTC().Format(time.RFC3339),
	)
	if err != nil {
		slog.Warn("ai_usage.record_failed", "err", err, "owner", owner, "feature", feature)
	}
}

type adminUsageSummary struct {
	TotalCostMicros    int64   `json:"totalCostMicros"`
	TotalCostUsd       float64 `json:"totalCostUsd"`
	TotalCalls         int     `json:"totalCalls"`
	ErrorCalls         int     `json:"errorCalls"`
	TotalPromptTokens  int64   `json:"totalPromptTokens"`
	TotalOutputTokens  int64   `json:"totalOutputTokens"`
	TotalThoughtTokens int64   `json:"totalThoughtTokens"`
	TotalImages        int     `json:"totalImages"`
	ActiveUsers        int     `json:"activeUsers"`
	AvgCostPerUserUsd  float64 `json:"avgCostPerUserUsd"`
}

type adminUserFeatureSlice struct {
	Feature    string  `json:"feature"`
	Calls      int     `json:"calls"`
	CostMicros int64   `json:"costMicros"`
	CostUsd    float64 `json:"costUsd"`
}

type adminUserBreakdown struct {
	Owner        string                  `json:"owner"`
	DisplayName  string                  `json:"displayName,omitempty"`
	Email        string                  `json:"email,omitempty"`
	CostMicros   int64                   `json:"costMicros"`
	CostUsd      float64                 `json:"costUsd"`
	Calls        int                     `json:"calls"`
	ErrorCalls   int                     `json:"errorCalls"`
	Images       int                     `json:"images"`
	Tokens       int64                   `json:"tokens"`
	TopFeature   string                  `json:"topFeature"`
	LastActiveAt string                  `json:"lastActiveAt"`
	Features     []adminUserFeatureSlice `json:"features"`
}

type adminFeatureBreakdown struct {
	Feature       string  `json:"feature"`
	Model         string  `json:"model"`
	Calls         int     `json:"calls"`
	CostMicros    int64   `json:"costMicros"`
	CostUsd       float64 `json:"costUsd"`
	AvgCostMicros int64   `json:"avgCostMicros"`
	AvgLatencyMs  int64   `json:"avgLatencyMs"`
	Images        int     `json:"images"`
}

type adminDailyPoint struct {
	Date       string  `json:"date"`
	Calls      int     `json:"calls"`
	CostMicros int64   `json:"costMicros"`
	CostUsd    float64 `json:"costUsd"`
}

type adminRecentEvent struct {
	ID         int64   `json:"id"`
	Owner      string  `json:"owner"`
	OwnerLabel string  `json:"ownerLabel,omitempty"`
	Feature    string  `json:"feature"`
	Model      string  `json:"model"`
	Status     string  `json:"status"`
	CostMicros int64   `json:"costMicros"`
	CostUsd    float64 `json:"costUsd"`
	Tokens     int64   `json:"tokens"`
	Images     int     `json:"images"`
	LatencyMs  int64   `json:"latencyMs"`
	CreatedAt  string  `json:"createdAt"`
}

type adminAIUsageResponse struct {
	Range           string                  `json:"range"`
	Month           string                  `json:"month"`
	PeriodLabel     string                  `json:"periodLabel"`
	PricingVersion  string                  `json:"pricingVersion"`
	GeneratedAt     string                  `json:"generatedAt"`
	AvailableMonths []string                `json:"availableMonths"`
	Summary         adminUsageSummary            `json:"summary"`
	Billing         *billing.AdminBillingSummary `json:"billing,omitempty"`
	ByUser          []adminUserBreakdown         `json:"byUser"`
	ByFeature       []adminFeatureBreakdown `json:"byFeature"`
	Daily           []adminDailyPoint       `json:"daily"`
	Recent          []adminRecentEvent      `json:"recent"`
}

func microsToUSD(micros int64) float64 {
	return float64(micros) / 1_000_000.0
}

func resolveUsageWindow(rangeParam, monthParam string, now time.Time) (normRange, normMonth, label, where string, args []any) {
	r := strings.ToLower(strings.TrimSpace(rangeParam))
	if r == "" {
		r = "month"
	}
	curMonth := now.UTC().Format("2006-01")
	m := strings.TrimSpace(monthParam)
	if len(m) != 7 || m[4] != '-' {
		m = curMonth
	}

	switch r {
	case "7d":
		since := now.UTC().AddDate(0, 0, -6)
		start := time.Date(since.Year(), since.Month(), since.Day(), 0, 0, 0, 0, time.UTC).Format(time.RFC3339)
		return "7d", m, "Son 7 Gün", "created_at >= ?", []any{start}
	case "30d":
		since := now.UTC().AddDate(0, 0, -29)
		start := time.Date(since.Year(), since.Month(), since.Day(), 0, 0, 0, 0, time.UTC).Format(time.RFC3339)
		return "30d", m, "Son 30 Gün", "created_at >= ?", []any{start}
	case "all":
		return "all", m, "Tüm Zamanlar", "1=1", nil
	default:
		parsed, err := time.Parse("2006-01", m)
		if err != nil {
			m = curMonth
			parsed, _ = time.Parse("2006-01", m)
		}
		start := parsed.UTC().Format(time.RFC3339)
		end := parsed.UTC().AddDate(0, 1, 0).Format(time.RFC3339)
		return "month", m, m, "created_at >= ? AND created_at < ?", []any{start, end}
	}
}

func (h *Handler) AdminAIUsageAPI(w http.ResponseWriter, r *http.Request) {
	now := time.Now().UTC()
	q := r.URL.Query()
	normRange, normMonth, label, where, args := resolveUsageWindow(q.Get("range"), q.Get("month"), now)
	whereQualified := strings.ReplaceAll(where, "created_at", "e.created_at")

	rows, err := h.db.Query(fmt.Sprintf(`SELECT
		e.id, e.owner, COALESCE(u.display_name, ''), COALESCE(u.email, ''),
		e.feature, e.model, e.status,
		e.prompt_text_tokens, e.prompt_image_tokens,
		e.output_text_tokens, e.output_image_tokens,
		e.thought_tokens, e.cached_tokens, e.images_generated,
		e.cost_micros_usd, e.latency_ms, e.created_at
		FROM ai_usage_events e
		LEFT JOIN users u ON u.uid = e.owner
		WHERE %s
		ORDER BY e.created_at DESC, e.id DESC`, whereQualified), args...)
	if err != nil {
		w.Header().Set("Content-Type", "application/json")
		w.WriteHeader(http.StatusInternalServerError)
		json.NewEncoder(w).Encode(map[string]string{"error": err.Error()})
		return
	}
	defer rows.Close()

	type userAcc struct {
		breakdown adminUserBreakdown
		features  map[string]*adminUserFeatureSlice
	}
	type featAcc struct {
		breakdown    adminFeatureBreakdown
		totalLatency int64
		models       map[string]int
	}

	users := map[string]*userAcc{}
	feats := map[string]*featAcc{}
	dailyMap := map[string]*adminDailyPoint{}
	recent := make([]adminRecentEvent, 0, 25)
	summary := adminUsageSummary{}

	for rows.Next() {
		var (
			id                                                                       int64
			owner, displayName, email, feature, model, status, createdAt             string
			promptText, promptImg, outText, outImg, thought, cached, imagesGenerated int
			costMicros, latencyMs                                                    int64
		)
		if err := rows.Scan(
			&id, &owner, &displayName, &email, &feature, &model, &status,
			&promptText, &promptImg, &outText, &outImg,
			&thought, &cached, &imagesGenerated,
			&costMicros, &latencyMs, &createdAt,
		); err != nil {
			continue
		}
		ownerLabel := displayName
		if ownerLabel == "" {
			ownerLabel = email
		}
		if ownerLabel == "" {
			ownerLabel = owner
		}

		promptTot := int64(promptText + promptImg)
		outTot := int64(outText + outImg)
		tokTot := promptTot + outTot + int64(thought)

		summary.TotalCostMicros += costMicros
		summary.TotalCalls++
		if status != "ok" {
			summary.ErrorCalls++
		}
		summary.TotalPromptTokens += promptTot
		summary.TotalOutputTokens += outTot
		summary.TotalThoughtTokens += int64(thought)
		summary.TotalImages += imagesGenerated

		// User accumulator
		ua := users[owner]
		if ua == nil {
			ua = &userAcc{
				breakdown: adminUserBreakdown{
					Owner:        owner,
					DisplayName:  displayName,
					Email:        email,
					LastActiveAt: createdAt,
				},
				features: map[string]*adminUserFeatureSlice{},
			}
			users[owner] = ua
		}
		ua.breakdown.CostMicros += costMicros
		ua.breakdown.Calls++
		if status != "ok" {
			ua.breakdown.ErrorCalls++
		}
		ua.breakdown.Images += imagesGenerated
		ua.breakdown.Tokens += tokTot
		if createdAt > ua.breakdown.LastActiveAt {
			ua.breakdown.LastActiveAt = createdAt
		}
		uf := ua.features[feature]
		if uf == nil {
			uf = &adminUserFeatureSlice{Feature: feature}
			ua.features[feature] = uf
		}
		uf.Calls++
		uf.CostMicros += costMicros

		// Feature accumulator
		fa := feats[feature]
		if fa == nil {
			fa = &featAcc{
				breakdown: adminFeatureBreakdown{Feature: feature},
				models:    map[string]int{},
			}
			feats[feature] = fa
		}
		fa.breakdown.Calls++
		fa.breakdown.CostMicros += costMicros
		fa.breakdown.Images += imagesGenerated
		fa.totalLatency += latencyMs
		fa.models[model]++

		// Daily bucket
		day := createdAt
		if len(day) >= 10 {
			day = day[:10]
		}
		dp := dailyMap[day]
		if dp == nil {
			dp = &adminDailyPoint{Date: day}
			dailyMap[day] = dp
		}
		dp.Calls++
		dp.CostMicros += costMicros

		// Recent events (already ordered DESC)
		if len(recent) < 25 {
			recent = append(recent, adminRecentEvent{
				ID:         id,
				Owner:      owner,
				OwnerLabel: ownerLabel,
				Feature:    feature,
				Model:      model,
				Status:     status,
				CostMicros: costMicros,
				CostUsd:    microsToUSD(costMicros),
				Tokens:     tokTot,
				Images:     imagesGenerated,
				LatencyMs:  latencyMs,
				CreatedAt:  createdAt,
			})
		}
	}

	byUser := make([]adminUserBreakdown, 0, len(users))
	for _, ua := range users {
		slices := make([]adminUserFeatureSlice, 0, len(ua.features))
		for _, uf := range ua.features {
			uf.CostUsd = microsToUSD(uf.CostMicros)
			slices = append(slices, *uf)
		}
		sort.Slice(slices, func(i, j int) bool {
			if slices[i].CostMicros != slices[j].CostMicros {
				return slices[i].CostMicros > slices[j].CostMicros
			}
			return slices[i].Calls > slices[j].Calls
		})
		if len(slices) > 0 {
			ua.breakdown.TopFeature = slices[0].Feature
		}
		ua.breakdown.Features = slices
		ua.breakdown.CostUsd = microsToUSD(ua.breakdown.CostMicros)
		byUser = append(byUser, ua.breakdown)
	}
	sort.Slice(byUser, func(i, j int) bool {
		if byUser[i].CostMicros != byUser[j].CostMicros {
			return byUser[i].CostMicros > byUser[j].CostMicros
		}
		return byUser[i].Calls > byUser[j].Calls
	})

	byFeature := make([]adminFeatureBreakdown, 0, len(feats))
	for _, fa := range feats {
		if fa.breakdown.Calls > 0 {
			fa.breakdown.AvgCostMicros = fa.breakdown.CostMicros / int64(fa.breakdown.Calls)
			fa.breakdown.AvgLatencyMs = fa.totalLatency / int64(fa.breakdown.Calls)
		}
		bestModel, bestCount := "", -1
		for m, c := range fa.models {
			if c > bestCount || (c == bestCount && m < bestModel) {
				bestModel = m
				bestCount = c
			}
		}
		fa.breakdown.Model = bestModel
		fa.breakdown.CostUsd = microsToUSD(fa.breakdown.CostMicros)
		byFeature = append(byFeature, fa.breakdown)
	}
	sort.Slice(byFeature, func(i, j int) bool {
		if byFeature[i].CostMicros != byFeature[j].CostMicros {
			return byFeature[i].CostMicros > byFeature[j].CostMicros
		}
		return byFeature[i].Calls > byFeature[j].Calls
	})

	daily := make([]adminDailyPoint, 0, len(dailyMap))
	for _, dp := range dailyMap {
		dp.CostUsd = microsToUSD(dp.CostMicros)
		daily = append(daily, *dp)
	}
	sort.Slice(daily, func(i, j int) bool { return daily[i].Date < daily[j].Date })

	summary.TotalCostUsd = microsToUSD(summary.TotalCostMicros)
	summary.ActiveUsers = len(byUser)
	if summary.ActiveUsers > 0 {
		summary.AvgCostPerUserUsd = summary.TotalCostUsd / float64(summary.ActiveUsers)
	}

	monthSet := map[string]struct{}{
		now.Format("2006-01"): {},
	}
	mRows, err := h.db.Query(`SELECT DISTINCT substr(created_at, 1, 7) FROM ai_usage_events WHERE length(created_at) >= 7`)
	if err == nil {
		defer mRows.Close()
		for mRows.Next() {
			var mo string
			if err := mRows.Scan(&mo); err == nil && len(mo) == 7 {
				monthSet[mo] = struct{}{}
			}
		}
	}
	availableMonths := make([]string, 0, len(monthSet))
	for mo := range monthSet {
		availableMonths = append(availableMonths, mo)
	}
	sort.Sort(sort.Reverse(sort.StringSlice(availableMonths)))

	var billingSummary *billing.AdminBillingSummary
	if h.billing != nil {
		billingSummary, _ = h.billing.GetAdminSummary(r.Context())
	}

	w.Header().Set("Content-Type", "application/json")
	json.NewEncoder(w).Encode(adminAIUsageResponse{
		Range:           normRange,
		Month:           normMonth,
		PeriodLabel:     label,
		PricingVersion:  ai.PricingVersion,
		GeneratedAt:     now.Format(time.RFC3339),
		AvailableMonths: availableMonths,
		Summary:         summary,
		Billing:         billingSummary,
		ByUser:          byUser,
		ByFeature:       byFeature,
		Daily:           daily,
		Recent:          recent,
	})
}

func (h *Handler) AdminDashboardPage(w http.ResponseWriter, r *http.Request) {
	w.Header().Set("Content-Type", "text/html; charset=utf-8")
	w.Write([]byte(adminDashboardHTML))
}

const adminDashboardHTML = `<!DOCTYPE html>
<html lang="tr">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>Ruella · Maliyet</title>
<style>
:root {
  --bg: #FAF8F4;
  --card: #FFFFFF;
  --well: #ECE7DE;
  --ink: #1A1918;
  --muted: #6C665E;
  --border: #E2DDD3;
  --accent: #B5654D;
  --gold: #A68A5B;
  --sage: #4F7A5B;
  --err: #B33A3A;
  --folio: #1A1918;
  --folio-ink: #F5F3EF;
  --folio-muted: #B8B2A8;
  --folio-line: #322E29;
}
@media (prefers-color-scheme: dark) {
  :root {
    --bg: #141312;
    --card: #1D1B18;
    --well: #25221E;
    --ink: #F5F3EF;
    --muted: #A29B92;
    --border: #2F2B26;
    --accent: #D4846A;
    --gold: #C2A679;
    --sage: #7DAE8A;
    --err: #E06C6C;
    --folio: #201D1A;
  }
}
* { box-sizing: border-box; }
body {
  margin: 0;
  background: var(--bg);
  color: var(--ink);
  font-family: -apple-system, BlinkMacSystemFont, "Segoe UI", Roboto, sans-serif;
  line-height: 1.45;
}
.wrap { max-width: 1080px; margin: 0 auto; padding: 20px 16px 56px; }
header {
  display: flex; align-items: center; justify-content: space-between;
  padding-bottom: 14px; border-bottom: 1px solid var(--border); gap: 12px; flex-wrap: wrap;
}
.brand { font-family: Georgia, serif; font-size: 24px; font-weight: 500; letter-spacing: -0.4px; }
.mono { font-family: ui-monospace, SFMono-Regular, Menlo, monospace; font-size: 11px; letter-spacing: 0.08em; text-transform: uppercase; color: var(--muted); }
.btn {
  border: 1px solid var(--border); background: var(--card); color: var(--ink);
  border-radius: 6px; padding: 7px 12px; font-size: 12px; font-weight: 600; cursor: pointer;
  text-decoration: none; display: inline-flex; align-items: center; gap: 6px;
}
.btn:hover { background: var(--well); }
.btn.active { background: var(--ink); color: var(--bg); border-color: var(--ink); }
.main-tabs { display: flex; flex-wrap: wrap; gap: 6px; margin: 16px 0 6px; padding-bottom: 12px; border-bottom: 1px solid var(--border); }
.controls { display: flex; flex-wrap: wrap; align-items: center; justify-content: space-between; gap: 10px; margin: 12px 0 18px; }
.tabs { display: flex; flex-wrap: wrap; gap: 6px; }
select {
  border: 1px solid var(--border); background: var(--card); color: var(--ink);
  border-radius: 6px; padding: 6px 10px; font-size: 12px;
}
.folio {
  background: var(--folio); color: var(--folio-ink); border-radius: 8px;
  padding: 22px; margin-bottom: 20px; border: 1px solid var(--folio-line);
}
.folio-top { display: flex; justify-content: space-between; align-items: center; gap: 8px; flex-wrap: wrap; }
.big { font-family: Georgia, serif; font-size: 42px; font-weight: 500; margin: 8px 0 16px; font-variant-numeric: tabular-nums; }
.metrics {
  display: grid; grid-template-columns: repeat(auto-fit, minmax(120px, 1fr)); gap: 12px;
  padding-top: 14px; border-top: 1px solid var(--folio-line);
}
.m-val { font-family: Georgia, serif; font-size: 22px; font-variant-numeric: tabular-nums; }
.m-lbl { font-family: ui-monospace, monospace; font-size: 10px; letter-spacing: 0.1em; color: var(--folio-muted); text-transform: uppercase; }
.badge { display: inline-flex; align-items: center; gap: 6px; border-radius: 999px; padding: 3px 9px; font-size: 11px; font-weight: 600; }
.badge-ok { background: rgba(79,122,91,0.18); color: #A6D2B2; }
.badge-warn { background: rgba(181,101,77,0.22); color: #F0B6A2; }
section { margin-top: 24px; }
.sec-head { display: flex; justify-content: space-between; align-items: baseline; padding-bottom: 8px; border-bottom: 1px solid var(--border); margin-bottom: 10px; gap: 8px; flex-wrap: wrap; }
.panel { background: var(--card); border: 1px solid var(--border); border-radius: 8px; overflow: hidden; }
.grid-2 { display: grid; grid-template-columns: repeat(auto-fit, minmax(290px, 1fr)); gap: 16px; }
.grid-3 { display: grid; grid-template-columns: repeat(auto-fit, minmax(150px, 1fr)); gap: 12px; }
.kpi-card { background: var(--card); border: 1px solid var(--border); border-radius: 8px; padding: 14px; }
.kpi-val { font-family: Georgia, serif; font-size: 26px; font-variant-numeric: tabular-nums; }
.kpi-lbl { font-size: 11px; color: var(--muted); text-transform: uppercase; letter-spacing: 0.06em; margin-top: 2px; }
.row { padding: 12px 14px; border-bottom: 1px solid var(--border); }
.row:last-child { border-bottom: none; }
.user-btn {
  width: 100%; border: none; background: transparent; color: inherit; padding: 0;
  display: flex; align-items: center; justify-content: space-between; gap: 12px; cursor: pointer; text-align: left;
}
.idx { font-family: ui-monospace, monospace; font-size: 11px; color: var(--accent); width: 22px; }
.user-name { font-weight: 600; font-size: 14px; }
.user-sub { font-size: 12px; color: var(--muted); }
.cost { font-family: Georgia, serif; font-size: 16px; font-variant-numeric: tabular-nums; white-space: nowrap; }
.sub-list { margin-top: 10px; padding-top: 8px; border-top: 1px dashed var(--border); display: none; }
.row.open .sub-list { display: block; }
.sub-item { display: flex; justify-content: space-between; font-size: 12px; padding: 3px 0; color: var(--muted); }
.bar-track { height: 7px; background: var(--well); border-radius: 4px; overflow: hidden; margin-top: 6px; }
.bar-fill { height: 100%; background: var(--accent); border-radius: 4px; }
.bar-fill.gold { background: var(--gold); }
.bar-fill.sage { background: var(--sage); }
.daily-chart { display: flex; align-items: flex-end; gap: 6px; height: 132px; padding: 14px; overflow-x: auto; }
.d-col { flex: 1; min-width: 16px; display: flex; flex-direction: column; align-items: center; justify-content: flex-end; height: 100%; gap: 4px; }
.d-bar { width: 100%; max-width: 28px; background: var(--gold); border-radius: 2px 2px 0 0; min-height: 2px; }
.d-bar.accent { background: var(--accent); }
.d-lbl { font-family: ui-monospace, monospace; font-size: 9px; color: var(--muted); }
.status-dot { display: inline-block; width: 7px; height: 7px; border-radius: 50%; margin-right: 6px; }
.status-ok { background: var(--sage); }
.status-err { background: var(--err); }
.empty { padding: 28px; text-align: center; color: var(--muted); font-size: 13px; }
table { width: 100%; border-collapse: collapse; font-size: 12.5px; }
th, td { text-align: left; padding: 9px 12px; border-bottom: 1px solid var(--border); }
th { font-family: ui-monospace, monospace; font-size: 10px; letter-spacing: 0.08em; text-transform: uppercase; color: var(--muted); font-weight: 600; background: var(--well); }
tr:last-child td { border-bottom: none; }
.cell-heat { font-weight: 600; text-align: center; border-radius: 4px; font-variant-numeric: tabular-nums; }
.pill-row { display: flex; flex-wrap: wrap; gap: 6px; margin-bottom: 10px; }
.pill { border: 1px solid var(--border); background: var(--card); color: var(--muted); border-radius: 999px; padding: 4px 10px; font-size: 11px; font-weight: 600; cursor: pointer; }
.pill.active { background: var(--ink); color: var(--bg); border-color: var(--ink); }
.table-scroll { overflow-x: auto; }
</style>
</head>
<body>
<div class="wrap">
  <header>
    <div>
      <div class="brand">Ruella · Maliyet</div>
      <div class="mono">Ürün Analitiği, Büyüme, AI Maliyet ve Hata Paneli</div>
    </div>
    <div style="display:flex;gap:8px;flex-wrap:wrap;">
      <a class="btn" id="csvBtn" href="/api/admin/product-analytics/export?range=month">CSV İndir</a>
      <button class="btn" id="refreshBtn">Yenile</button>
      <a class="btn" href="/api/logout">Çıkış</a>
    </div>
  </header>

  <div class="main-tabs" id="mainTabs">
    <button class="btn active" data-tab="product">Ürün &amp; Özellikler</button>
    <button class="btn" data-tab="funnels">Huniler &amp; Büyüme</button>
    <button class="btn" data-tab="cost">AI Maliyet &amp; Abonelik</button>
    <button class="btn" data-tab="errors">Hatalar &amp; Sağlık</button>
  </div>

  <div class="controls">
    <div class="tabs">
      <button class="btn active" data-range="month">Bu Ay</button>
      <button class="btn" data-range="30d">30 Gün</button>
      <button class="btn" data-range="7d">7 Gün</button>
      <button class="btn" data-range="all">Tümü</button>
    </div>
    <select id="monthSelect" aria-label="Ay seç"></select>
  </div>

  <div id="content"><div class="panel empty">Yükleniyor...</div></div>
</div>
<script>
let range = 'month';
let month = '';
let activeTab = 'product';
let featCat = 'all';
let costData = null;
let prodData = null;

const fmtUsd = (v) => v > 0 && v < 1 ? '$' + v.toFixed(4) : '$' + Number(v || 0).toFixed(2);
const fmtDur = (ms) => {
  const s = Math.round((ms || 0) / 1000);
  if (s >= 60) return Math.floor(s / 60) + 'd ' + (s % 60) + 's';
  return s + 's';
};
const esc = (s) => String(s ?? '').replace(/[&<>"']/g, c => ({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[c]));
const heatStyle = (val) => {
  if (val === null || val === undefined) return 'color:var(--muted);';
  const alpha = Math.min(0.85, 0.08 + (val / 100) * 0.72);
  const fg = val >= 50 ? '#FAF8F4' : 'var(--ink)';
  return 'background:rgba(181,101,77,' + alpha.toFixed(2) + ');color:' + fg + ';';
};

async function load() {
  const qs = new URLSearchParams({ range });
  if (range === 'month' && month) qs.set('month', month);
  document.getElementById('csvBtn').href = '/api/admin/product-analytics/export?' + qs.toString();

  const [costRes, prodRes] = await Promise.all([
    fetch('/api/admin/ai-usage?' + qs.toString()),
    fetch('/api/admin/product-analytics?' + qs.toString()),
  ]);
  if (costRes.status === 401 || prodRes.status === 401) { window.location.href = '/login'; return; }
  if (!costRes.ok && !prodRes.ok) {
    document.getElementById('content').innerHTML = '<div class="panel empty">Veri yüklenemedi</div>';
    return;
  }
  if (costRes.ok) costData = await costRes.json();
  if (prodRes.ok) prodData = await prodRes.json();

  const ref = prodData || costData || {};
  month = ref.month || month;
  const sel = document.getElementById('monthSelect');
  sel.style.display = range === 'month' ? 'block' : 'none';
  sel.innerHTML = (ref.availableMonths || [month]).map(m =>
    '<option value="' + esc(m) + '"' + (m === month ? ' selected' : '') + '>' + esc(m) + '</option>'
  ).join('');
  render();
}

function render() {
  const el = document.getElementById('content');
  if (activeTab === 'cost') el.innerHTML = renderCost(costData || {});
  else if (activeTab === 'funnels') el.innerHTML = renderFunnels(prodData || {});
  else if (activeTab === 'errors') el.innerHTML = renderErrors(prodData || {});
  else el.innerHTML = renderProduct(prodData || {});

  document.querySelectorAll('.pill[data-cat]').forEach(p => {
    p.onclick = () => { featCat = p.dataset.cat; render(); };
  });
}

function renderProduct(d) {
  const o = d.overview || {};
  const ga = d.ga4 || {};
  const badge = ga.configured
    ? '<span class="badge badge-ok">● GA4 Bağlı: ' + esc(ga.measurementId) + '</span>'
    : '<span class="badge badge-warn">○ GA4 Beklemede (GA4_MEASUREMENT_ID)</span>';

  const daily = d.dailyActivity || [];
  const maxDau = Math.max(...daily.map(x => x.dau || 0), 1);
  const dauChart = daily.length
    ? '<div class="panel daily-chart">' + daily.slice(-21).map(p => {
        const h = Math.max(4, Math.round(((p.dau || 0) / maxDau) * 90));
        return '<div class="d-col" title="' + esc(p.date) + ' · DAU ' + p.dau + ' · ' + p.events + ' olay · ' + p.aiCalls + ' AI">' +
          '<div class="d-bar accent" style="height:' + h + 'px"></div>' +
          '<span class="d-lbl">' + esc((p.date || '').slice(8)) + '</span></div>';
      }).join('') + '</div>'
    : '<div class="panel empty">Bu dönemde günlük etkinlik yok.</div>';

  const feats = d.featureAdoption || [];
  const cats = ['all', ...Array.from(new Set(feats.map(f => f.category).filter(Boolean)))];
  const filtered = featCat === 'all' ? feats : feats.filter(f => f.category === featCat);
  const pills = '<div class="pill-row">' + cats.map(c =>
    '<button class="pill ' + (featCat === c ? 'active' : '') + '" data-cat="' + esc(c) + '">' + esc(c === 'all' ? 'Tümü' : c) + '</button>'
  ).join('') + '</div>';

  const featTable = filtered.length
    ? '<div class="panel table-scroll"><table><thead><tr><th>Özellik</th><th>Kategori</th><th>Benzersiz</th><th>Benimsenme</th><th>Olay</th><th>Olay/Kişi</th></tr></thead><tbody>' +
      filtered.map(f =>
        '<tr><td><strong>' + esc(f.feature) + '</strong></td><td>' + esc(f.category) + '</td><td>' + f.uniqueUsers + '</td>' +
        '<td>' + f.adoptionPct + '%<div class="bar-track"><div class="bar-fill sage" style="width:' + Math.max(2, Math.min(100, f.adoptionPct)) + '%"></div></div></td>' +
        '<td>' + f.events + '</td><td>' + f.eventsPerUser + '</td></tr>'
      ).join('') + '</tbody></table></div>'
    : '<div class="panel empty">Henüz özellik kaydı yok.</div>';

  const screens = d.topScreens || [];
  const screensHtml = screens.length
    ? '<div class="panel table-scroll"><table><thead><tr><th>Ekran</th><th>Görüntülenme</th><th>Kişi</th><th>Ort. Süre</th></tr></thead><tbody>' +
      screens.map(s => '<tr><td><strong>' + esc(s.screen) + '</strong></td><td>' + s.views + '</td><td>' + s.uniqueUsers + '</td><td>' + fmtDur(s.avgDurationMs) + '</td></tr>').join('') +
      '</tbody></table></div>'
    : '<div class="panel empty">Henüz ekran kaydı yok.</div>';

  const segCard = (title, list) =>
    '<div class="panel"><div class="row"><strong class="mono">' + esc(title) + '</strong></div>' +
    ((list && list.length)
      ? list.map(x => '<div class="row" style="display:flex;justify-content:space-between;"><span>' + esc(x.key) + '</span><span class="user-sub">' + x.uniqueUsers + ' kişi · ' + x.events + ' olay</span></div>').join('')
      : '<div class="empty">Veri yok.</div>') + '</div>';

  return '<div class="folio">' +
      '<div class="folio-top"><span class="m-lbl">ÜRÜN NABZI · ' + esc(d.periodLabel || '') + '</span>' + badge + '</div>' +
      '<div class="big">' + (o.mau || 0) + ' <span style="font-size:18px;color:var(--folio-muted);font-family:inherit;">MAU</span></div>' +
      '<div class="metrics">' +
        '<div><div class="m-val">' + (o.dau || 0) + '</div><div class="m-lbl">DAU</div></div>' +
        '<div><div class="m-val">' + (o.wau || 0) + '</div><div class="m-lbl">WAU</div></div>' +
        '<div><div class="m-val">' + (o.stickinessPct || 0) + '%</div><div class="m-lbl">DAU / MAU</div></div>' +
        '<div><div class="m-val">' + (o.totalUsers || 0) + '</div><div class="m-lbl">TOPLAM KULLANICI (+' + (o.newUsers || 0) + ')</div></div>' +
        '<div><div class="m-val">' + (o.totalEvents || 0) + '</div><div class="m-lbl">OLAY</div></div>' +
      '</div>' +
    '</div>' +
    '<div class="grid-3">' +
      '<div class="kpi-card"><div class="kpi-val">' + (o.totalItems || 0) + '</div><div class="kpi-lbl">Toplam Parça (+' + (o.periodItems || 0) + ' · Ort. ' + (o.avgItemsPerUser || 0) + '/kişi)</div></div>' +
      '<div class="kpi-card"><div class="kpi-val">' + (o.totalOutfits || 0) + '</div><div class="kpi-lbl">Toplam Kombin (+' + (o.periodOutfits || 0) + ' · Ort. ' + (o.avgOutfitsPerUser || 0) + '/kişi)</div></div>' +
      '<div class="kpi-card"><div class="kpi-val">' + (o.totalCalendarLogs || 0) + '</div><div class="kpi-lbl">Giyim Kaydı (+' + (o.periodCalendarLogs || 0) + ')</div></div>' +
      '<div class="kpi-card"><div class="kpi-val">' + (o.totalErrors || 0) + '</div><div class="kpi-lbl">İstemci Hatası</div></div>' +
    '</div>' +
    '<section><div class="sec-head"><span class="mono">Günlük Aktif Kullanıcı (DAU)</span></div>' + dauChart + '</section>' +
    '<section><div class="sec-head"><span class="mono">Özellik Benimsenme Matrisi</span><span class="mono">Olay + AI Kullanımı</span></div>' + pills + featTable + '</section>' +
    '<section><div class="sec-head"><span class="mono">En Çok Ziyaret Edilen Ekranlar</span></div>' + screensHtml + '</section>' +
    '<section><div class="grid-2">' + segCard('Platform Dağılımı', d.platforms) + segCard('Dil / Locale Dağılımı', d.locales) + '</div></section>';
}

function renderFunnels(d) {
  const act = d.activationFunnel || [];
  const actHtml = act.length
    ? '<div class="panel">' + act.map(s =>
        '<div class="row">' +
          '<div style="display:flex;justify-content:space-between;gap:8px;"><span><strong>' + s.step + '. ' + esc(s.label) + '</strong></span><span><strong>' + s.users + '</strong> <span class="user-sub">(' + s.pctOfTotal + '% toplam · ' + s.stepConversionPct + '% adım)</span></span></div>' +
          '<div class="bar-track"><div class="bar-fill" style="width:' + Math.max(2, Math.min(100, s.pctOfTotal)) + '%"></div></div>' +
        '</div>'
      ).join('') + '</div>'
    : '<div class="panel empty">Huni verisi yok.</div>';

  const cohorts = d.cohorts || [];
  const fmtC = (v) => (v === null || v === undefined) ? '—' : (v + '%');
  const cohortHtml = cohorts.length
    ? '<div class="panel table-scroll"><table><thead><tr><th>Hafta</th><th>Kişi</th><th>D1</th><th>D7</th><th>D14</th><th>D30</th></tr></thead><tbody>' +
      cohorts.map(c =>
        '<tr><td><strong>' + esc(c.week) + '</strong></td><td>' + c.size + '</td>' +
        '<td class="cell-heat" style="' + heatStyle(c.d1Pct) + '">' + fmtC(c.d1Pct) + '</td>' +
        '<td class="cell-heat" style="' + heatStyle(c.d7Pct) + '">' + fmtC(c.d7Pct) + '</td>' +
        '<td class="cell-heat" style="' + heatStyle(c.d14Pct) + '">' + fmtC(c.d14Pct) + '</td>' +
        '<td class="cell-heat" style="' + heatStyle(c.d30Pct) + '">' + fmtC(c.d30Pct) + '</td></tr>'
      ).join('') + '</tbody></table></div>'
    : '<div class="panel empty">Henüz kohort verisi yok.</div>';

  const lf = d.landingFunnel || {};
  const roomsHtml = (lf.rooms && lf.rooms.length)
    ? lf.rooms.map(r => '<div class="row" style="display:flex;justify-content:space-between;"><span>' + esc(r.room) + '</span><strong>' + r.count + '</strong></div>').join('')
    : '<div class="empty">Oda tıklaması yok.</div>';
  const srcHtml = (lf.topSources && lf.topSources.length)
    ? '<div class="panel table-scroll"><table><thead><tr><th>Kaynak</th><th>Ortam</th><th>Kampanya</th><th>Ziyaretçi</th><th>CTA</th></tr></thead><tbody>' +
      lf.topSources.map(s => '<tr><td><strong>' + esc(s.source) + '</strong></td><td>' + esc(s.medium || '—') + '</td><td>' + esc(s.campaign || '—') + '</td><td>' + s.visitors + '</td><td>' + s.ctaClicks + '</td></tr>').join('') +
      '</tbody></table></div>'
    : '<div class="panel empty">Henüz landing / UTM trafiği yok.</div>';

  const mf = d.monetizationFunnel || {};
  const trigHtml = (mf.topTriggers && mf.topTriggers.length)
    ? mf.topTriggers.map(t => '<div class="row" style="display:flex;justify-content:space-between;"><span>' + esc(t.trigger) + '</span><strong>' + t.count + '</strong></div>').join('')
    : '<div class="empty">Henüz paywall tetikleyicisi yok.</div>';

  return '<section style="margin-top:0;"><div class="sec-head"><span class="mono">Aktivasyon Hunisi (Tüm Kullanıcılar)</span></div>' + actHtml + '</section>' +
    '<section><div class="sec-head"><span class="mono">Haftalık Tutundurma Kohortları</span></div>' + cohortHtml + '</section>' +
    '<section><div class="sec-head"><span class="mono">Landing &amp; Hikaye Hunisi</span><span class="mono">Tamamlanma: ' + (lf.completionRatePct || 0) + '%</span></div>' +
      '<div class="grid-3" style="margin-bottom:12px;">' +
        '<div class="kpi-card"><div class="kpi-val">' + (lf.uniqueVisitors || 0) + '</div><div class="kpi-lbl">Ziyaretçi</div></div>' +
        '<div class="kpi-card"><div class="kpi-val">' + (lf.storyStarted || 0) + ' → ' + (lf.storyCompleted || 0) + '</div><div class="kpi-lbl">Hikaye Başladı / Bitti</div></div>' +
        '<div class="kpi-card"><div class="kpi-val">' + (lf.appStoreClicks || 0) + ' / ' + (lf.webAppClicks || 0) + '</div><div class="kpi-lbl">App Store / Web</div></div>' +
        '<div class="kpi-card"><div class="kpi-val">' + (lf.loginClicks || 0) + ' / ' + (lf.signupClicks || 0) + '</div><div class="kpi-lbl">Giriş / Kayıt</div></div>' +
      '</div>' +
      '<div class="grid-2">' + srcHtml + '<div class="panel"><div class="row"><strong class="mono">Butik Odaları</strong></div>' + roomsHtml + '</div></div>' +
    '</section>' +
    '<section><div class="sec-head"><span class="mono">Monetizasyon &amp; Paywall Hunisi</span></div>' +
      '<div class="grid-3" style="margin-bottom:12px;">' +
        '<div class="kpi-card"><div class="kpi-val">' + (mf.paywallViews || 0) + '</div><div class="kpi-lbl">Paywall (Plus ' + (mf.plusViews || 0) + ' · Kredi ' + (mf.creditsViews || 0) + ')</div></div>' +
        '<div class="kpi-card"><div class="kpi-val">' + (mf.quotaHits || 0) + '</div><div class="kpi-lbl">Limit / Kilit Çarpma</div></div>' +
        '<div class="kpi-card"><div class="kpi-val">' + (mf.checkoutStarts || 0) + '</div><div class="kpi-lbl">Ödeme Başladı</div></div>' +
        '<div class="kpi-card"><div class="kpi-val">' + (mf.purchases || 0) + '</div><div class="kpi-lbl">Satın Alma (' + (mf.purchaseFailures || 0) + ' hata · ' + (mf.restores || 0) + ' geri yükle)</div></div>' +
      '</div>' +
      '<div class="panel"><div class="row"><strong class="mono">En Çok Paywall Tetikleyen Özellikler</strong></div>' + trigHtml + '</div>' +
    '</section>';
}

function renderErrors(d) {
  const sum = d.errorSummary || [];
  const rec = d.recentErrors || [];
  const sumHtml = sum.length
    ? '<div class="panel table-scroll"><table><thead><tr><th>Hata Türü</th><th>Ekran</th><th>Platform</th><th>Sayı</th><th>Fatal</th><th>Son Görülme</th></tr></thead><tbody>' +
      sum.map(e => '<tr><td><strong>' + esc(e.errorType || 'error') + '</strong></td><td>' + esc(e.screen || '—') + '</td><td>' + esc(e.platform || '—') + '</td><td>' + e.count + '</td><td>' + e.fatalCount + '</td><td>' + esc((e.lastSeenAt || '').replace('T',' ').slice(0,16)) + '</td></tr>').join('') +
      '</tbody></table></div>'
    : '<div class="panel empty">Bu dönemde kayıtlı istemci hatası yok 🎉</div>';
  const recHtml = rec.length
    ? '<div class="panel">' + rec.map(e =>
        '<div class="row">' +
          '<div><span class="status-dot ' + (e.fatal ? 'status-err' : 'status-ok') + '"></span><strong>' + esc(e.errorType || 'error') + '</strong> · ' + esc(e.platform || '—') + ' · ' + esc(e.screen || '—') + (e.fatal ? ' <span class="mono" style="color:var(--err);">FATAL</span>' : '') + '</div>' +
          '<div class="user-sub" style="margin-top:4px;word-break:break-word;">' + esc(e.message) + '</div>' +
          '<div class="user-sub">' + esc(e.appVersion || '') + ' · ' + esc((e.createdAt || '').replace('T',' ').slice(0,16)) + '</div>' +
        '</div>'
      ).join('') + '</div>'
    : '<div class="panel empty">Son hata akışı boş.</div>';
  return '<section style="margin-top:0;"><div class="sec-head"><span class="mono">Gruplanmış Hata Özeti</span></div>' + sumHtml + '</section>' +
    '<section><div class="sec-head"><span class="mono">Son Hatalar (İlk 25)</span></div>' + recHtml + '</section>';
}

function renderCost(d) {
  const s = d.summary || {};
  const maxDaily = Math.max(...(d.daily || []).map(x => x.costMicros || 0), 1);
  const maxFeat = Math.max(...(d.byFeature || []).map(x => x.costMicros || 0), 1);

  const dailyHtml = (d.daily && d.daily.length)
    ? '<div class="panel daily-chart">' + d.daily.slice(-14).map(p => {
        const h = Math.max(4, Math.round((p.costMicros / maxDaily) * 86));
        return '<div class="d-col" title="' + esc(p.date) + ' · ' + fmtUsd(p.costUsd) + ' (' + p.calls + ' çağrı)">' +
          '<div class="d-bar" style="height:' + h + 'px"></div>' +
          '<span class="d-lbl">' + esc(p.date.slice(8)) + '</span></div>';
      }).join('') + '</div>'
    : '<div class="panel empty">Bu dönemde günlük kayıt yok.</div>';

  const usersHtml = (d.byUser && d.byUser.length)
    ? '<div class="panel">' + d.byUser.map((u, idx) => {
        const sub = (u.features || []).map(f =>
          '<div class="sub-item"><span>' + esc(f.feature) + ' · ' + f.calls + ' çağrı</span><span>' + fmtUsd(f.costUsd) + '</span></div>'
        ).join('');
        const uLabel = u.displayName || u.email || u.owner;
        const uUidSub = (u.displayName || u.email) ? (' · ' + esc(u.owner)) : '';
        return '<div class="row"><button class="user-btn" onclick="this.parentElement.classList.toggle(\'open\')">' +
          '<div style="display:flex;align-items:center;gap:8px;min-width:0;">' +
            '<span class="idx">' + String(idx + 1).padStart(2, '0') + '</span>' +
            '<div><div class="user-name">' + esc(uLabel) + '</div>' +
            '<div class="user-sub">' + u.calls + ' çağrı · ' + u.images + ' görsel · En çok: ' + esc(u.topFeature || '—') + uUidSub + '</div></div>' +
          '</div>' +
          '<div class="cost">' + fmtUsd(u.costUsd) + '</div>' +
        '</button><div class="sub-list">' + sub + '</div></div>';
      }).join('') + '</div>'
    : '<div class="panel empty">Henüz kullanıcı bazlı AI kaydı yok.</div>';

  const featHtml = (d.byFeature && d.byFeature.length)
    ? '<div class="panel">' + d.byFeature.map(f => {
        const pct = Math.max(2, Math.round((f.costMicros / maxFeat) * 100));
        return '<div class="row">' +
          '<div style="display:flex;justify-content:space-between;gap:8px;">' +
            '<div><strong>' + esc(f.feature) + '</strong> <span class="user-sub">(' + esc(f.model) + ')</span></div>' +
            '<div class="cost">' + fmtUsd(f.costUsd) + '</div>' +
          '</div>' +
          '<div class="user-sub">' + f.calls + ' çağrı · Ort. ' + fmtUsd(f.avgCostMicros / 1e6) + ' · ' + f.avgLatencyMs + ' ms</div>' +
          '<div class="bar-track"><div class="bar-fill" style="width:' + pct + '%"></div></div>' +
        '</div>';
      }).join('') + '</div>'
    : '<div class="panel empty">Henüz özellik kaydı yok.</div>';

  const recentHtml = (d.recent && d.recent.length)
    ? '<div class="panel">' + d.recent.map(ev =>
        '<div class="row" style="display:flex;justify-content:space-between;align-items:center;gap:12px;">' +
          '<div><span class="status-dot ' + (ev.status === 'ok' ? 'status-ok' : 'status-err') + '"></span>' +
          '<strong>' + esc(ev.ownerLabel || ev.owner) + '</strong> · ' + esc(ev.feature) +
          '<div class="user-sub">' + esc(ev.model) + ' · ' + ev.tokens + ' tok · ' + ev.latencyMs + ' ms · ' + esc((ev.createdAt || '').replace('T', ' ').slice(0, 16)) + '</div></div>' +
          '<div class="cost">' + fmtUsd(ev.costUsd) + '</div>' +
        '</div>'
      ).join('') + '</div>'
    : '<div class="panel empty">Henüz AI çağrısı kaydedilmedi.</div>';

  const billingHtml = d.billing
    ? '<section><div class="sec-head"><span class="mono">Abonelik &amp; Kredi Yükümlülüğü</span><span class="mono">' + esc((d.billing.enforcementMode || 'off').toUpperCase()) + '</span></div>' +
        '<div class="panel"><div class="row" style="display:flex;justify-content:space-between;align-items:center;gap:12px;flex-wrap:wrap;">' +
          '<div><strong>' + (d.billing.activePlusUsers || 0) + ' Plus (+' + (d.billing.complimentaryPlusUsers || 0) + ' hediye)' + (d.billing.unlimitedUsers ? ' · ' + d.billing.unlimitedUsers + ' Unlimited' : '') + '</strong><div class="user-sub">Aktif aboneler</div></div>' +
          '<div><strong>' + (d.billing.totalCreditLiabilityCount || 0) + ' Kredi · ' + fmtUsd(d.billing.creditLiabilityUsd) + '</strong><div class="user-sub">Kredi yükümlülüğü</div></div>' +
          '<div><strong>' + fmtUsd(d.billing.todaySpendUsd) + ' / ' + fmtUsd(d.billing.dailyBudgetUsd) + '</strong><div class="user-sub">Bugün / günlük bütçe</div></div>' +
        '</div></div></section>'
    : '';

  return '<div class="folio">' +
      '<div class="folio-top"><span class="m-lbl">YÖNETİM ALMANAĞI · ' + esc(d.periodLabel) + '</span><span class="m-lbl">' + esc(d.pricingVersion) + '</span></div>' +
      '<div class="big">' + fmtUsd(s.totalCostUsd) + '</div>' +
      '<div class="metrics">' +
        '<div><div class="m-val">' + (s.totalCalls || 0) + '</div><div class="m-lbl">ÇAĞRI' + (s.errorCalls ? ' (' + s.errorCalls + ' HATA)' : '') + '</div></div>' +
        '<div><div class="m-val">' + (s.activeUsers || 0) + '</div><div class="m-lbl">KULLANICI</div></div>' +
        '<div><div class="m-val">' + (s.totalImages || 0) + '</div><div class="m-lbl">GÖRSEL</div></div>' +
      '</div>' +
    '</div>' +
    billingHtml +
    '<section><div class="sec-head"><span class="mono">Günlük Harcama</span></div>' + dailyHtml + '</section>' +
    '<section><div class="sec-head"><span class="mono">Kullanıcı Başı Maliyet</span><span class="mono">Detay için dokun</span></div>' + usersHtml + '</section>' +
    '<section><div class="sec-head"><span class="mono">Özellik Dağılımı</span></div>' + featHtml + '</section>' +
    '<section><div class="sec-head"><span class="mono">Son Çağrılar</span></div>' + recentHtml + '</section>';
}

document.querySelectorAll('#mainTabs .btn').forEach(b => {
  b.onclick = () => {
    document.querySelectorAll('#mainTabs .btn').forEach(x => x.classList.remove('active'));
    b.classList.add('active');
    activeTab = b.dataset.tab;
    render();
  };
});
document.querySelectorAll('.tabs .btn').forEach(b => {
  b.onclick = () => {
    document.querySelectorAll('.tabs .btn').forEach(x => x.classList.remove('active'));
    b.classList.add('active');
    range = b.dataset.range;
    load();
  };
});
document.getElementById('monthSelect').onchange = (e) => { month = e.target.value; load(); };
document.getElementById('refreshBtn').onclick = load;
load();
</script>
</body>
</html>`
