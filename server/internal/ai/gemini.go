package ai

import (
	"bytes"
	"context"
	"encoding/base64"
	"encoding/json"
	"fmt"
	"io"
	"log/slog"
	"net/http"
	"os"
	"strings"
	"sync"
	"time"
)

const (
	defaultGeminiModel          = "gemini-3.5-flash-lite"
	defaultGeminiImageModel     = "gemini-3.1-flash-lite-image"
	defaultGeminiMannequinModel = "gemini-3.1-flash-image"
	geminiCallTimeout           = 25 * time.Second
	geminiImageTimeout          = 45 * time.Second
	geminiMannequinTimeout      = 60 * time.Second
	geminiMaxAttempts           = 3
)

// ImageInput represents a labeled reference image passed to Gemini.
type ImageInput struct {
	Bytes    []byte
	MimeType string
	Label    string
}

// GeminiClient calls Vertex AI (when VERTEX_PROJECT is set) or the Gemini API
// directly with an API key (local dev fallback), with zero extra deps.
type GeminiClient struct {
	apiKey         string
	model          string
	imageModel     string
	mannequinModel string
	vertexProject  string
	vertexLocation string
	httpClient     *http.Client

	tokenMu     sync.Mutex
	cachedToken string
	tokenExpiry time.Time

	usageRecorderMu sync.RWMutex
	usageRecorder   func(UsageEvent)
}

// SetUsageRecorder registers an optional callback invoked after every Gemini call.
func (c *GeminiClient) SetUsageRecorder(fn func(UsageEvent)) {
	c.usageRecorderMu.Lock()
	c.usageRecorder = fn
	c.usageRecorderMu.Unlock()
}

func (c *GeminiClient) resolveFeatureLabel(ctx context.Context, explicit string) string {
	f := strings.TrimSpace(explicit)
	if f == "" || f == "text_json" || f == "vision_json" {
		if ctxFeat := FeatureFromContext(ctx); ctxFeat != "" {
			return ctxFeat
		}
	}
	if f == "" {
		return "text_json"
	}
	return f
}

func (c *GeminiClient) recordUsage(
	ctx context.Context,
	feature, model, status string,
	attempts int,
	latency time.Duration,
	meta *usageMetadata,
	imagesGenerated int,
) {
	c.usageRecorderMu.RLock()
	fn := c.usageRecorder
	c.usageRecorderMu.RUnlock()
	if fn == nil {
		return
	}
	if attempts < 1 {
		attempts = 1
	}
	ev := UsageEvent{
		Owner:           OwnerFromContext(ctx),
		Feature:         feature,
		Model:           model,
		Status:          status,
		Attempts:        attempts,
		ImagesGenerated: imagesGenerated,
		PricingVersion:  PricingVersion,
		LatencyMs:       latency.Milliseconds(),
		CreatedAt:       time.Now().UTC(),
	}
	if ev.Owner == "" {
		ev.Owner = "unknown"
	}
	if meta != nil {
		var promptImg, outImg int
		for _, d := range meta.PromptTokensDetails {
			if strings.EqualFold(d.Modality, "IMAGE") {
				promptImg += d.TokenCount
			}
		}
		for _, d := range meta.CandidatesTokensDetails {
			if strings.EqualFold(d.Modality, "IMAGE") {
				outImg += d.TokenCount
			}
		}
		promptText := meta.PromptTokenCount - promptImg
		if promptText < 0 {
			promptText = 0
		}
		outText := meta.CandidatesTokenCount - outImg
		if outText < 0 {
			outText = 0
		}
		ev.PromptImageTokens = promptImg
		ev.PromptTextTokens = promptText
		ev.OutputImageTokens = outImg
		ev.OutputTextTokens = outText
		ev.ThoughtTokens = meta.ThoughtsTokenCount
		ev.CachedTokens = meta.CachedContentTokenCount
	}
	ev.CostMicrosUSD = CalculateCostMicros(model, ev)
	fn(ev)
}

