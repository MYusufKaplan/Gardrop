package handlers

import (
	"encoding/csv"
	"encoding/json"
	"fmt"
	"math"
	"net/http"
	"sort"
	"strconv"
	"strings"
	"time"

	"gardrop-server/internal/webapp"
)

type analyticsGA4Status struct {
	Configured    bool   `json:"configured"`
	MeasurementID string `json:"measurementId,omitempty"`
}

type analyticsOverview struct {
	TotalUsers         int     `json:"totalUsers"`
	NewUsers           int     `json:"newUsers"`
	DAU                int     `json:"dau"`
	WAU                int     `json:"wau"`
	MAU                int     `json:"mau"`
	StickinessPct      float64 `json:"stickinessPct"`
	TotalEvents        int     `json:"totalEvents"`
	ScreenViews        int     `json:"screenViews"`
	TotalErrors        int     `json:"totalErrors"`
	TotalItems         int     `json:"totalItems"`
	PeriodItems        int     `json:"periodItems"`
	TotalOutfits       int     `json:"totalOutfits"`
	PeriodOutfits      int     `json:"periodOutfits"`
	TotalCalendarLogs  int     `json:"totalCalendarLogs"`
	PeriodCalendarLogs int     `json:"periodCalendarLogs"`
	AvgItemsPerUser    float64 `json:"avgItemsPerUser"`
	AvgOutfitsPerUser  float64 `json:"avgOutfitsPerUser"`
}

type funnelStep struct {
	Step              int     `json:"step"`
	Label             string  `json:"label"`
	Users             int     `json:"users"`
	PctOfTotal        float64 `json:"pctOfTotal"`
	StepConversionPct float64 `json:"stepConversionPct"`
}

type featureAdoptionRow struct {
	Feature       string  `json:"feature"`
	Category      string  `json:"category"`
	Events        int     `json:"events"`
	UniqueUsers   int     `json:"uniqueUsers"`
	AdoptionPct   float64 `json:"adoptionPct"`
	EventsPerUser float64 `json:"eventsPerUser"`
}

type screenViewRow struct {
	Screen        string `json:"screen"`
	Views         int    `json:"views"`
	UniqueUsers   int    `json:"uniqueUsers"`
	AvgDurationMs int64  `json:"avgDurationMs"`
}

type dailyActivityPoint struct {
	Date     string `json:"date"`
	DAU      int    `json:"dau"`
	NewUsers int    `json:"newUsers"`
	Events   int    `json:"events"`
	AICalls  int    `json:"aiCalls"`
	Errors   int    `json:"errors"`
}

type segmentBreakdownRow struct {
	Key         string `json:"key"`
	Events      int    `json:"events"`
	UniqueUsers int    `json:"uniqueUsers"`
}

type cohortRow struct {
	Week   string `json:"week"`
	Size   int    `json:"size"`
	D1Pct  *int   `json:"d1Pct"`
	D7Pct  *int   `json:"d7Pct"`
	D14Pct *int   `json:"d14Pct"`
	D30Pct *int   `json:"d30Pct"`
}

type landingSourceRow struct {
	Source    string `json:"source"`
	Medium    string `json:"medium"`
	Campaign  string `json:"campaign"`
	Referrer  string `json:"referrer"`
	Visitors  int    `json:"visitors"`
	CTAClicks int    `json:"ctaClicks"`
}

type landingRoomRow struct {
	Room  string `json:"room"`
	Count int    `json:"count"`
}

type landingFunnelSummary struct {
	UniqueVisitors    int                `json:"uniqueVisitors"`
	StoryStarted      int                `json:"storyStarted"`
	StoryCompleted    int                `json:"storyCompleted"`
	StorySkipped      int                `json:"storySkipped"`
	CompletionRatePct float64            `json:"completionRatePct"`
	BoutiqueViews     int                `json:"boutiqueViews"`
	DownloadOpens     int                `json:"downloadOpens"`
	AppStoreClicks    int                `json:"appStoreClicks"`
	WebAppClicks      int                `json:"webAppClicks"`
	LoginClicks       int                `json:"loginClicks"`
	SignupClicks      int                `json:"signupClicks"`
	Rooms             []landingRoomRow   `json:"rooms"`
	TopSources        []landingSourceRow `json:"topSources"`
}

type triggerRow struct {
	Trigger string `json:"trigger"`
	Count   int    `json:"count"`
}

type monetizationFunnelSummary struct {
	PaywallViews     int          `json:"paywallViews"`
	PlusViews        int          `json:"plusViews"`
	CreditsViews     int          `json:"creditsViews"`
	QuotaHits        int          `json:"quotaHits"`
	CheckoutStarts   int          `json:"checkoutStarts"`
	Purchases        int          `json:"purchases"`
	PurchaseFailures int          `json:"purchaseFailures"`
	Restores         int          `json:"restores"`
	TopTriggers      []triggerRow `json:"topTriggers"`
}

type errorSummaryRow struct {
	ErrorType  string `json:"errorType"`
	Screen     string `json:"screen"`
	Platform   string `json:"platform"`
	Count      int    `json:"count"`
	FatalCount int    `json:"fatalCount"`
	LastSeenAt string `json:"lastSeenAt"`
}

