package handlers

import (
	"encoding/json"
	"io"
	"log/slog"
	"net"
	"net/http"
	"os"
	"regexp"
	"strconv"
	"strings"
	"sync"
	"time"

	authmw "gardrop-server/internal/middleware"
)

var (
	analyticsEventNameRe = regexp.MustCompile(`^[a-z][a-z0-9_]{0,63}$`)

	forbiddenPropKeys = map[string]struct{}{
		"email":         {},
		"password":      {},
		"token":         {},
		"authorization": {},
		"phone":         {},
		"name":          {},
		"displayname":   {},
		"display_name":  {},
		"notes":         {},
		"utterance":     {},
		"prompt":        {},
		"cookie":        {},
		"secret":        {},
	}

	publicLimiter = newIPRateLimiter(60, 20, time.Minute)

	pruneMu   sync.Mutex
	lastPrune time.Time
)

type ipRateBucket struct {
	tokens     float64
	lastRefill time.Time
}

type ipRateLimiter struct {
	mu      sync.Mutex
	buckets map[string]*ipRateBucket
	rate    float64 // tokens per second
	burst   float64
	window  time.Duration
	lastGC  time.Time
}

func newIPRateLimiter(perWindow int, burst int, window time.Duration) *ipRateLimiter {
	return &ipRateLimiter{
		buckets: make(map[string]*ipRateBucket),
		rate:    float64(perWindow) / window.Seconds(),
		burst:   float64(burst),
		window:  window,
	}
}

func (l *ipRateLimiter) allow(ip string, now time.Time) bool {
	if ip == "" {
		ip = "unknown"
	}
	l.mu.Lock()
	defer l.mu.Unlock()

	if now.Sub(l.lastGC) > 5*time.Minute {
		cutoff := now.Add(-10 * time.Minute)
		for k, b := range l.buckets {
			if b.lastRefill.Before(cutoff) {
				delete(l.buckets, k)
			}
		}
		l.lastGC = now
	}

	b := l.buckets[ip]
	if b == nil {
		b = &ipRateBucket{
			tokens:     l.burst - 1,
			lastRefill: now,
		}
		l.buckets[ip] = b
		return true
	}

	elapsed := now.Sub(b.lastRefill).Seconds()
	if elapsed > 0 {
		b.tokens += elapsed * l.rate
		if b.tokens > l.burst {
			b.tokens = l.burst
		}
		b.lastRefill = now
	}
	if b.tokens < 1 {
		return false
	}
	b.tokens -= 1
	return true
}

func clientIP(r *http.Request) string {
	if xff := strings.TrimSpace(r.Header.Get("X-Forwarded-For")); xff != "" {
		first, _, _ := strings.Cut(xff, ",")
		if ip := strings.TrimSpace(first); ip != "" {
			return ip
		}
	}
	host, _, err := net.SplitHostPort(strings.TrimSpace(r.RemoteAddr))
	if err == nil && host != "" {
		return host
	}
	return strings.TrimSpace(r.RemoteAddr)
}

func sanitizeEventName(raw string) (string, bool) {
	name := strings.ToLower(strings.TrimSpace(raw))
	if !analyticsEventNameRe.MatchString(name) {
		return "", false
	}
	return name, true
}

func isAllowedPublicEvent(name string) bool {
	return strings.HasPrefix(name, "landing_") ||
		strings.HasPrefix(name, "login_") ||
		strings.HasPrefix(name, "signup_") ||
		name == "legal_page_viewed"
}

func sanitizePropsJSON(props map[string]any) string {
	if len(props) == 0 {
		return "{}"
	}
	clean := make(map[string]any, len(props))
	for k, v := range props {
		key := strings.ToLower(strings.TrimSpace(k))
		if key == "" || len(key) > 48 {
			continue
		}
		if _, blocked := forbiddenPropKeys[key]; blocked {
			continue
		}
		switch val := v.(type) {
		case string:
			clean[key] = truncateRunes(strings.TrimSpace(val), 160)
		case bool, float64, float32, int, int64, uint, uint64:
			clean[key] = val
		}
	}
	if len(clean) == 0 {
		return "{}"
	}
	b, err := json.Marshal(clean)
	if err != nil {
		return "{}"
	}
	if len(b) > 2048 {
		return "{}"
	}
	return string(b)
}