func NewGeminiClient() *GeminiClient {
	apiKey := strings.TrimSpace(os.Getenv("GEMINI_API_KEY"))
	model := strings.TrimSpace(os.Getenv("GEMINI_MODEL"))
	if model == "" {
		model = defaultGeminiModel
	}
	imageModel := strings.TrimSpace(os.Getenv("GEMINI_IMAGE_MODEL"))
	if imageModel == "" {
		imageModel = defaultGeminiImageModel
	}
	mannequinModel := strings.TrimSpace(os.Getenv("GEMINI_MANNEQUIN_MODEL"))
	if mannequinModel == "" {
		mannequinModel = defaultGeminiMannequinModel
	}
	vertexProject := strings.TrimSpace(os.Getenv("VERTEX_PROJECT"))
	vertexLocation := strings.TrimSpace(os.Getenv("VERTEX_LOCATION"))
	if vertexLocation == "" {
		vertexLocation = "global"
	}
	return &GeminiClient{
		apiKey:         apiKey,
		model:          model,
		imageModel:     imageModel,
		mannequinModel: mannequinModel,
		vertexProject:  vertexProject,
		vertexLocation: vertexLocation,
		httpClient:     &http.Client{},
	}
}

func (c *GeminiClient) Available() bool {
	return c != nil && (c.vertexProject != "" || c.apiKey != "")
}

func (c *GeminiClient) getAccessToken(ctx context.Context) (string, error) {
	c.tokenMu.Lock()
	defer c.tokenMu.Unlock()

	if c.cachedToken != "" && time.Now().Before(c.tokenExpiry) {
		return c.cachedToken, nil
	}

	reqCtx, cancel := context.WithTimeout(ctx, 5*time.Second)
	defer cancel()

	req, err := http.NewRequestWithContext(
		reqCtx,
		http.MethodGet,
		"http://metadata.google.internal/computeMetadata/v1/instance/service-accounts/default/token",
		nil,
	)
	if err != nil {
		return "", err
	}
	req.Header.Set("Metadata-Flavor", "Google")

	resp, err := (&http.Client{Timeout: 5 * time.Second}).Do(req)
	if err != nil {
		return "", fmt.Errorf("fetch metadata token: %w", err)
	}
	defer resp.Body.Close()

	body, err := io.ReadAll(io.LimitReader(resp.Body, 1<<20))
	if err != nil {
		return "", fmt.Errorf("read metadata token: %w", err)
	}
	if resp.StatusCode != 200 {
		return "", fmt.Errorf("metadata token HTTP %d: %s", resp.StatusCode, string(body))
	}

	var parsed struct {
		AccessToken string `json:"access_token"`
		ExpiresIn   int    `json:"expires_in"`
	}
	if err := json.Unmarshal(body, &parsed); err != nil {
		return "", fmt.Errorf("decode metadata token: %w", err)
	}
	if parsed.AccessToken == "" {
		return "", fmt.Errorf("empty metadata access token")
	}

	ttl := parsed.ExpiresIn - 60
	if ttl < 30 {
		ttl = 30
	}
	c.cachedToken = parsed.AccessToken
	c.tokenExpiry = time.Now().Add(time.Duration(ttl) * time.Second)
	return c.cachedToken, nil
}

func (c *GeminiClient) endpointAndAuth(ctx context.Context, model string) (string, string, error) {
	if c.vertexProject != "" {
		loc := c.vertexLocation
		if loc == "" {
			loc = "global"
		}
		var url string
		if loc == "global" {
			url = fmt.Sprintf(
				"https://aiplatform.googleapis.com/v1/projects/%s/locations/global/publishers/google/models/%s:generateContent",
				c.vertexProject, model,
			)
		} else {
			url = fmt.Sprintf(
				"https://%s-aiplatform.googleapis.com/v1/projects/%s/locations/%s/publishers/google/models/%s:generateContent",
				loc, c.vertexProject, loc, model,
			)
		}
		tok, err := c.getAccessToken(ctx)
		if err != nil {
			return "", "", err
		}
		return url, tok, nil
	}
	url := fmt.Sprintf(
		"https://generativelanguage.googleapis.com/v1beta/models/%s:generateContent?key=%s",
		model, c.apiKey,
	)
	return url, "", nil
}

func (c *GeminiClient) Model() string {
	if c == nil || c.model == "" {
		return defaultGeminiModel
	}
	return c.model
}

type geminiPart struct {
	Text       string            `json:"text,omitempty"`
	Thought    bool              `json:"thought,omitempty"`
	InlineData *geminiInlineData `json:"inlineData,omitempty"`
}

