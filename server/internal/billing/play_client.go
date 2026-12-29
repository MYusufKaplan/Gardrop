package billing

import (
	"bytes"
	"context"
	"crypto"
	"crypto/rand"
	"crypto/rsa"
	"crypto/sha256"
	"crypto/x509"
	"encoding/base64"
	"encoding/json"
	"encoding/pem"
	"errors"
	"fmt"
	"io"
	"net/http"
	"net/url"
	"os"
	"strings"
	"sync"
	"time"
)

const (
	defaultPlayPackageName = "app.ruella.mobile"
	playAPIDefaultBaseURL  = "https://androidpublisher.googleapis.com"
	playOAuthTokenURL      = "https://oauth2.googleapis.com/token"
	playPublisherScope     = "https://www.googleapis.com/auth/androidpublisher"
	metadataTokenURL       = "http://metadata.google.internal/computeMetadata/v1/instance/service-accounts/default/token"
)

var (
	// ErrStoreTokenInvalid indicates the store rejected the purchase token/tx ID (400/404/410).
	ErrStoreTokenInvalid = errors.New("store does not recognize this purchase")
	// ErrStoreUnavailable indicates a transient outage or auth failure talking to the store.
	ErrStoreUnavailable = errors.New("store API temporarily unavailable")
	// ErrStoreNotConfigured indicates store credentials are not configured on this server.
	ErrStoreNotConfigured = errors.New("store billing client is not configured")
)

// PlaySubscriptionInfo is normalized state from Google Play purchases.subscriptionsv2.get.
type PlaySubscriptionInfo struct {
	State               string // pending|active|grace|canceled|on_hold|expired
	ProductID           string // canonical ID (colon suffix stripped)
	BasePlanID          string
	AutoRenewing        bool
	PeriodStart         *time.Time
	ExpiresAt           *time.Time
	AccountID           string
	LinkedPurchaseToken string
	Acknowledged        bool
	TestPurchase        bool
	OrderID             string
}

// PlayOneTimeInfo is normalized state from Google Play productsv2 or legacy products.get.
type PlayOneTimeInfo struct {
	PurchaseState string // purchased|pending|canceled
	ProductID     string // canonical ID
	OrderID       string
	AccountID     string
	Consumed      bool
	Acknowledged  bool
	TestPurchase  bool
}

// PlayClient wraps the subset of Google Play Developer API v3 used by Ruella.
type PlayClient interface {
	PackageName() string
	GetSubscription(ctx context.Context, token string) (*PlaySubscriptionInfo, error)
	AcknowledgeSubscription(ctx context.Context, productID, token string) error
	StopSubscriptionRenewal(ctx context.Context, token string) error
	GetOneTimeProduct(ctx context.Context, productID, token string) (*PlayOneTimeInfo, error)
	ConsumeProduct(ctx context.Context, productID, token string) error
}

type serviceAccountCreds struct {
	ClientEmail string `json:"client_email"`
	PrivateKey  string `json:"private_key"`
}

type httpPlayClient struct {
	packageName string
	baseURL     string
	noAuth      bool
	sa          *serviceAccountCreds
	saKey       *rsa.PrivateKey
	httpClient  *http.Client

	tokMu      sync.Mutex
	cachedTok  string
	tokExpires time.Time
}