type recentClientErrorRow struct {
	ID         int64  `json:"id"`
	Owner      string `json:"owner"`
	Platform   string `json:"platform"`
	AppVersion string `json:"appVersion"`
	Screen     string `json:"screen"`
	ErrorType  string `json:"errorType"`
	Message    string `json:"message"`
	Fatal      bool   `json:"fatal"`
	CreatedAt  string `json:"createdAt"`
}

type adminProductAnalyticsResponse struct {
	Range              string                    `json:"range"`
	Month              string                    `json:"month"`
	PeriodLabel        string                    `json:"periodLabel"`
	GeneratedAt        string                    `json:"generatedAt"`
	AvailableMonths    []string                  `json:"availableMonths"`
	GA4                analyticsGA4Status        `json:"ga4"`
	Overview           analyticsOverview         `json:"overview"`
	ActivationFunnel   []funnelStep              `json:"activationFunnel"`
	FeatureAdoption    []featureAdoptionRow      `json:"featureAdoption"`
	TopScreens         []screenViewRow           `json:"topScreens"`
	DailyActivity      []dailyActivityPoint      `json:"dailyActivity"`
	Platforms          []segmentBreakdownRow     `json:"platforms"`
	Locales            []segmentBreakdownRow     `json:"locales"`
	Cohorts            []cohortRow               `json:"cohorts"`
	LandingFunnel      landingFunnelSummary      `json:"landingFunnel"`
	MonetizationFunnel monetizationFunnelSummary `json:"monetizationFunnel"`
	ErrorSummary       []errorSummaryRow         `json:"errorSummary"`
	RecentErrors       []recentClientErrorRow    `json:"recentErrors"`
}

func isRealOwner(owner string) bool {
	o := strings.TrimSpace(owner)
	return o != "" && !strings.HasPrefix(o, "deleted:") && o != "unknown"
}

func round1(v float64) float64 {
	return math.Round(v*10) / 10
}

func pct(num, den int) float64 {
	if den <= 0 {
		return 0
	}
	return round1(float64(num) * 100.0 / float64(den))
}

func parseAnyTimestamp(raw string) (time.Time, bool) {
	s := strings.TrimSpace(raw)
	if s == "" {
		return time.Time{}, false
	}
	for _, layout := range []string{time.RFC3339Nano, time.RFC3339, "2006-01-02 15:04:05", "2006-01-02"} {
		if t, err := time.Parse(layout, s); err == nil {
			return t.UTC(), true
		}
	}
	if len(s) >= 10 {
		if t, err := time.Parse("2006-01-02", s[:10]); err == nil {
			return t.UTC(), true
		}
	}
	return time.Time{}, false
}

func weekStartUTC(t time.Time) time.Time {
	d := time.Date(t.Year(), t.Month(), t.Day(), 0, 0, 0, 0, time.UTC)
	offset := (int(d.Weekday()) + 6) % 7 // Monday = 0
	return d.AddDate(0, 0, -offset)
}

