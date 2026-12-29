package ai

import (
	"context"
	"encoding/json"
	"math"
	"os"
	"strings"
	"sync"
	"time"
)

// PricingVersion identifies the list-rate snapshot frozen into ai_usage_events rows.
const PricingVersion = "2026-12-v1"

type contextKey string

const (
	ownerContextKey   contextKey = "ai_owner"
	featureContextKey contextKey = "ai_feature"
)

// WithOwner tags a request context with the authenticated owner for usage attribution.
func WithOwner(ctx context.Context, owner string) context.Context {
	return context.WithValue(ctx, ownerContextKey, strings.TrimSpace(owner))
}

// OwnerFromContext returns the authenticated owner attached to ctx, or empty string.
func OwnerFromContext(ctx context.Context) string {
	if ctx == nil {
		return ""
	}
	if v, ok := ctx.Value(ownerContextKey).(string); ok {
		return v
	}
	return ""
}

// WithFeature tags a request context with a specific AI feature name.
func WithFeature(ctx context.Context, feature string) context.Context {
	return context.WithValue(ctx, featureContextKey, strings.TrimSpace(feature))
}

// FeatureFromContext returns the AI feature name attached to ctx, or empty string.
func FeatureFromContext(ctx context.Context) string {
	if ctx == nil {
		return ""
	}
	if v, ok := ctx.Value(featureContextKey).(string); ok {
		return v
	}
	return ""
}

// UsageEvent captures a single Gemini / Vertex AI call and its frozen USD cost.
type UsageEvent struct {
	Owner             string
	Feature           string
	Model             string
	Status            string // "ok" | "error"
	Attempts          int
	PromptTextTokens  int
	PromptImageTokens int
	OutputTextTokens  int
	OutputImageTokens int
	ThoughtTokens     int
	CachedTokens      int
	ImagesGenerated   int
	CostMicrosUSD     int64 // 1 USD = 1_000_000 micros
	PricingVersion    string
	LatencyMs         int64
	CreatedAt         time.Time
}

// ModelPricing defines per-1M-token USD rates for one Gemini model.
type ModelPricing struct {
	PromptTextPer1M        float64 `json:"promptTextPer1M"`
	PromptImagePer1M       float64 `json:"promptImagePer1M"`
	OutputTextPer1M        float64 `json:"outputTextPer1M"`
	OutputImagePer1M       float64 `json:"outputImagePer1M"`
	ThoughtPer1M           float64 `json:"thoughtPer1M"`
	CachedPer1M            float64 `json:"cachedPer1M"`
	FallbackPerImageMicros int64   `json:"fallbackPerImageMicros"`
}

var defaultPricingTable = map[string]ModelPricing{
	"gemini-3.5-flash-lite": {
		PromptTextPer1M:  0.30,
		PromptImagePer1M: 0.30,
		OutputTextPer1M:  2.50,
		ThoughtPer1M:     2.50,
		CachedPer1M:      0.03,
	},
	"gemini-3.1-flash-lite-image": {
		PromptTextPer1M:        0.25,
		PromptImagePer1M:       0.25,
		OutputTextPer1M:        1.50,
		OutputImagePer1M:       30.00,
		ThoughtPer1M:           1.50,
		CachedPer1M:            0.025,
		FallbackPerImageMicros: 34000, // ~$0.034 per 1K image
	},
	"gemini-3.1-flash-image": {
		PromptTextPer1M:        0.50,
		PromptImagePer1M:       0.50,
		OutputTextPer1M:        3.00,
		OutputImagePer1M:       60.00,
		ThoughtPer1M:           3.00,
		CachedPer1M:            0.05,
		FallbackPerImageMicros: 67000, // ~$0.067 per 1K image
	},
	"gemini-2.5-flash-lite": {
		PromptTextPer1M:  0.10,
		PromptImagePer1M: 0.10,
		OutputTextPer1M:  0.40,
		ThoughtPer1M:     0.40,
		CachedPer1M:      0.01,
	},
	"gemini-2.5-flash": {
		PromptTextPer1M:  0.30,
		PromptImagePer1M: 0.30,
		OutputTextPer1M:  2.50,
		ThoughtPer1M:     2.50,
		CachedPer1M:      0.03,
	},
	"gemini-2.5-flash-image": {
		PromptTextPer1M:        0.30,
		PromptImagePer1M:       0.30,
		OutputTextPer1M:        2.50,
		OutputImagePer1M:       30.00,
		ThoughtPer1M:           2.50,
		CachedPer1M:            0.03,
		FallbackPerImageMicros: 39000,
	},
}