// NewPlayClientFromEnv returns a Google Play client if configured via PLAY_API_BASE_URL,
// PLAY_SERVICE_ACCOUNT_JSON_B64 / PLAY_SERVICE_ACCOUNT_FILE, or Cloud Run metadata (K_SERVICE).
// Returns nil in offline local dev/test environments.
func NewPlayClientFromEnv() PlayClient {
	pkg := strings.TrimSpace(os.Getenv("PLAY_PACKAGE_NAME"))
	if pkg == "" {
		pkg = defaultPlayPackageName
	}
	baseURL := strings.TrimRight(strings.TrimSpace(os.Getenv("PLAY_API_BASE_URL")), "/")
	if baseURL != "" {
		return &httpPlayClient{
			packageName: pkg,
			baseURL:     baseURL,
			noAuth:      true,
			httpClient:  &http.Client{Timeout: 20 * time.Second},
		}
	}

	var rawSA []byte
	if b64 := strings.TrimSpace(os.Getenv("PLAY_SERVICE_ACCOUNT_JSON_B64")); b64 != "" {
		if decoded, err := base64.StdEncoding.DecodeString(b64); err == nil {
			rawSA = decoded
		}
	} else if path := strings.TrimSpace(os.Getenv("PLAY_SERVICE_ACCOUNT_FILE")); path != "" {
		if data, err := os.ReadFile(path); err == nil {
			rawSA = data
		}
	}

	if len(rawSA) > 0 {
		c, err := newPlayClientWithServiceAccount(pkg, playAPIDefaultBaseURL, rawSA, nil)
		if err == nil {
			return c
		}
	}

	// On Cloud Run, authenticate using the attached service account metadata token.
	if strings.TrimSpace(os.Getenv("K_SERVICE")) != "" {
		return &httpPlayClient{
			packageName: pkg,
			baseURL:     playAPIDefaultBaseURL,
			httpClient:  &http.Client{Timeout: 20 * time.Second},
		}
	}
	return nil
}

// NewPlayClientForBaseURL creates an unauthenticated PlayClient targeting a test/fake server.
func NewPlayClientForBaseURL(packageName, baseURL string, hc *http.Client) PlayClient {
	if packageName == "" {
		packageName = defaultPlayPackageName
	}
	if hc == nil {
		hc = &http.Client{Timeout: 10 * time.Second}
	}
	return &httpPlayClient{
		packageName: packageName,
		baseURL:     strings.TrimRight(baseURL, "/"),
		noAuth:      true,
		httpClient:  hc,
	}
}

func newPlayClientWithServiceAccount(pkg, baseURL string, rawSA []byte, hc *http.Client) (PlayClient, error) {
	var sa serviceAccountCreds
	if err := json.Unmarshal(rawSA, &sa); err != nil {
		return nil, fmt.Errorf("parse play service account json: %w", err)
	}
	if strings.TrimSpace(sa.ClientEmail) == "" || strings.TrimSpace(sa.PrivateKey) == "" {
		return nil, errors.New("play service account json missing client_email or private_key")
	}
	block, _ := pem.Decode([]byte(strings.ReplaceAll(sa.PrivateKey, `\n`, "\n")))
	if block == nil {
		return nil, errors.New("play service account private_key is not PEM")
	}
	var rsaKey *rsa.PrivateKey
	if k, err := x509.ParsePKCS8PrivateKey(block.Bytes); err == nil {
		rk, ok := k.(*rsa.PrivateKey)
		if !ok {
			return nil, errors.New("play service account private_key is not RSA")
		}
		rsaKey = rk
	} else if rk, err2 := x509.ParsePKCS1PrivateKey(block.Bytes); err2 == nil {
		rsaKey = rk
	} else {
		return nil, fmt.Errorf("parse play private_key: %w", err)
	}
	if hc == nil {
		hc = &http.Client{Timeout: 20 * time.Second}
	}
	return &httpPlayClient{
		packageName: pkg,
		baseURL:     strings.TrimRight(baseURL, "/"),
		sa:          &sa,
		saKey:       rsaKey,
		httpClient:  hc,
	}, nil
}

func (c *httpPlayClient) PackageName() string { return c.packageName }