func parseEventTimestamp(raw string, now time.Time) string {
	s := strings.TrimSpace(raw)
	if s != "" {
		if t, err := time.Parse(time.RFC3339, s); err == nil {
			// Guard against wildly skewed client clocks
			if t.After(now.Add(-30*24*time.Hour)) && t.Before(now.Add(24*time.Hour)) {
				return t.UTC().Format(time.RFC3339)
			}
		}
		if t, err := time.Parse(time.RFC3339Nano, s); err == nil {
			if t.After(now.Add(-30*24*time.Hour)) && t.Before(now.Add(24*time.Hour)) {
				return t.UTC().Format(time.RFC3339)
			}
		}
	}
	return now.UTC().Format(time.RFC3339)
}

type incomingAnalyticsEvent struct {
	EventName   string         `json:"eventName"`
	Category    string         `json:"category"`
	AnonID      string         `json:"anonId"`
	SessionID   string         `json:"sessionId"`
	Platform    string         `json:"platform"`
	AppVersion  string         `json:"appVersion"`
	Locale      string         `json:"locale"`
	Screen      string         `json:"screen"`
	Props       map[string]any `json:"props"`
	UTMSource   string         `json:"utmSource"`
	UTMMedium   string         `json:"utmMedium"`
	UTMCampaign string         `json:"utmCampaign"`
	Referrer    string         `json:"referrer"`
	CreatedAt   string         `json:"createdAt"`
}

type incomingClientError struct {
	Platform     string `json:"platform"`
	AppVersion   string `json:"appVersion"`
	Screen       string `json:"screen"`
	ErrorType    string `json:"errorType"`
	Message      string `json:"message"`
	StackSnippet string `json:"stackSnippet"`
	Fatal        bool   `json:"fatal"`
	CreatedAt    string `json:"createdAt"`
}

func (h *Handler) maybePruneAnalytics(now time.Time) {
	if h.db == nil {
		return
	}
	pruneMu.Lock()
	if !lastPrune.IsZero() && now.Sub(lastPrune) < 24*time.Hour {
		pruneMu.Unlock()
		return
	}
	lastPrune = now
	pruneMu.Unlock()

	days := 365
	if raw := strings.TrimSpace(os.Getenv("ANALYTICS_RETENTION_DAYS")); raw != "" {
		if parsed, err := strconv.Atoi(raw); err == nil && parsed >= 7 {
			days = parsed
		}
	}
	cutoff := now.AddDate(0, 0, -days).UTC().Format(time.RFC3339)
	if _, err := h.db.Exec(`DELETE FROM product_events WHERE created_at < ?`, cutoff); err != nil {
		slog.Warn("analytics.prune_events_failed", "err", err)
	}
	if _, err := h.db.Exec(`DELETE FROM client_errors WHERE created_at < ?`, cutoff); err != nil {
		slog.Warn("analytics.prune_errors_failed", "err", err)
	}
}

// RecordProductEvent inserts a single canonical server-side product event.
// Failures are logged and never abort the user-facing request.
func (h *Handler) RecordProductEvent(owner, category, eventName, platform string, props map[string]any) {
	if h == nil || h.db == nil {
		return
	}
	owner = strings.TrimSpace(owner)
	if owner != "" && h.getUserAnalyticsOptOut(owner) {
		return
	}
	name, ok := sanitizeEventName(eventName)
	if !ok {
		return
	}
	cat := truncateRunes(strings.ToLower(strings.TrimSpace(category)), 80)
	plat := truncateRunes(strings.ToLower(strings.TrimSpace(platform)), 80)
	if plat == "" {
		plat = "server"
	}
	now := time.Now().UTC()
	_, err := h.db.Exec(`INSERT INTO product_events (
		owner, anon_id, session_id, event_name, category, platform,
		app_version, locale, screen, props_json,
		utm_source, utm_medium, utm_campaign, referrer, created_at
	) VALUES (?, '', '', ?, ?, ?, '', '', '', ?, '', '', '', '', ?)`,
		owner, name, cat, plat, sanitizePropsJSON(props), now.Format(time.RFC3339),
	)
	if err != nil {
		slog.Warn("analytics.record_failed", "err", err, "event", name)
	}
}