func (h *Handler) computeProductAnalytics(rangeParam, monthParam string, now time.Time) (adminProductAnalyticsResponse, error) {
	normRange, normMonth, label, where, args := resolveUsageWindow(rangeParam, monthParam, now)
	gaID := webapp.GA4MeasurementID()

	resp := adminProductAnalyticsResponse{
		Range:              normRange,
		Month:              normMonth,
		PeriodLabel:        label,
		GeneratedAt:        now.UTC().Format(time.RFC3339),
		AvailableMonths:    []string{now.UTC().Format("2006-01")},
		GA4:                analyticsGA4Status{Configured: gaID != "", MeasurementID: gaID},
		ActivationFunnel:   []funnelStep{},
		FeatureAdoption:    []featureAdoptionRow{},
		TopScreens:         []screenViewRow{},
		DailyActivity:      []dailyActivityPoint{},
		Platforms:          []segmentBreakdownRow{},
		Locales:            []segmentBreakdownRow{},
		Cohorts:            []cohortRow{},
		LandingFunnel:      landingFunnelSummary{Rooms: []landingRoomRow{}, TopSources: []landingSourceRow{}},
		MonetizationFunnel: monetizationFunnelSummary{TopTriggers: []triggerRow{}},
		ErrorSummary:       []errorSummaryRow{},
		RecentErrors:       []recentClientErrorRow{},
	}
	if h.db == nil {
		return resp, nil
	}

	// Available months from product_events, ai_usage_events, and users
	monthSet := map[string]struct{}{now.UTC().Format("2006-01"): {}}
	for _, q := range []string{
		`SELECT DISTINCT substr(created_at, 1, 7) FROM product_events WHERE length(created_at) >= 7`,
		`SELECT DISTINCT substr(created_at, 1, 7) FROM ai_usage_events WHERE length(created_at) >= 7`,
		`SELECT DISTINCT substr(created_at, 1, 7) FROM users WHERE length(created_at) >= 7`,
	} {
		rows, err := h.db.Query(q)
		if err != nil {
			continue
		}
		for rows.Next() {
			var mo string
			if rows.Scan(&mo) == nil && len(mo) == 7 && mo[4] == '-' {
				monthSet[mo] = struct{}{}
			}
		}
		rows.Close()
	}
	months := make([]string, 0, len(monthSet))
	for mo := range monthSet {
		months = append(months, mo)
	}
	sort.Sort(sort.Reverse(sort.StringSlice(months)))
	resp.AvailableMonths = months

	// Registered users & cohorts
	type userMeta struct {
		uid       string
		createdAt time.Time
		hasDate   bool
	}
	allUsers := map[string]userMeta{}
	uRows, err := h.db.Query(`SELECT uid, created_at FROM users`)
	if err == nil {
		for uRows.Next() {
			var uid, ca string
			if uRows.Scan(&uid, &ca) == nil && isRealOwner(uid) {
				t, ok := parseAnyTimestamp(ca)
				allUsers[uid] = userMeta{uid: uid, createdAt: t, hasDate: ok}
			}
		}
		uRows.Close()
	}

	// Period new users + daily new users
	dailyNewUsers := map[string]int{}
	newUsersCount := 0
	var winStart, winEnd time.Time
	hasStart, hasEnd := false, false
	switch normRange {
	case "7d":
		s := now.UTC().AddDate(0, 0, -6)
		winStart = time.Date(s.Year(), s.Month(), s.Day(), 0, 0, 0, 0, time.UTC)
		hasStart = true
	case "30d":
		s := now.UTC().AddDate(0, 0, -29)
		winStart = time.Date(s.Year(), s.Month(), s.Day(), 0, 0, 0, 0, time.UTC)
		hasStart = true
	case "month":
		if parsed, pErr := time.Parse("2006-01", normMonth); pErr == nil {
			winStart = parsed.UTC()
			winEnd = parsed.UTC().AddDate(0, 1, 0)
			hasStart, hasEnd = true, true
		}
	}
	inWindow := func(t time.Time, ok bool) bool {
		if normRange == "all" {
			return true
		}
		if !ok {
			return false
		}
		if hasStart && t.Before(winStart) {
			return false
		}
		if hasEnd && !t.Before(winEnd) {
			return false
		}
		return true
	}
	for _, u := range allUsers {
		if inWindow(u.createdAt, u.hasDate) {
			newUsersCount++
			if u.hasDate {
				dailyNewUsers[u.createdAt.Format("2006-01-02")]++
			}
		}
	}

	// Aggregate activity dates per real user across all canonical tables for DAU/WAU/MAU & cohorts
	userActiveDays := map[string]map[string]struct{}{}
	dailyActiveSet := map[string]map[string]struct{}{}
	recordActive := func(owner, rawTime string, trackDailyInWindow bool) {
		if !isRealOwner(owner) {
			return
		}
		t, ok := parseAnyTimestamp(rawTime)
		if !ok {
			return
		}
		day := t.Format("2006-01-02")
		days := userActiveDays[owner]
		if days == nil {
			days = map[string]struct{}{}
			userActiveDays[owner] = days
		}
		days[day] = struct{}{}
		if trackDailyInWindow && inWindow(t, true) {
			ds := dailyActiveSet[day]
			if ds == nil {
				ds = map[string]struct{}{}
				dailyActiveSet[day] = ds
			}
			ds[owner] = struct{}{}
		}
	}

	for _, tblQuery := range []string{
		`SELECT owner, created_at FROM product_events WHERE owner != ''`,
		`SELECT owner, created_at FROM ai_usage_events WHERE owner != ''`,
		`SELECT owner, createdAt FROM clothing_items WHERE owner != ''`,
		`SELECT owner, createdAt FROM outfits WHERE owner != ''`,
		`SELECT owner, createdAt FROM calendar_entries WHERE owner != ''`,
	} {
		rows, qErr := h.db.Query(tblQuery)
		if qErr != nil {
			continue
		}
		for rows.Next() {
			var owner, ts string
			if rows.Scan(&owner, &ts) == nil {
				recordActive(owner, ts, true)
			}
		}
		rows.Close()
	}

	todayUTC := time.Date(now.Year(), now.Month(), now.Day(), 0, 0, 0, 0, time.UTC)
	d1Cut := todayUTC.Format("2006-01-02")
	d7Cut := todayUTC.AddDate(0, 0, -6).Format("2006-01-02")
	d30Cut := todayUTC.AddDate(0, 0, -29).Format("2006-01-02")
	dau, wau, mau := 0, 0, 0
	for _, days := range userActiveDays {
		inD, inW, inM := false, false, false
		for d := range days {
			if d >= d1Cut && d <= d1Cut {
				inD = true
			}
			if d >= d7Cut && d <= d1Cut {
				inW = true
			}
			if d >= d30Cut && d <= d1Cut {
				inM = true
			}
		}
		if inD {
			dau++
		}
		if inW {
			wau++
		}
		if inM {
			mau++
		}
	}

	// Counts & activation funnel sets across all time
	itemCounts := map[string]int{}
	totalItems, periodItems := 0, 0
	if rows, qErr := h.db.Query(`SELECT owner, createdAt FROM clothing_items`); qErr == nil {
		for rows.Next() {
			var owner, ts string
			if rows.Scan(&owner, &ts) == nil {
				totalItems++
				if isRealOwner(owner) {
					itemCounts[owner]++
				}
				t, ok := parseAnyTimestamp(ts)
				if inWindow(t, ok) {
					periodItems++
				}
			}
		}
		rows.Close()
	}

	outfitUsers := map[string]struct{}{}
	totalOutfits, periodOutfits := 0, 0
	if rows, qErr := h.db.Query(`SELECT owner, createdAt FROM outfits`); qErr == nil {
		for rows.Next() {
			var owner, ts string
			if rows.Scan(&owner, &ts) == nil {
				totalOutfits++
				if isRealOwner(owner) {
					outfitUsers[owner] = struct{}{}
				}
				t, ok := parseAnyTimestamp(ts)
				if inWindow(t, ok) {
					periodOutfits++
				}
			}
		}
		rows.Close()
	}

	calUsers := map[string]struct{}{}
	totalCalLogs, periodCalLogs := 0, 0
	if rows, qErr := h.db.Query(`SELECT owner, createdAt FROM calendar_entries`); qErr == nil {
		for rows.Next() {
			var owner, ts string
			if rows.Scan(&owner, &ts) == nil {
				totalCalLogs++
				if isRealOwner(owner) {
					calUsers[owner] = struct{}{}
				}
				t, ok := parseAnyTimestamp(ts)
				if inWindow(t, ok) {
					periodCalLogs++
				}
			}
		}
		rows.Close()
	}

	aiUsers := map[string]struct{}{}
	if rows, qErr := h.db.Query(`SELECT DISTINCT owner FROM ai_usage_events WHERE owner != ''`); qErr == nil {
		for rows.Next() {
			var owner string
			if rows.Scan(&owner) == nil && isRealOwner(owner) {
				aiUsers[owner] = struct{}{}
			}
		}
		rows.Close()
	}

	paidUsers := map[string]struct{}{}
	if rows, qErr := h.db.Query(`SELECT owner FROM subscription_entitlements WHERE plan IN ('plus', 'unlimited') AND status IN ('active', 'trialing', 'grace')`); qErr == nil {
		for rows.Next() {
			var owner string
			if rows.Scan(&owner) == nil && isRealOwner(owner) {
				paidUsers[owner] = struct{}{}
			}
		}
		rows.Close()
	}
	if rows, qErr := h.db.Query(`SELECT DISTINCT owner FROM store_purchases WHERE is_test = 0 AND owner != ''`); qErr == nil {
		for rows.Next() {
			var owner string
			if rows.Scan(&owner) == nil && isRealOwner(owner) {
				paidUsers[owner] = struct{}{}
			}
		}
		rows.Close()
	}

	// Build activation funnel counts across registered users (fall back to observed union if users table empty)
	funnelUniverse := len(allUsers)
	if funnelUniverse == 0 {
		funnelUniverse = len(userActiveDays)
	}
	has1Item, has3Items, hasOutfit, hasWear, hasAI, hasPaid := 0, 0, 0, 0, 0, 0
	countOwner := func(uid string) {
		if itemCounts[uid] >= 1 {
			has1Item++
		}
		if itemCounts[uid] >= 3 {
			has3Items++
		}
		if _, ok := outfitUsers[uid]; ok {
			hasOutfit++
		}
		if _, ok := calUsers[uid]; ok {
			hasWear++
		}
		if _, ok := aiUsers[uid]; ok {
			hasAI++
		}
		if _, ok := paidUsers[uid]; ok {
			hasPaid++
		}
	}
	if len(allUsers) > 0 {
		for uid := range allUsers {
			countOwner(uid)
		}
	} else {
		for uid := range userActiveDays {
			countOwner(uid)
		}
	}

	rawSteps := []struct {
		label string
		users int
	}{
		{"Kayıt Oldu", funnelUniverse},
		{"1+ Parça Ekledi", has1Item},
		{"3+ Parça (Dolap Hazır)", has3Items},
		{"1+ Kombin Oluşturdu", hasOutfit},
		{"1+ Kombin Giyildi", hasWear},
		{"1+ AI Özelliği Kullandı", hasAI},
		{"Ödeme Yaptı (Plus / Kredi)", hasPaid},
	}
	prevUsers := funnelUniverse
	for i, st := range rawSteps {
		stepConv := 100.0
		if i > 0 {
			stepConv = pct(st.users, prevUsers)
		}
		resp.ActivationFunnel = append(resp.ActivationFunnel, funnelStep{
			Step:              i + 1,
			Label:             st.label,
			Users:             st.users,
			PctOfTotal:        pct(st.users, funnelUniverse),
			StepConversionPct: stepConv,
		})
		prevUsers = st.users
	}

	// Process product_events in selected window
	type featAcc struct {
		category string
		events   int
		users    map[string]struct{}
	}
	type screenAcc struct {
		views       int
		users       map[string]struct{}
		durationSum int64
		durationCnt int64
	}
	type segAcc struct {
		events int
		users  map[string]struct{}
	}
	type sourceAcc struct {
		source    string
		medium    string
		campaign  string
		referrer  string
		visitors  map[string]struct{}
		ctaClicks int
	}

	featMap := map[string]*featAcc{}
	screenMap := map[string]*screenAcc{}
	platMap := map[string]*segAcc{}
	localeMap := map[string]*segAcc{}
	dailyEvents := map[string]int{}
	dailyAICalls := map[string]int{}
	dailyErrors := map[string]int{}
	activeAuthUsersInPeriod := map[string]struct{}{}

	anonVisitors := map[string]struct{}{}
	roomCounts := map[string]int{}
	sourceMap := map[string]*sourceAcc{}
	triggerCounts := map[string]int{}

	totalEvents := 0
	screenViews := 0
	addFeature := func(name, category, owner string) {
		fa := featMap[name]
		if fa == nil {
			fa = &featAcc{category: category, users: map[string]struct{}{}}
			featMap[name] = fa
		}
		fa.events++
		if isRealOwner(owner) {
			fa.users[owner] = struct{}{}
		}
	}

	peRows, err := h.db.Query(fmt.Sprintf(`SELECT
		owner, anon_id, event_name, category, platform, locale, screen,
		props_json, utm_source, utm_medium, utm_campaign, referrer, created_at
		FROM product_events
		WHERE %s`, where), args...)
	if err == nil {
		for peRows.Next() {
			var owner, anonID, eventName, category, platform, locale, screen, propsJSON, utmSource, utmMedium, utmCampaign, referrer, createdAt string
			if peRows.Scan(&owner, &anonID, &eventName, &category, &platform, &locale, &screen, &propsJSON, &utmSource, &utmMedium, &utmCampaign, &referrer, &createdAt) != nil {
				continue
			}
			totalEvents++
			day := createdAt
			if len(day) >= 10 {
				day = day[:10]
			}
			dailyEvents[day]++

			var props map[string]any
			if propsJSON != "" && propsJSON != "{}" {
				_ = json.Unmarshal([]byte(propsJSON), &props)
			}

			if owner == "" {
				// Anonymous acquisition / landing / login event
				visitorKey := anonID
				if visitorKey == "" {
					visitorKey = "anon:" + day
				}
				anonVisitors[visitorKey] = struct{}{}

				src := utmSource
				if src == "" {
					if referrer != "" {
						src = referrer
					} else {
						src = "direct"
					}
				}
				sKey := src + "|" + utmMedium + "|" + utmCampaign + "|" + referrer
				sa := sourceMap[sKey]
				if sa == nil {
					sa = &sourceAcc{
						source:   src,
						medium:   utmMedium,
						campaign: utmCampaign,
						referrer: referrer,
						visitors: map[string]struct{}{},
					}
					sourceMap[sKey] = sa
				}
				sa.visitors[visitorKey] = struct{}{}

				switch eventName {
				case "landing_story_started":
					resp.LandingFunnel.StoryStarted++
				case "landing_story_completed":
					resp.LandingFunnel.StoryCompleted++
				case "landing_story_skipped":
					resp.LandingFunnel.StorySkipped++
				case "landing_boutique_viewed":
					resp.LandingFunnel.BoutiqueViews++
				case "landing_download_opened":
					resp.LandingFunnel.DownloadOpens++
				case "landing_room_opened":
					room, _ := props["room"].(string)
					if room == "" {
						room = "unknown"
					}
					roomCounts[room]++
				case "landing_cta_clicked":
					sa.ctaClicks++
					target, _ := props["target"].(string)
					switch target {
					case "app_store":
						resp.LandingFunnel.AppStoreClicks++
					case "web_app":
						resp.LandingFunnel.WebAppClicks++
					case "login":
						resp.LandingFunnel.LoginClicks++
					case "signup":
						resp.LandingFunnel.SignupClicks++
					}
				case "login_page_viewed":
					resp.LandingFunnel.LoginClicks++
				case "signup_page_viewed":
					resp.LandingFunnel.SignupClicks++
				}
				continue
			}

			// Authenticated / anonymized product event
			if isRealOwner(owner) {
				activeAuthUsersInPeriod[owner] = struct{}{}
			}
			if platform != "" {
				pa := platMap[platform]
				if pa == nil {
					pa = &segAcc{users: map[string]struct{}{}}
					platMap[platform] = pa
				}
				pa.events++
				if isRealOwner(owner) {
					pa.users[owner] = struct{}{}
				}
			}
			if locale != "" {
				la := localeMap[locale]
				if la == nil {
					la = &segAcc{users: map[string]struct{}{}}
					localeMap[locale] = la
				}
				la.events++
				if isRealOwner(owner) {
					la.users[owner] = struct{}{}
				}
			}

			if eventName == "screen_view" {
				screenViews++
				sc := screen
				if sc == "" {
					sc, _ = props["screen_name"].(string)
				}
				if sc == "" {
					sc = "unknown"
				}
				sa := screenMap[sc]
				if sa == nil {
					sa = &screenAcc{users: map[string]struct{}{}}
					screenMap[sc] = sa
				}
				sa.views++
				if isRealOwner(owner) {
					sa.users[owner] = struct{}{}
				}
				if dur, ok := props["previous_duration_ms"].(float64); ok && dur > 0 && dur < 3_600_000 {
					sa.durationSum += int64(dur)
					sa.durationCnt++
				}
			} else if !strings.HasPrefix(eventName, "server_") {
				cat := category
				if cat == "" {
					cat = "engagement"
				}
				addFeature(eventName, cat, owner)
			}

			// Monetization funnel
			switch eventName {
			case "paywall_viewed":
				resp.MonetizationFunnel.PaywallViews++
				kind, _ := props["kind"].(string)
				if kind == "plus" {
					resp.MonetizationFunnel.PlusViews++
				} else if kind == "credits" {
					resp.MonetizationFunnel.CreditsViews++
				}
				if trig, _ := props["trigger_feature"].(string); trig != "" {
					triggerCounts[trig]++
				}
			case "billing_gate_hit":
				resp.MonetizationFunnel.QuotaHits++
				if trig, _ := props["feature"].(string); trig != "" {
					triggerCounts[trig]++
				} else if trig, _ := props["bucket"].(string); trig != "" {
					triggerCounts[trig]++
				}
			case "begin_checkout":
				resp.MonetizationFunnel.CheckoutStarts++
			case "purchase":
				resp.MonetizationFunnel.Purchases++
			case "purchase_failed":
				resp.MonetizationFunnel.PurchaseFailures++
			case "purchase_restored":
				resp.MonetizationFunnel.Restores++
			}
		}
		peRows.Close()
	}

	// Merge AI usage events into feature adoption (prefixed `ai:`) and daily activity
	aiRows, err := h.db.Query(fmt.Sprintf(`SELECT owner, feature, created_at FROM ai_usage_events WHERE %s`, where), args...)
	if err == nil {
		for aiRows.Next() {
			var owner, feature, createdAt string
			if aiRows.Scan(&owner, &feature, &createdAt) != nil {
				continue
			}
			day := createdAt
			if len(day) >= 10 {
				day = day[:10]
			}
			dailyAICalls[day]++
			if isRealOwner(owner) {
				activeAuthUsersInPeriod[owner] = struct{}{}
			}
			addFeature("ai:"+feature, "ai", owner)
		}
		aiRows.Close()
	}

	// Client errors in selected window
	type errKey struct {
		errorType string
		screen    string
		platform  string
	}
	errMap := map[errKey]*errorSummaryRow{}
	totalErrors := 0
	errRows, err := h.db.Query(fmt.Sprintf(`SELECT
		id, owner, platform, app_version, screen, error_type, message, fatal, created_at
		FROM client_errors
		WHERE %s
		ORDER BY created_at DESC, id DESC`, where), args...)
	if err == nil {
		for errRows.Next() {
			var (
				id                                                                int64
				owner, platform, appVersion, screen, errorType, message, created string
				fatalInt                                                          int
			)
			if errRows.Scan(&id, &owner, &platform, &appVersion, &screen, &errorType, &message, &fatalInt, &created) != nil {
				continue
			}
			totalErrors++
			day := created
			if len(day) >= 10 {
				day = day[:10]
			}
			dailyErrors[day]++

			ek := errKey{errorType: errorType, screen: screen, platform: platform}
			es := errMap[ek]
			if es == nil {
				es = &errorSummaryRow{
					ErrorType:  errorType,
					Screen:     screen,
					Platform:   platform,
					LastSeenAt: created,
				}
				errMap[ek] = es
			}
			es.Count++
			if fatalInt != 0 {
				es.FatalCount++
			}
			if created > es.LastSeenAt {
				es.LastSeenAt = created
			}
			if len(resp.RecentErrors) < 25 {
				resp.RecentErrors = append(resp.RecentErrors, recentClientErrorRow{
					ID:         id,
					Owner:      owner,
					Platform:   platform,
					AppVersion: appVersion,
					Screen:     screen,
					ErrorType:  errorType,
					Message:    message,
					Fatal:      fatalInt != 0,
					CreatedAt:  created,
				})
			}
		}
		errRows.Close()
	}

	// Overview
	userDenom := len(allUsers)
	if userDenom == 0 {
		userDenom = len(userActiveDays)
	}
	resp.Overview = analyticsOverview{
		TotalUsers:         len(allUsers),
		NewUsers:           newUsersCount,
		DAU:                dau,
		WAU:                wau,
		MAU:                mau,
		StickinessPct:      pct(dau, mau),
		TotalEvents:        totalEvents,
		ScreenViews:        screenViews,
		TotalErrors:        totalErrors,
		TotalItems:         totalItems,
		PeriodItems:        periodItems,
		TotalOutfits:       totalOutfits,
		PeriodOutfits:      periodOutfits,
		TotalCalendarLogs:  totalCalLogs,
		PeriodCalendarLogs: periodCalLogs,
	}
	if userDenom > 0 {
		resp.Overview.AvgItemsPerUser = round1(float64(totalItems) / float64(userDenom))
		resp.Overview.AvgOutfitsPerUser = round1(float64(totalOutfits) / float64(userDenom))
	}

	// Feature adoption ranked by unique users then total events
	adoptionDenom := len(activeAuthUsersInPeriod)
	if adoptionDenom == 0 {
		adoptionDenom = userDenom
	}
	for name, fa := range featMap {
		uu := len(fa.users)
		epu := 0.0
		if uu > 0 {
			epu = round1(float64(fa.events) / float64(uu))
		}
		resp.FeatureAdoption = append(resp.FeatureAdoption, featureAdoptionRow{
			Feature:       name,
			Category:      fa.category,
			Events:        fa.events,
			UniqueUsers:   uu,
			AdoptionPct:   pct(uu, adoptionDenom),
			EventsPerUser: epu,
		})
	}
	sort.Slice(resp.FeatureAdoption, func(i, j int) bool {
		if resp.FeatureAdoption[i].UniqueUsers != resp.FeatureAdoption[j].UniqueUsers {
			return resp.FeatureAdoption[i].UniqueUsers > resp.FeatureAdoption[j].UniqueUsers
		}
		if resp.FeatureAdoption[i].Events != resp.FeatureAdoption[j].Events {
			return resp.FeatureAdoption[i].Events > resp.FeatureAdoption[j].Events
		}
		return resp.FeatureAdoption[i].Feature < resp.FeatureAdoption[j].Feature
	})

	// Top 15 screens
	for sc, sa := range screenMap {
		avgDur := int64(0)
		if sa.durationCnt > 0 {
			avgDur = sa.durationSum / sa.durationCnt
		}
		resp.TopScreens = append(resp.TopScreens, screenViewRow{
			Screen:        sc,
			Views:         sa.views,
			UniqueUsers:   len(sa.users),
			AvgDurationMs: avgDur,
		})
	}
	sort.Slice(resp.TopScreens, func(i, j int) bool {
		if resp.TopScreens[i].Views != resp.TopScreens[j].Views {
			return resp.TopScreens[i].Views > resp.TopScreens[j].Views
		}
		return resp.TopScreens[i].Screen < resp.TopScreens[j].Screen
	})
	if len(resp.TopScreens) > 15 {
		resp.TopScreens = resp.TopScreens[:15]
	}

	// Platforms & locales
	for k, v := range platMap {
		resp.Platforms = append(resp.Platforms, segmentBreakdownRow{Key: k, Events: v.events, UniqueUsers: len(v.users)})
	}
	sort.Slice(resp.Platforms, func(i, j int) bool { return resp.Platforms[i].Events > resp.Platforms[j].Events })
	for k, v := range localeMap {
		resp.Locales = append(resp.Locales, segmentBreakdownRow{Key: k, Events: v.events, UniqueUsers: len(v.users)})
	}
	sort.Slice(resp.Locales, func(i, j int) bool { return resp.Locales[i].Events > resp.Locales[j].Events })

	// Daily activity timeline
	daySet := map[string]struct{}{}
	for d := range dailyActiveSet {
		daySet[d] = struct{}{}
	}
	for d := range dailyNewUsers {
		daySet[d] = struct{}{}
	}
	for d := range dailyEvents {
		daySet[d] = struct{}{}
	}
	for d := range dailyAICalls {
		daySet[d] = struct{}{}
	}
	for d := range dailyErrors {
		daySet[d] = struct{}{}
	}
	days := make([]string, 0, len(daySet))
	for d := range daySet {
		days = append(days, d)
	}
	sort.Strings(days)
	for _, d := range days {
		resp.DailyActivity = append(resp.DailyActivity, dailyActivityPoint{
			Date:     d,
			DAU:      len(dailyActiveSet[d]),
			NewUsers: dailyNewUsers[d],
			Events:   dailyEvents[d],
			AICalls:  dailyAICalls[d],
			Errors:   dailyErrors[d],
		})
	}

	// Weekly cohorts (last 8 ISO weeks)
	cohortMembers := map[string][]userMeta{}
	for _, u := range allUsers {
		if !u.hasDate {
			continue
		}
		wk := weekStartUTC(u.createdAt).Format("2006-01-02")
		cohortMembers[wk] = append(cohortMembers[wk], u)
	}
	cohortKeys := make([]string, 0, len(cohortMembers))
	for wk := range cohortMembers {
		cohortKeys = append(cohortKeys, wk)
	}
	sort.Sort(sort.Reverse(sort.StringSlice(cohortKeys)))
	if len(cohortKeys) > 8 {
		cohortKeys = cohortKeys[:8]
	}
	calcRetention := func(members []userMeta, targetDayOffset int) *int {
		eligible := 0
		retained := 0
		for _, u := range members {
			target := time.Date(u.createdAt.Year(), u.createdAt.Month(), u.createdAt.Day(), 0, 0, 0, 0, time.UTC).AddDate(0, 0, targetDayOffset)
			if target.After(todayUTC) {
				continue
			}
			eligible++
			targetDay := target.Format("2006-01-02")
			if days, ok := userActiveDays[u.uid]; ok {
				if _, hit := days[targetDay]; hit {
					retained++
				}
			}
		}
		if eligible == 0 {
			return nil
		}
		val := int(math.Round(float64(retained) * 100.0 / float64(eligible)))
		return &val
	}
	for _, wk := range cohortKeys {
		members := cohortMembers[wk]
		resp.Cohorts = append(resp.Cohorts, cohortRow{
			Week:   wk,
			Size:   len(members),
			D1Pct:  calcRetention(members, 1),
			D7Pct:  calcRetention(members, 7),
			D14Pct: calcRetention(members, 14),
			D30Pct: calcRetention(members, 30),
		})
	}

	// Landing summary
	resp.LandingFunnel.UniqueVisitors = len(anonVisitors)
	resp.LandingFunnel.CompletionRatePct = pct(resp.LandingFunnel.StoryCompleted, resp.LandingFunnel.StoryStarted)
	for rm, cnt := range roomCounts {
		resp.LandingFunnel.Rooms = append(resp.LandingFunnel.Rooms, landingRoomRow{Room: rm, Count: cnt})
	}
	sort.Slice(resp.LandingFunnel.Rooms, func(i, j int) bool { return resp.LandingFunnel.Rooms[i].Count > resp.LandingFunnel.Rooms[j].Count })
	for _, sa := range sourceMap {
		resp.LandingFunnel.TopSources = append(resp.LandingFunnel.TopSources, landingSourceRow{
			Source:    sa.source,
			Medium:    sa.medium,
			Campaign:  sa.campaign,
			Referrer:  sa.referrer,
			Visitors:  len(sa.visitors),
			CTAClicks: sa.ctaClicks,
		})
	}
	sort.Slice(resp.LandingFunnel.TopSources, func(i, j int) bool {
		if resp.LandingFunnel.TopSources[i].Visitors != resp.LandingFunnel.TopSources[j].Visitors {
			return resp.LandingFunnel.TopSources[i].Visitors > resp.LandingFunnel.TopSources[j].Visitors
		}
		return resp.LandingFunnel.TopSources[i].CTAClicks > resp.LandingFunnel.TopSources[j].CTAClicks
	})
	if len(resp.LandingFunnel.TopSources) > 10 {
		resp.LandingFunnel.TopSources = resp.LandingFunnel.TopSources[:10]
	}

	// Paywall triggers
	for trig, cnt := range triggerCounts {
		resp.MonetizationFunnel.TopTriggers = append(resp.MonetizationFunnel.TopTriggers, triggerRow{Trigger: trig, Count: cnt})
	}
	sort.Slice(resp.MonetizationFunnel.TopTriggers, func(i, j int) bool { return resp.MonetizationFunnel.TopTriggers[i].Count > resp.MonetizationFunnel.TopTriggers[j].Count })

	// Error summary
	for _, es := range errMap {
		resp.ErrorSummary = append(resp.ErrorSummary, *es)
	}
	sort.Slice(resp.ErrorSummary, func(i, j int) bool {
		if resp.ErrorSummary[i].Count != resp.ErrorSummary[j].Count {
			return resp.ErrorSummary[i].Count > resp.ErrorSummary[j].Count
		}
		return resp.ErrorSummary[i].LastSeenAt > resp.ErrorSummary[j].LastSeenAt
	})

	return resp, nil
}