func (c *httpPlayClient) accessToken(ctx context.Context) (string, error) {
	if c.noAuth {
		return "", nil
	}
	c.tokMu.Lock()
	defer c.tokMu.Unlock()
	if c.cachedTok != "" && time.Now().Before(c.tokExpires) {
		return c.cachedTok, nil
	}
	if c.sa != nil && c.saKey != nil {
		now := time.Now()
		hdr, _ := json.Marshal(map[string]string{"alg": "RS256", "typ": "JWT"})
		claims, _ := json.Marshal(map[string]any{
			"iss":   c.sa.ClientEmail,
			"scope": playPublisherScope,
			"aud":   playOAuthTokenURL,
			"iat":   now.Unix(),
			"exp":   now.Add(55 * time.Minute).Unix(),
		})
		signing := b64RawURL(hdr) + "." + b64RawURL(claims)
		digest := sha256.Sum256([]byte(signing))
		sig, err := rsa.SignPKCS1v15(rand.Reader, c.saKey, crypto.SHA256, digest[:])
		if err != nil {
			return "", fmt.Errorf("%w: sign play jwt: %v", ErrStoreUnavailable, err)
		}
		assertion := signing + "." + b64RawURL(sig)
		form := url.Values{
			"grant_type": {"urn:ietf:params:oauth:grant-type:jwt-bearer"},
			"assertion":  {assertion},
		}
		req, err := http.NewRequestWithContext(ctx, http.MethodPost, playOAuthTokenURL, strings.NewReader(form.Encode()))
		if err != nil {
			return "", err
		}
		req.Header.Set("Content-Type", "application/x-www-form-urlencoded")
		resp, err := c.httpClient.Do(req)
		if err != nil {
			return "", fmt.Errorf("%w: oauth token request: %v", ErrStoreUnavailable, err)
		}
		defer resp.Body.Close()
		body, _ := io.ReadAll(io.LimitReader(resp.Body, 1<<20))
		if resp.StatusCode != http.StatusOK {
			return "", fmt.Errorf("%w: oauth token HTTP %d: %.200s", ErrStoreUnavailable, resp.StatusCode, string(body))
		}
		var tr struct {
			AccessToken string `json:"access_token"`
			ExpiresIn   int    `json:"expires_in"`
		}
		if err := json.Unmarshal(body, &tr); err != nil || tr.AccessToken == "" {
			return "", fmt.Errorf("%w: invalid oauth token response", ErrStoreUnavailable)
		}
		ttl := tr.ExpiresIn - 120
		if ttl < 60 {
			ttl = 60
		}
		c.cachedTok = tr.AccessToken
		c.tokExpires = time.Now().Add(time.Duration(ttl) * time.Second)
		return c.cachedTok, nil
	}

	req, err := http.NewRequestWithContext(ctx, http.MethodGet, metadataTokenURL, nil)
	if err != nil {
		return "", err
	}
	req.Header.Set("Metadata-Flavor", "Google")
	resp, err := c.httpClient.Do(req)
	if err != nil {
		return "", fmt.Errorf("%w: metadata token: %v", ErrStoreUnavailable, err)
	}
	defer resp.Body.Close()
	body, _ := io.ReadAll(io.LimitReader(resp.Body, 1<<20))
	if resp.StatusCode != http.StatusOK {
		return "", fmt.Errorf("%w: metadata token HTTP %d", ErrStoreUnavailable, resp.StatusCode)
	}
	var tr struct {
		AccessToken string `json:"access_token"`
		ExpiresIn   int    `json:"expires_in"`
	}
	if err := json.Unmarshal(body, &tr); err != nil || tr.AccessToken == "" {
		return "", fmt.Errorf("%w: invalid metadata token response", ErrStoreUnavailable)
	}
	ttl := tr.ExpiresIn - 60
	if ttl < 30 {
		ttl = 30
	}
	c.cachedTok = tr.AccessToken
	c.tokExpires = time.Now().Add(time.Duration(ttl) * time.Second)
	return c.cachedTok, nil
}