// IngestAnalyticsEventsAPI accepts batched product events and client errors from authenticated clients.
func (h *Handler) IngestAnalyticsEventsAPI(w http.ResponseWriter, r *http.Request) {
	w.Header().Set("Content-Type", "application/json")
	owner := strings.TrimSpace(authmw.UserFromContext(r))
	if owner == "" {
		w.WriteHeader(http.StatusUnauthorized)
		w.Write([]byte(`{"error":"unauthorized"}`))
		return
	}
	if h.getUserAnalyticsOptOut(owner) {
		w.WriteHeader(http.StatusAccepted)
		w.Write([]byte(`{"ok":true,"skipped":true}`))
		return
	}

	var req struct {
		Events []incomingAnalyticsEvent `json:"events"`
		Errors []incomingClientError    `json:"errors"`
	}
	if err := json.NewDecoder(io.LimitReader(r.Body, 64<<10)).Decode(&req); err != nil {
		w.WriteHeader(http.StatusBadRequest)
		w.Write([]byte(`{"error":"invalid request body"}`))
		return
	}
	if len(req.Events) > 50 {
		req.Events = req.Events[:50]
	}
	if len(req.Errors) > 10 {
		req.Errors = req.Errors[:10]
	}

	now := time.Now().UTC()
	h.maybePruneAnalytics(now)

	acceptedEvents := 0
	acceptedErrors := 0
	if h.db != nil && (len(req.Events) > 0 || len(req.Errors) > 0) {
		tx, err := h.db.Begin()
		if err != nil {
			w.WriteHeader(http.StatusInternalServerError)
			json.NewEncoder(w).Encode(map[string]string{"error": err.Error()})
			return
		}
		defer func() { _ = tx.Rollback() }()

		for _, ev := range req.Events {
			name, ok := sanitizeEventName(ev.EventName)
			if !ok {
				continue
			}
			_, err := tx.Exec(`INSERT INTO product_events (
				owner, anon_id, session_id, event_name, category, platform,
				app_version, locale, screen, props_json,
				utm_source, utm_medium, utm_campaign, referrer, created_at
			) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)`,
				owner,
				truncateRunes(strings.TrimSpace(ev.AnonID), 80),
				truncateRunes(strings.TrimSpace(ev.SessionID), 80),
				name,
				truncateRunes(strings.ToLower(strings.TrimSpace(ev.Category)), 80),
				truncateRunes(strings.ToLower(strings.TrimSpace(ev.Platform)), 80),
				truncateRunes(strings.TrimSpace(ev.AppVersion), 80),
				truncateRunes(strings.ToLower(strings.TrimSpace(ev.Locale)), 80),
				truncateRunes(strings.TrimSpace(ev.Screen), 80),
				sanitizePropsJSON(ev.Props),
				truncateRunes(strings.ToLower(strings.TrimSpace(ev.UTMSource)), 80),
				truncateRunes(strings.ToLower(strings.TrimSpace(ev.UTMMedium)), 80),
				truncateRunes(strings.ToLower(strings.TrimSpace(ev.UTMCampaign)), 80),
				truncateRunes(strings.TrimSpace(ev.Referrer), 300),
				parseEventTimestamp(ev.CreatedAt, now),
			)
			if err == nil {
				acceptedEvents++
			}
		}

		for _, ce := range req.Errors {
			msg := truncateRunes(strings.TrimSpace(ce.Message), 500)
			if msg == "" {
				continue
			}
			fatalInt := 0
			if ce.Fatal {
				fatalInt = 1
			}
			_, err := tx.Exec(`INSERT INTO client_errors (
				owner, platform, app_version, screen, error_type,
				message, stack_snippet, fatal, created_at
			) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)`,
				owner,
				truncateRunes(strings.ToLower(strings.TrimSpace(ce.Platform)), 80),
				truncateRunes(strings.TrimSpace(ce.AppVersion), 80),
				truncateRunes(strings.TrimSpace(ce.Screen), 80),
				truncateRunes(strings.TrimSpace(ce.ErrorType), 80),
				msg,
				truncateRunes(strings.TrimSpace(ce.StackSnippet), 2000),
				fatalInt,
				parseEventTimestamp(ce.CreatedAt, now),
			)
			if err == nil {
				acceptedErrors++
			}
		}

		if err := tx.Commit(); err != nil {
			w.WriteHeader(http.StatusInternalServerError)
			json.NewEncoder(w).Encode(map[string]string{"error": err.Error()})
			return
		}
	}

	w.WriteHeader(http.StatusAccepted)
	json.NewEncoder(w).Encode(map[string]any{
		"ok":     true,
		"events": acceptedEvents,
		"errors": acceptedErrors,
	})
}