type geminiInlineData struct {
	MimeType string `json:"mimeType"`
	Data     string `json:"data"`
}

type geminiContent struct {
	Role  string       `json:"role,omitempty"`
	Parts []geminiPart `json:"parts"`
}

type geminiRequest struct {
	SystemInstruction *geminiContent         `json:"systemInstruction,omitempty"`
	Contents          []geminiContent        `json:"contents"`
	GenerationConfig  geminiGenerationConfig `json:"generationConfig"`
	Labels            map[string]string      `json:"labels,omitempty"`
}

func (c *GeminiClient) billingLabels(feature string) map[string]string {
	if c.vertexProject == "" {
		return nil
	}
	return map[string]string{
		"app":     "ruella",
		"feature": feature,
	}
}

type geminiImageConfig struct {
	AspectRatio string `json:"aspectRatio,omitempty"`
	ImageSize   string `json:"imageSize,omitempty"`
}

// ImageConfig specifies optional aspect ratio and resolution for image generation calls.
type ImageConfig struct {
	AspectRatio string
	ImageSize   string
}

type geminiThinkingConfig struct {
	ThinkingLevel string `json:"thinkingLevel,omitempty"`
}

type geminiGenerationConfig struct {
	Temperature        float64               `json:"temperature"`
	ResponseMIMEType   string                `json:"responseMimeType,omitempty"`
	ResponseModalities []string              `json:"responseModalities,omitempty"`
	ThinkingConfig     *geminiThinkingConfig `json:"thinkingConfig,omitempty"`
	ImageConfig        *geminiImageConfig    `json:"imageConfig,omitempty"`
}

// CallOptions configures optional Gemini request parameters.
type CallOptions struct {
	Temperature   float64
	ThinkingLevel string        // "", "MINIMAL", "LOW", "MEDIUM", "HIGH"
	FeatureLabel  string        // defaults to "text_json"
	Timeout       time.Duration // defaults to geminiCallTimeout
}

type modalityTokenCount struct {
	Modality   string `json:"modality"`
	TokenCount int    `json:"tokenCount"`
}

type usageMetadata struct {
	PromptTokenCount        int                  `json:"promptTokenCount"`
	CandidatesTokenCount    int                  `json:"candidatesTokenCount"`
	TotalTokenCount         int                  `json:"totalTokenCount"`
	ThoughtsTokenCount      int                  `json:"thoughtsTokenCount"`
	CachedContentTokenCount int                  `json:"cachedContentTokenCount"`
	PromptTokensDetails     []modalityTokenCount `json:"promptTokensDetails"`
	CandidatesTokensDetails []modalityTokenCount `json:"candidatesTokensDetails"`
}

type geminiResponse struct {
	Candidates []struct {
		Content struct {
			Parts []geminiPart `json:"parts"`
		} `json:"content"`
	} `json:"candidates"`
	UsageMetadata *usageMetadata `json:"usageMetadata"`
	Error         *struct {
		Code    int    `json:"code"`
		Message string `json:"message"`
	} `json:"error"`
}

func (c *GeminiClient) GenerateJSON(ctx context.Context, systemPrompt, userPrompt string, temperature float64) (string, error) {
	return c.call(ctx, systemPrompt, []geminiPart{{Text: userPrompt}}, temperature)
}

func (c *GeminiClient) GenerateJSONWithImage(
	ctx context.Context,
	systemPrompt, userPrompt string,
	imageBytes []byte,
	mimeType string,
	temperature float64,
) (string, error) {
	return c.GenerateJSONWithImageWithOptions(ctx, systemPrompt, userPrompt, imageBytes, mimeType, CallOptions{
		Temperature:  temperature,
		FeatureLabel: "text_json",
	})
}

func (c *GeminiClient) GenerateJSONWithImageWithOptions(
	ctx context.Context,
	systemPrompt, userPrompt string,
	imageBytes []byte,
	mimeType string,
	opts CallOptions,
) (string, error) {
	if mimeType == "" {
		mimeType = "image/jpeg"
	}
	parts := []geminiPart{
		{
			InlineData: &geminiInlineData{
				MimeType: mimeType,
				Data:     base64.StdEncoding.EncodeToString(imageBytes),
			},
		},
		{Text: userPrompt},
	}
	return c.callWithOptions(ctx, systemPrompt, parts, opts)
}