func (c *httpPlayClient) doJSON(ctx context.Context, method, path string, payload any, out any) (int, error) {
	tok, err := c.accessToken(ctx)
	if err != nil {
		return 0, err
	}
	var bodyReader io.Reader
	if payload != nil {
		raw, err := json.Marshal(payload)
		if err != nil {
			return 0, err
		}
		bodyReader = bytes.NewReader(raw)
	}
	req, err := http.NewRequestWithContext(ctx, method, c.baseURL+path, bodyReader)
	if err != nil {
		return 0, err
	}
	req.Header.Set("Accept", "application/json")
	if payload != nil {
		req.Header.Set("Content-Type", "application/json")
	}
	if tok != "" {
		req.Header.Set("Authorization", "Bearer "+tok)
	}
	resp, err := c.httpClient.Do(req)
	if err != nil {
		return 0, fmt.Errorf("%w: %v", ErrStoreUnavailable, err)
	}
	defer resp.Body.Close()
	body, _ := io.ReadAll(io.LimitReader(resp.Body, 4<<20))
	if resp.StatusCode >= 200 && resp.StatusCode < 300 {
		if out != nil && len(bytes.TrimSpace(body)) > 0 {
			if err := json.Unmarshal(body, out); err != nil {
				return resp.StatusCode, fmt.Errorf("%w: decode response: %v", ErrStoreUnavailable, err)
			}
		}
		return resp.StatusCode, nil
	}
	switch resp.StatusCode {
	case http.StatusBadRequest, http.StatusNotFound, http.StatusGone:
		return resp.StatusCode, fmt.Errorf("%w: HTTP %d: %.240s", ErrStoreTokenInvalid, resp.StatusCode, string(body))
	default:
		return resp.StatusCode, fmt.Errorf("%w: HTTP %d: %.240s", ErrStoreUnavailable, resp.StatusCode, string(body))
	}
}

func mapPlaySubscriptionState(raw string) string {
	switch strings.TrimSpace(raw) {
	case "SUBSCRIPTION_STATE_PENDING":
		return "pending"
	case "SUBSCRIPTION_STATE_ACTIVE":
		return "active"
	case "SUBSCRIPTION_STATE_IN_GRACE_PERIOD":
		return "grace"
	case "SUBSCRIPTION_STATE_CANCELED":
		return "canceled"
	case "SUBSCRIPTION_STATE_ON_HOLD", "SUBSCRIPTION_STATE_PAUSED":
		return "on_hold"
	case "SUBSCRIPTION_STATE_EXPIRED", "SUBSCRIPTION_STATE_PENDING_PURCHASE_CANCELED":
		return "expired"
	default:
		return ""
	}
}

func (c *httpPlayClient) GetSubscription(ctx context.Context, token string) (*PlaySubscriptionInfo, error) {
	path := fmt.Sprintf("/androidpublisher/v3/applications/%s/purchases/subscriptionsv2/tokens/%s",
		url.PathEscape(c.packageName), url.PathEscape(token))
	var res struct {
		StartTime                  string `json:"startTime"`
		SubscriptionState          string `json:"subscriptionState"`
		LinkedPurchaseToken        string `json:"linkedPurchaseToken"`
		AcknowledgementState       string `json:"acknowledgementState"`
		LatestOrderID              string `json:"latestOrderId"`
		TestPurchase               any    `json:"testPurchase"`
		ExternalAccountIdentifiers *struct {
			ObfuscatedExternalAccountID string `json:"obfuscatedExternalAccountId"`
		} `json:"externalAccountIdentifiers"`
		LineItems []struct {
			ProductID               string `json:"productId"`
			ExpiryTime              string `json:"expiryTime"`
			LatestSuccessfulOrderID string `json:"latestSuccessfulOrderId"`
			AutoRenewingPlan        *struct {
				AutoRenewEnabled bool `json:"autoRenewEnabled"`
			} `json:"autoRenewingPlan"`
			OfferDetails *struct {
				BasePlanID string `json:"basePlanId"`
			} `json:"offerDetails"`
		} `json:"lineItems"`
	}
	if _, err := c.doJSON(ctx, http.MethodGet, path, nil, &res); err != nil {
		return nil, err
	}
	info := &PlaySubscriptionInfo{
		State:               mapPlaySubscriptionState(res.SubscriptionState),
		LinkedPurchaseToken: strings.TrimSpace(res.LinkedPurchaseToken),
		Acknowledged:        res.AcknowledgementState == "ACKNOWLEDGEMENT_STATE_ACKNOWLEDGED",
		TestPurchase:        res.TestPurchase != nil,
		OrderID:             strings.TrimSpace(res.LatestOrderID),
	}
	if res.StartTime != "" {
		if t, err := time.Parse(time.RFC3339Nano, res.StartTime); err == nil {
			u := t.UTC()
			info.PeriodStart = &u
		}
	}
	if res.ExternalAccountIdentifiers != nil {
		info.AccountID = strings.TrimSpace(res.ExternalAccountIdentifiers.ObfuscatedExternalAccountID)
	}
	if len(res.LineItems) > 0 {
		li := res.LineItems[0]
		info.ProductID = normalizeProductID(li.ProductID)
		if li.OfferDetails != nil {
			info.BasePlanID = strings.TrimSpace(li.OfferDetails.BasePlanID)
		}
		if li.AutoRenewingPlan != nil {
			info.AutoRenewing = li.AutoRenewingPlan.AutoRenewEnabled
		}
		if strings.TrimSpace(li.LatestSuccessfulOrderID) != "" {
			info.OrderID = strings.TrimSpace(li.LatestSuccessfulOrderID)
		}
		if li.ExpiryTime != "" {
			if t, err := time.Parse(time.RFC3339Nano, li.ExpiryTime); err == nil {
				u := t.UTC()
				info.ExpiresAt = &u
			}
		}
	}
	return info, nil
}