// IngestPublicAnalyticsAPI accepts rate-limited anonymous funnel events from landing, login, and legal pages.
func (h *Handler) IngestPublicAnalyticsAPI(w http.ResponseWriter, r *http.Request) {
	w.Header().Set("Content-Type", "application/json")
	now := time.Now().UTC()
	if !publicLimiter.allow(clientIP(r), now) {
		w.WriteHeader(http.StatusTooManyRequests)
		w.Write([]byte(`{"error":"rate_limited"}`))
		return
	}

	var req struct {
		Events []incomingAnalyticsEvent `json:"events"`
	}
	if err := json.NewDecoder(io.LimitReader(r.Body, 32<<10)).Decode(&req); err != nil {
		w.WriteHeader(http.StatusBadRequest)
		w.Write([]byte(`{"error":"invalid request body"}`))
		return
	}
	if len(req.Events) > 25 {
		req.Events = req.Events[:25]
	}

	h.maybePruneAnalytics(now)

	accepted := 0
	if h.db != nil && len(req.Events) > 0 {
		tx, err := h.db.Begin()
		if err != nil {
			w.WriteHeader(http.StatusInternalServerError)
			json.NewEncoder(w).Encode(map[string]string{"error": err.Error()})
			return
		}
		defer func() { _ = tx.Rollback() }()

		for _, ev := range req.Events {
			name, ok := sanitizeEventName(ev.EventName)
			if !ok || !isAllowedPublicEvent(name) {
				continue
			}
			plat := strings.ToLower(strings.TrimSpace(ev.Platform))
			if plat != "landing" && plat != "web" {
				plat = "landing"
			}
			cat := truncateRunes(strings.ToLower(strings.TrimSpace(ev.Category)), 80)
			if cat == "" {
				cat = "acquisition"
			}
			_, err := tx.Exec(`INSERT INTO product_events (
				owner, anon_id, session_id, event_name, category, platform,
				app_version, locale, screen, props_json,
				utm_source, utm_medium, utm_campaign, referrer, created_at
			) VALUES ('', ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)`,
				truncateRunes(strings.TrimSpace(ev.AnonID), 80),
				truncateRunes(strings.TrimSpace(ev.SessionID), 80),
				name,
				cat,
				plat,
				truncateRunes(strings.TrimSpace(ev.AppVersion), 80),
				truncateRunes(strings.ToLower(strings.TrimSpace(ev.Locale)), 80),
				truncateRunes(strings.TrimSpace(ev.Screen), 80),
				sanitizePropsJSON(ev.Props),
				truncateRunes(strings.ToLower(strings.TrimSpace(ev.UTMSource)), 80),
				truncateRunes(strings.ToLower(strings.TrimSpace(ev.UTMMedium)), 80),
				truncateRunes(strings.ToLower(strings.TrimSpace(ev.UTMCampaign)), 80),
				truncateRunes(strings.TrimSpace(ev.Referrer), 300),
				parseEventTimestamp(ev.CreatedAt, now),
			)
			if err == nil {
				accepted++
			}
		}

		if err := tx.Commit(); err != nil {
			w.WriteHeader(http.StatusInternalServerError)
			json.NewEncoder(w).Encode(map[string]string{"error": err.Error()})
			return
		}
	}

	w.WriteHeader(http.StatusAccepted)
	json.NewEncoder(w).Encode(map[string]any{
		"ok":     true,
		"events": accepted,
	})
}