// AdminProductAnalyticsAPI serves full product analytics, funnels, cohorts, and client errors for /admin.
func (h *Handler) AdminProductAnalyticsAPI(w http.ResponseWriter, r *http.Request) {
	now := time.Now().UTC()
	q := r.URL.Query()
	data, err := h.computeProductAnalytics(q.Get("range"), q.Get("month"), now)
	w.Header().Set("Content-Type", "application/json")
	if err != nil {
		w.WriteHeader(http.StatusInternalServerError)
		json.NewEncoder(w).Encode(map[string]string{"error": err.Error()})
		return
	}
	json.NewEncoder(w).Encode(data)
}

// AdminProductAnalyticsExportAPI downloads a CSV summary of feature adoption and daily activity.
func (h *Handler) AdminProductAnalyticsExportAPI(w http.ResponseWriter, r *http.Request) {
	now := time.Now().UTC()
	q := r.URL.Query()
	data, err := h.computeProductAnalytics(q.Get("range"), q.Get("month"), now)
	if err != nil {
		w.Header().Set("Content-Type", "application/json")
		w.WriteHeader(http.StatusInternalServerError)
		json.NewEncoder(w).Encode(map[string]string{"error": err.Error()})
		return
	}

	filename := fmt.Sprintf("ruella-analytics-%s.csv", now.Format("2006-01-02"))
	w.Header().Set("Content-Type", "text/csv; charset=utf-8")
	w.Header().Set("Content-Disposition", `attachment; filename="`+filename+`"`)

	cw := csv.NewWriter(w)
	_ = cw.Write([]string{"section", "key", "category_or_date", "count_or_dau", "unique_users_or_new", "adoption_or_ai", "events_per_user_or_errors"})
	for _, f := range data.FeatureAdoption {
		_ = cw.Write([]string{
			"feature_adoption",
			f.Feature,
			f.Category,
			strconv.Itoa(f.Events),
			strconv.Itoa(f.UniqueUsers),
			fmt.Sprintf("%.1f", f.AdoptionPct),
			fmt.Sprintf("%.1f", f.EventsPerUser),
		})
	}
	for _, d := range data.DailyActivity {
		_ = cw.Write([]string{
			"daily_activity",
			d.Date,
			strconv.Itoa(d.Events),
			strconv.Itoa(d.DAU),
			strconv.Itoa(d.NewUsers),
			strconv.Itoa(d.AICalls),
			strconv.Itoa(d.Errors),
		})
	}
	cw.Flush()
}