func (c *GeminiClient) call(ctx context.Context, systemPrompt string, parts []geminiPart, temperature float64) (string, error) {
	return c.callWithOptions(ctx, systemPrompt, parts, CallOptions{
		Temperature:  temperature,
		FeatureLabel: "text_json",
	})
}

func (c *GeminiClient) callWithOptions(ctx context.Context, systemPrompt string, parts []geminiPart, opts CallOptions) (string, error) {
	if !c.Available() {
		return "", fmt.Errorf("gemini API key not configured")
	}

	featureLabel := c.resolveFeatureLabel(ctx, opts.FeatureLabel)
	callTimeout := opts.Timeout
	if callTimeout <= 0 {
		callTimeout = geminiCallTimeout
	}

	genCfg := geminiGenerationConfig{
		Temperature:      opts.Temperature,
		ResponseMIMEType: "application/json",
	}
	if level := strings.TrimSpace(opts.ThinkingLevel); level != "" {
		genCfg.ThinkingConfig = &geminiThinkingConfig{ThinkingLevel: level}
	}

	reqBody := geminiRequest{
		Contents: []geminiContent{
			{Role: "user", Parts: parts},
		},
		GenerationConfig: genCfg,
		Labels:           c.billingLabels(featureLabel),
	}
	if strings.TrimSpace(systemPrompt) != "" {
		reqBody.SystemInstruction = &geminiContent{
			Parts: []geminiPart{{Text: systemPrompt}},
		}
	}

	payload, err := json.Marshal(reqBody)
	if err != nil {
		return "", fmt.Errorf("marshal gemini request: %w", err)
	}

	url, bearer, err := c.endpointAndAuth(ctx, c.model)
	if err != nil {
		return "", err
	}

	backoff := 300 * time.Millisecond
	var lastErr error
	var lastElapsed time.Duration
	attemptsMade := 0

	for attempt := 1; attempt <= geminiMaxAttempts; attempt++ {
		attemptsMade = attempt
		callCtx, cancel := context.WithTimeout(ctx, callTimeout)
		start := time.Now()

		req, err := http.NewRequestWithContext(callCtx, http.MethodPost, url, bytes.NewReader(payload))
		if err != nil {
			cancel()
			c.recordUsage(ctx, featureLabel, c.model, "error", attemptsMade, time.Since(start), nil, 0)
			return "", err
		}
		req.Header.Set("Content-Type", "application/json")
		if bearer != "" {
			req.Header.Set("Authorization", "Bearer "+bearer)
		}

		resp, err := c.httpClient.Do(req)
		if err != nil {
			lastElapsed = time.Since(start)
			cancel()
			lastErr = err
			if attempt < geminiMaxAttempts {
				time.Sleep(backoff)
				backoff *= 2
				continue
			}
			break
		}

		body, readErr := io.ReadAll(io.LimitReader(resp.Body, 2<<20))
		resp.Body.Close()
		elapsed := time.Since(start)
		lastElapsed = elapsed
		cancel()

		if readErr != nil {
			lastErr = readErr
			continue
		}

		if resp.StatusCode == 429 || resp.StatusCode >= 500 {
			lastErr = fmt.Errorf("gemini HTTP %d: %s", resp.StatusCode, string(body))
			if attempt < geminiMaxAttempts {
				time.Sleep(backoff)
				backoff *= 2
				continue
			}
			break
		}

		if resp.StatusCode != 200 {
			c.recordUsage(ctx, featureLabel, c.model, "error", attemptsMade, elapsed, nil, 0)
			return "", fmt.Errorf("gemini HTTP %d: %s", resp.StatusCode, string(body))
		}

		var parsed geminiResponse
		if err := json.Unmarshal(body, &parsed); err != nil {
			c.recordUsage(ctx, featureLabel, c.model, "error", attemptsMade, elapsed, nil, 0)
			return "", fmt.Errorf("decode gemini response: %w", err)
		}
		if parsed.Error != nil {
			c.recordUsage(ctx, featureLabel, c.model, "error", attemptsMade, elapsed, parsed.UsageMetadata, 0)
			return "", fmt.Errorf("gemini error %d: %s", parsed.Error.Code, parsed.Error.Message)
		}

		c.recordUsage(ctx, featureLabel, c.model, "ok", attemptsMade, elapsed, parsed.UsageMetadata, 0)
		if parsed.UsageMetadata != nil {
			slog.Info("gemini.call",
				"model", c.model,
				"feature", featureLabel,
				"owner", OwnerFromContext(ctx),
				"latency_ms", elapsed.Milliseconds(),
				"prompt_tokens", parsed.UsageMetadata.PromptTokenCount,
				"candidate_tokens", parsed.UsageMetadata.CandidatesTokenCount,
				"thought_tokens", parsed.UsageMetadata.ThoughtsTokenCount,
				"total_tokens", parsed.UsageMetadata.TotalTokenCount,
			)
		}

		for _, cand := range parsed.Candidates {
			for _, p := range cand.Content.Parts {
				if p.Thought || strings.TrimSpace(p.Text) == "" {
					continue
				}
				return stripJSONFences(p.Text), nil
			}
		}
		return "", fmt.Errorf("empty gemini response")
	}

	c.recordUsage(ctx, featureLabel, c.model, "error", attemptsMade, lastElapsed, nil, 0)
	return "", lastErr
}