func (c *httpPlayClient) AcknowledgeSubscription(ctx context.Context, productID, token string) error {
	path := fmt.Sprintf("/androidpublisher/v3/applications/%s/purchases/subscriptions/%s/tokens/%s:acknowledge",
		url.PathEscape(c.packageName), url.PathEscape(normalizeProductID(productID)), url.PathEscape(token))
	_, err := c.doJSON(ctx, http.MethodPost, path, map[string]any{}, nil)
	return err
}

func (c *httpPlayClient) StopSubscriptionRenewal(ctx context.Context, token string) error {
	path := fmt.Sprintf("/androidpublisher/v3/applications/%s/purchases/subscriptionsv2/tokens/%s:cancel",
		url.PathEscape(c.packageName), url.PathEscape(token))
	_, err := c.doJSON(ctx, http.MethodPost, path, map[string]any{
		"cancellationContext": map[string]string{
			"cancellationType": "DEVELOPER_REQUESTED_STOP_PAYMENTS",
		},
	}, nil)
	return err
}

func (c *httpPlayClient) GetOneTimeProduct(ctx context.Context, productID, token string) (*PlayOneTimeInfo, error) {
	// 1. Try modern productsv2 endpoint first (works for new oneTimeProducts catalog).
	v2Path := fmt.Sprintf("/androidpublisher/v3/applications/%s/purchases/productsv2/tokens/%s",
		url.PathEscape(c.packageName), url.PathEscape(token))
	var v2 struct {
		PurchaseStateContext *struct {
			PurchaseState string `json:"purchaseState"`
		} `json:"purchaseStateContext"`
		OrderID                     string `json:"orderId"`
		TestPurchaseContext         any    `json:"testPurchaseContext"`
		ObfuscatedExternalAccountID string `json:"obfuscatedExternalAccountId"`
		ExternalAccountIdentifiers  *struct {
			ObfuscatedExternalAccountID string `json:"obfuscatedExternalAccountId"`
		} `json:"externalAccountIdentifiers"`
		ProductLineItem []struct {
			ProductID           string `json:"productId"`
			ProductOfferDetails *struct {
				ConsumptionState string `json:"consumptionState"`
			} `json:"productOfferDetails"`
		} `json:"productLineItem"`
		AcknowledgementState string `json:"acknowledgementState"`
	}
	status, err := c.doJSON(ctx, http.MethodGet, v2Path, nil, &v2)
	if err == nil {
		info := &PlayOneTimeInfo{
			OrderID:      strings.TrimSpace(v2.OrderID),
			AccountID:    strings.TrimSpace(v2.ObfuscatedExternalAccountID),
			Acknowledged: v2.AcknowledgementState == "ACKNOWLEDGEMENT_STATE_ACKNOWLEDGED",
			TestPurchase: v2.TestPurchaseContext != nil,
		}
		if info.AccountID == "" && v2.ExternalAccountIdentifiers != nil {
			info.AccountID = strings.TrimSpace(v2.ExternalAccountIdentifiers.ObfuscatedExternalAccountID)
		}
		if v2.PurchaseStateContext != nil {
			switch strings.ToUpper(strings.TrimSpace(v2.PurchaseStateContext.PurchaseState)) {
			case "PURCHASED":
				info.PurchaseState = "purchased"
			case "PENDING":
				info.PurchaseState = "pending"
			case "CANCELED", "CANCELLED":
				info.PurchaseState = "canceled"
			}
		}
		if len(v2.ProductLineItem) > 0 {
			li := v2.ProductLineItem[0]
			info.ProductID = normalizeProductID(li.ProductID)
			if li.ProductOfferDetails != nil {
				info.Consumed = strings.EqualFold(li.ProductOfferDetails.ConsumptionState, "CONSUMPTION_STATE_CONSUMED")
			}
		}
		if info.ProductID == "" {
			info.ProductID = normalizeProductID(productID)
		}
		return info, nil
	}
	if (status != http.StatusNotFound && status != http.StatusBadRequest) || strings.TrimSpace(productID) == "" {
		return nil, err
	}

	// 2. Fallback to legacy purchases.products.get when productsv2 returns 400/404.
	canonPID := normalizeProductID(productID)
	v1Path := fmt.Sprintf("/androidpublisher/v3/applications/%s/purchases/products/%s/tokens/%s",
		url.PathEscape(c.packageName), url.PathEscape(canonPID), url.PathEscape(token))
	var v1 struct {
		PurchaseState               int    `json:"purchaseState"`        // 0=purchased, 1=canceled, 2=pending
		ConsumptionState            int    `json:"consumptionState"`     // 0=yet, 1=consumed
		AcknowledgementState        int    `json:"acknowledgementState"` // 0=yet, 1=ack
		OrderID                     string `json:"orderId"`
		PurchaseType                *int   `json:"purchaseType"` // 0=test
		ObfuscatedExternalAccountID string `json:"obfuscatedExternalAccountId"`
		ProductID                   string `json:"productId"`
	}
	if _, err2 := c.doJSON(ctx, http.MethodGet, v1Path, nil, &v1); err2 != nil {
		return nil, err2
	}
	state := ""
	switch v1.PurchaseState {
	case 0:
		state = "purchased"
	case 1:
		state = "canceled"
	case 2:
		state = "pending"
	}
	pid := normalizeProductID(v1.ProductID)
	if pid == "" {
		pid = canonPID
	}
	return &PlayOneTimeInfo{
		PurchaseState: state,
		ProductID:     pid,
		OrderID:       strings.TrimSpace(v1.OrderID),
		AccountID:     strings.TrimSpace(v1.ObfuscatedExternalAccountID),
		Consumed:      v1.ConsumptionState == 1,
		Acknowledged:  v1.AcknowledgementState == 1,
		TestPurchase:  v1.PurchaseType != nil && *v1.PurchaseType == 0,
	}, nil
}

func (c *httpPlayClient) ConsumeProduct(ctx context.Context, productID, token string) error {
	path := fmt.Sprintf("/androidpublisher/v3/applications/%s/purchases/products/%s/tokens/%s:consume",
		url.PathEscape(c.packageName), url.PathEscape(normalizeProductID(productID)), url.PathEscape(token))
	_, err := c.doJSON(ctx, http.MethodPost, path, nil, nil)
	return err
}

func b64RawURL(b []byte) string {
	return base64.RawURLEncoding.EncodeToString(b)
}