var (
	pricingOverridesMu sync.RWMutex
	pricingOverrides   map[string]ModelPricing
	lastOverridesRaw   string
)

func getPricingOverrides() map[string]ModelPricing {
	raw := strings.TrimSpace(os.Getenv("AI_PRICING_OVERRIDES"))
	pricingOverridesMu.RLock()
	if raw == lastOverridesRaw {
		out := pricingOverrides
		pricingOverridesMu.RUnlock()
		return out
	}
	pricingOverridesMu.RUnlock()

	pricingOverridesMu.Lock()
	defer pricingOverridesMu.Unlock()
	lastOverridesRaw = raw
	if raw == "" {
		pricingOverrides = nil
		return nil
	}
	var parsed map[string]ModelPricing
	if err := json.Unmarshal([]byte(raw), &parsed); err != nil {
		pricingOverrides = nil
		return nil
	}
	normalized := make(map[string]ModelPricing, len(parsed))
	for k, v := range parsed {
		normalized[strings.ToLower(strings.TrimSpace(k))] = v
	}
	pricingOverrides = normalized
	return pricingOverrides
}

func lookupPricingInMap(table map[string]ModelPricing, model string) (ModelPricing, bool) {
	if p, ok := table[model]; ok {
		return p, true
	}
	bestLen := 0
	var best ModelPricing
	for prefix, p := range table {
		if strings.HasPrefix(model, prefix) && len(prefix) > bestLen {
			bestLen = len(prefix)
			best = p
		}
	}
	if bestLen > 0 {
		return best, true
	}
	return ModelPricing{}, false
}

// LookupPricing returns the effective ModelPricing for model, applying
// AI_PRICING_OVERRIDES JSON if configured and falling back to prefix match.
func LookupPricing(model string) (ModelPricing, bool) {
	norm := strings.ToLower(strings.TrimSpace(model))
	if norm == "" {
		return ModelPricing{}, false
	}
	if overrides := getPricingOverrides(); len(overrides) > 0 {
		if p, ok := lookupPricingInMap(overrides, norm); ok {
			return p, true
		}
	}
	return lookupPricingInMap(defaultPricingTable, norm)
}

// CalculateCostMicros computes exact rounded micro-USD cost for a UsageEvent.
func CalculateCostMicros(model string, u UsageEvent) int64 {
	p, ok := LookupPricing(model)
	if !ok {
		return 0
	}

	billablePromptText := u.PromptTextTokens
	cached := u.CachedTokens
	if cached < 0 {
		cached = 0
	}
	if billablePromptText > 0 && cached > 0 {
		if cached >= billablePromptText {
			cached = billablePromptText
			billablePromptText = 0
		} else {
			billablePromptText -= cached
		}
	}

	thoughtRate := p.ThoughtPer1M
	if thoughtRate == 0 {
		thoughtRate = p.OutputTextPer1M
	}
	promptImgRate := p.PromptImagePer1M
	if promptImgRate == 0 {
		promptImgRate = p.PromptTextPer1M
	}

	// Each $1.00 per 1M tokens equals 1.0 micro-USD per single token.
	micros := float64(billablePromptText)*p.PromptTextPer1M +
		float64(u.PromptImageTokens)*promptImgRate +
		float64(cached)*p.CachedPer1M +
		float64(u.OutputTextTokens)*p.OutputTextPer1M +
		float64(u.ThoughtTokens)*thoughtRate

	if u.OutputImageTokens > 0 {
		micros += float64(u.OutputImageTokens) * p.OutputImagePer1M
	} else if u.ImagesGenerated > 0 && p.FallbackPerImageMicros > 0 {
		micros += float64(u.ImagesGenerated * int(p.FallbackPerImageMicros))
	}

	if micros <= 0 {
		return 0
	}
	return int64(math.Round(micros))
}