func (c *GeminiClient) GenerateImageEdit(
	ctx context.Context,
	prompt string,
	imageBytes []byte,
	mimeType string,
) ([]byte, string, error) {
	return c.GenerateImageEditWithLabel(ctx, prompt, imageBytes, mimeType, "touch_up")
}

func (c *GeminiClient) GenerateImageEditWithLabel(
	ctx context.Context,
	prompt string,
	imageBytes []byte,
	mimeType string,
	featureLabel string,
) ([]byte, string, error) {
	if !c.Available() {
		return nil, "", fmt.Errorf("gemini API key not configured")
	}
	if mimeType == "" {
		mimeType = "image/jpeg"
	}
	model := c.imageModel
	if model == "" {
		model = defaultGeminiImageModel
	}
	label := strings.TrimSpace(featureLabel)
	if label == "" {
		label = "touch_up"
	}

	reqBody := geminiRequest{
		Contents: []geminiContent{
			{
				Role: "user",
				Parts: []geminiPart{
					{
						InlineData: &geminiInlineData{
							MimeType: mimeType,
							Data:     base64.StdEncoding.EncodeToString(imageBytes),
						},
					},
					{Text: prompt},
				},
			},
		},
		GenerationConfig: geminiGenerationConfig{
			Temperature:        0.2,
			ResponseModalities: []string{"IMAGE"},
		},
		Labels: c.billingLabels(label),
	}

	payload, err := json.Marshal(reqBody)
	if err != nil {
		return nil, "", fmt.Errorf("marshal gemini image request: %w", err)
	}

	url, bearer, err := c.endpointAndAuth(ctx, model)
	if err != nil {
		return nil, "", err
	}

	imgClient := &http.Client{Timeout: geminiImageTimeout}
	callCtx, cancel := context.WithTimeout(ctx, geminiImageTimeout)
	defer cancel()

	start := time.Now()
	req, err := http.NewRequestWithContext(callCtx, http.MethodPost, url, bytes.NewReader(payload))
	if err != nil {
		return nil, "", err
	}
	req.Header.Set("Content-Type", "application/json")
	if bearer != "" {
		req.Header.Set("Authorization", "Bearer "+bearer)
	}

	resp, err := imgClient.Do(req)
	if err != nil {
		c.recordUsage(ctx, label, model, "error", 1, time.Since(start), nil, 0)
		return nil, "", err
	}
	defer resp.Body.Close()

	body, err := io.ReadAll(io.LimitReader(resp.Body, 20<<20))
	if err != nil {
		c.recordUsage(ctx, label, model, "error", 1, time.Since(start), nil, 0)
		return nil, "", err
	}
	if resp.StatusCode != 200 {
		c.recordUsage(ctx, label, model, "error", 1, time.Since(start), nil, 0)
		return nil, "", fmt.Errorf("gemini image HTTP %d: %s", resp.StatusCode, string(body))
	}

	var parsed geminiResponse
	if err := json.Unmarshal(body, &parsed); err != nil {
		c.recordUsage(ctx, label, model, "error", 1, time.Since(start), nil, 0)
		return nil, "", fmt.Errorf("decode gemini image response: %w", err)
	}
	if parsed.Error != nil {
		c.recordUsage(ctx, label, model, "error", 1, time.Since(start), parsed.UsageMetadata, 0)
		return nil, "", fmt.Errorf("gemini image error %d: %s", parsed.Error.Code, parsed.Error.Message)
	}

	elapsed := time.Since(start)
	if parsed.UsageMetadata != nil {
		slog.Info("gemini.image_edit",
			"model", model,
			"feature", label,
			"owner", OwnerFromContext(ctx),
			"latency_ms", elapsed.Milliseconds(),
			"prompt_tokens", parsed.UsageMetadata.PromptTokenCount,
			"candidate_tokens", parsed.UsageMetadata.CandidatesTokenCount,
			"total_tokens", parsed.UsageMetadata.TotalTokenCount,
		)
	}

	for _, cand := range parsed.Candidates {
		for _, p := range cand.Content.Parts {
			if p.InlineData != nil && p.InlineData.Data != "" {
				decoded, err := base64.StdEncoding.DecodeString(p.InlineData.Data)
				if err != nil {
					c.recordUsage(ctx, label, model, "error", 1, elapsed, parsed.UsageMetadata, 0)
					return nil, "", fmt.Errorf("decode output image: %w", err)
				}
				outMime := p.InlineData.MimeType
				if outMime == "" {
					outMime = "image/jpeg"
				}
				c.recordUsage(ctx, label, model, "ok", 1, elapsed, parsed.UsageMetadata, 1)
				return decoded, outMime, nil
			}
		}
	}
	c.recordUsage(ctx, label, model, "error", 1, elapsed, parsed.UsageMetadata, 0)
	return nil, "", fmt.Errorf("empty gemini image response")
}

