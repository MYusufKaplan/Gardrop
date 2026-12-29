package ai

import "testing"

func TestCalculateCostMicros(t *testing.T) {
	// gemini-3.5-flash-lite: text $0.30/1M, cached $0.03/1M, output $2.50/1M, thought $2.50/1M
	got := CalculateCostMicros("gemini-3.5-flash-lite", UsageEvent{
		PromptTextTokens: 10000, // 2000 cached + 8000 uncached
		CachedTokens:     2000,
		OutputTextTokens: 1000,
		ThoughtTokens:    500,
	})
	// 8000*0.30 + 2000*0.03 + 1000*2.50 + 500*2.50 = 2400 + 60 + 2500 + 1250 = 6210
	if got != 6210 {
		t.Fatalf("expected 6210 micros, got %d", got)
	}

	// gemini-3.1-flash-lite-image with modality image output tokens
	liteImg := CalculateCostMicros("gemini-3.1-flash-lite-image", UsageEvent{
		PromptImageTokens: 1120,
		OutputImageTokens: 1120,
		ImagesGenerated:   1,
	})
	// 1120*0.25 + 1120*30.00 = 280 + 33600 = 33880 (~$0.034)
	if liteImg != 33880 {
		t.Fatalf("expected 33880 micros, got %d", liteImg)
	}

	// Fallback per-image cost when output image tokens are omitted
	liteFallback := CalculateCostMicros("gemini-3.1-flash-lite-image", UsageEvent{
		ImagesGenerated: 2,
	})
	if liteFallback != 68000 {
		t.Fatalf("expected 68000 fallback micros, got %d", liteFallback)
	}

	// gemini-3.1-flash-image 1K output ≈ $0.067
	mannequin := CalculateCostMicros("gemini-3.1-flash-image", UsageEvent{
		OutputImageTokens: 1120,
		ImagesGenerated:   1,
	})
	if mannequin != 67200 {
		t.Fatalf("expected 67200 micros, got %d", mannequin)
	}

	// Prefix match (-001)
	prefixed := CalculateCostMicros("gemini-3.5-flash-lite-001", UsageEvent{
		PromptTextTokens: 1000,
	})
	if prefixed != 300 {
		t.Fatalf("expected 300 micros for prefixed model, got %d", prefixed)
	}
}

func TestPricingOverridesEnv(t *testing.T) {
	t.Setenv("AI_PRICING_OVERRIDES", `{"custom-model":{"promptTextPer1M":2.0,"outputTextPer1M":4.0}}`)
	got := CalculateCostMicros("custom-model", UsageEvent{
		PromptTextTokens: 1000,
		OutputTextTokens: 500,
	})
	if got != 4000 {
		t.Fatalf("expected 4000 micros from override, got %d", got)
	}
}