func (c *GeminiClient) GenerateMannequinImage(
	ctx context.Context,
	prompt string,
	images []ImageInput,
) ([]byte, string, error) {
	return c.GenerateMannequinImageWithLabel(ctx, prompt, images, "mannequin")
}

func (c *GeminiClient) GenerateMannequinImageWithLabel(
	ctx context.Context,
	prompt string,
	images []ImageInput,
	featureLabel string,
) ([]byte, string, error) {
	return c.GenerateMannequinImageWithConfig(ctx, prompt, images, featureLabel, nil)
}

func (c *GeminiClient) GenerateMannequinImageWithConfig(
	ctx context.Context,
	prompt string,
	images []ImageInput,
	featureLabel string,
	imgCfg *ImageConfig,
) ([]byte, string, error) {
	if !c.Available() {
		return nil, "", fmt.Errorf("gemini API key not configured")
	}
	if len(images) == 0 {
		return nil, "", fmt.Errorf("at least one reference image is required")
	}
	model := c.mannequinModel
	if model == "" {
		model = defaultGeminiMannequinModel
	}
	label := strings.TrimSpace(featureLabel)
	if label == "" {
		label = "mannequin"
	}

	parts := make([]geminiPart, 0, len(images)*2+1)
	for _, img := range images {
		mimeType := img.MimeType
		if mimeType == "" {
			mimeType = "image/jpeg"
		}
		if strings.TrimSpace(img.Label) != "" {
			parts = append(parts, geminiPart{Text: "Reference item: " + img.Label})
		}
		parts = append(parts, geminiPart{
			InlineData: &geminiInlineData{
				MimeType: mimeType,
				Data:     base64.StdEncoding.EncodeToString(img.Bytes),
			},
		})
	}
	parts = append(parts, geminiPart{Text: prompt})

	genCfg := geminiGenerationConfig{
		Temperature:        0.25,
		ResponseModalities: []string{"IMAGE"},
	}
	if imgCfg != nil && (strings.TrimSpace(imgCfg.AspectRatio) != "" || strings.TrimSpace(imgCfg.ImageSize) != "") {
		genCfg.ImageConfig = &geminiImageConfig{
			AspectRatio: strings.TrimSpace(imgCfg.AspectRatio),
			ImageSize:   strings.TrimSpace(imgCfg.ImageSize),
		}
	}

	reqBody := geminiRequest{
		Contents: []geminiContent{
			{
				Role:  "user",
				Parts: parts,
			},
		},
		GenerationConfig: genCfg,
		Labels:           c.billingLabels(label),
	}

	payload, err := json.Marshal(reqBody)
	if err != nil {
		return nil, "", fmt.Errorf("marshal gemini mannequin request: %w", err)
	}

	url, bearer, err := c.endpointAndAuth(ctx, model)
	if err != nil {
		return nil, "", err
	}

	imgClient := &http.Client{Timeout: geminiMannequinTimeout}
	callCtx, cancel := context.WithTimeout(ctx, geminiMannequinTimeout)
	defer cancel()

	start := time.Now()
	req, err := http.NewRequestWithContext(callCtx, http.MethodPost, url, bytes.NewReader(payload))
	if err != nil {
		return nil, "", err
	}
	req.Header.Set("Content-Type", "application/json")
	if bearer != "" {
		req.Header.Set("Authorization", "Bearer "+bearer)
	}

	resp, err := imgClient.Do(req)
	if err != nil {
		c.recordUsage(ctx, label, model, "error", 1, time.Since(start), nil, 0)
		return nil, "", err
	}
	defer resp.Body.Close()

	body, err := io.ReadAll(io.LimitReader(resp.Body, 20<<20))
	if err != nil {
		c.recordUsage(ctx, label, model, "error", 1, time.Since(start), nil, 0)
		return nil, "", err
	}
	if resp.StatusCode != 200 {
		c.recordUsage(ctx, label, model, "error", 1, time.Since(start), nil, 0)
		return nil, "", fmt.Errorf("gemini mannequin HTTP %d: %s", resp.StatusCode, string(body))
	}

	var parsed geminiResponse
	if err := json.Unmarshal(body, &parsed); err != nil {
		c.recordUsage(ctx, label, model, "error", 1, time.Since(start), nil, 0)
		return nil, "", fmt.Errorf("decode gemini mannequin response: %w", err)
	}
	if parsed.Error != nil {
		c.recordUsage(ctx, label, model, "error", 1, time.Since(start), parsed.UsageMetadata, 0)
		return nil, "", fmt.Errorf("gemini mannequin error %d: %s", parsed.Error.Code, parsed.Error.Message)
	}

	elapsed := time.Since(start)
	if parsed.UsageMetadata != nil {
		slog.Info("gemini.mannequin",
			"model", model,
			"feature", label,
			"owner", OwnerFromContext(ctx),
			"latency_ms", elapsed.Milliseconds(),
			"prompt_tokens", parsed.UsageMetadata.PromptTokenCount,
			"candidate_tokens", parsed.UsageMetadata.CandidatesTokenCount,
			"total_tokens", parsed.UsageMetadata.TotalTokenCount,
		)
	}

	for _, cand := range parsed.Candidates {
		for _, p := range cand.Content.Parts {
			if p.InlineData != nil && p.InlineData.Data != "" {
				decoded, err := base64.StdEncoding.DecodeString(p.InlineData.Data)
				if err != nil {
					c.recordUsage(ctx, label, model, "error", 1, elapsed, parsed.UsageMetadata, 0)
					return nil, "", fmt.Errorf("decode mannequin image: %w", err)
				}
				outMime := p.InlineData.MimeType
				if outMime == "" {
					outMime = "image/jpeg"
				}
				c.recordUsage(ctx, label, model, "ok", 1, elapsed, parsed.UsageMetadata, 1)
				return decoded, outMime, nil
			}
		}
	}
	c.recordUsage(ctx, label, model, "error", 1, elapsed, parsed.UsageMetadata, 0)
	return nil, "", fmt.Errorf("empty gemini mannequin response")
}

func stripJSONFences(s string) string {
	trimmed := strings.TrimSpace(s)
	if strings.HasPrefix(trimmed, "```") {
		lines := strings.Split(trimmed, "\n")
		if len(lines) >= 3 {
			lines = lines[1:]
			if strings.HasPrefix(strings.TrimSpace(lines[len(lines)-1]), "```") {
				lines = lines[:len(lines)-1]
			}
			trimmed = strings.Join(lines, "\n")
		}
	}
	return strings.TrimSpace(trimmed)
}
