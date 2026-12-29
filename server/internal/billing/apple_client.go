package billing

import (
	"bytes"
	"context"
	"crypto/ecdsa"
	"crypto/rand"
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
	"time"
)

const (
	defaultAppleBundleID = "app.ruella.mobile"
	appleProductionURL   = "https://api.storekit.itunes.apple.com"
	appleSandboxURL      = "https://api.storekit-sandbox.itunes.apple.com"

	appleStatusActive       = 1
	appleStatusExpired      = 2
	appleStatusBillingRetry = 3
	appleStatusGrace        = 4
	appleStatusRevoked      = 5
)

// AppleTransactionInfo is normalized from GET /inApps/v1/transactions/{transactionId}.
type AppleTransactionInfo struct {
	TransactionID         string
	OriginalTransactionID string
	ProductID             string // canonical ID
	BundleID              string
	AppAccountToken       string
	Type                  string // "Auto-Renewable Subscription" | "Consumable" | ...
	PurchaseDate          *time.Time
	ExpiresAt             *time.Time
	RevocationDate        *time.Time
	TestPurchase          bool
}

// AppleSubscriptionInfo is normalized from GET /inApps/v1/subscriptions/{originalTransactionId}.
type AppleSubscriptionInfo struct {
	OriginalTransactionID string
	TransactionID         string
	ProductID             string
	BundleID              string
	AppAccountToken       string
	State                 string // active|canceled|grace|on_hold|expired
	AutoRenewing          bool
	PeriodStart           *time.Time
	ExpiresAt             *time.Time
	TestPurchase          bool
}

// AppleConsumptionRequest matches Apple App Store Server API ConsumptionRequest.
type AppleConsumptionRequest struct {
	CustomerConsented     bool `json:"customerConsented"`
	ConsumptionStatus     int  `json:"consumptionStatus"` // 1=not consumed, 2=partially, 3=fully
	Platform              int  `json:"platform"`          // 1=Apple
	SampleContentProvided bool `json:"sampleContentProvided"`
	DeliveryStatus        int  `json:"deliveryStatus"`   // 0=delivered
	RefundPreference      int  `json:"refundPreference"` // 2=decline, 3=no preference
}

// AppleNotificationHint holds decoded (untrusted) routing fields from an App Store Server Notification V2.
type AppleNotificationHint struct {
	NotificationType      string
	Subtype               string
	BundleID              string
	TransactionID         string
	OriginalTransactionID string
	ProductID             string
	Type                  string
	RevocationDate        int64
}

// AppleClient wraps the subset of App Store Server API v1 used by Ruella.
type AppleClient interface {
	BundleID() string
	GetTransaction(ctx context.Context, txID string) (*AppleTransactionInfo, error)
	GetSubscription(ctx context.Context, originalTxID string) (*AppleSubscriptionInfo, error)
	SendConsumption(ctx context.Context, txID string, req AppleConsumptionRequest) error
}

type httpAppleClient struct {
	bundleID   string
	issuerID   string
	keyID      string
	key        *ecdsa.PrivateKey
	urls       []string
	httpClient *http.Client
	nowFn      func() time.Time
}

// NewAppleClientFromEnv builds an App Store Server API client from environment variables.
// Returns nil when neither APPLE_STOREKIT_BASE_URL nor APPLE_IAP_* credentials are present.
func NewAppleClientFromEnv() AppleClient {
	bundleID := strings.TrimSpace(os.Getenv("APPLE_BUNDLE_ID"))
	if bundleID == "" {
		bundleID = defaultAppleBundleID
	}
	if base := strings.TrimRight(strings.TrimSpace(os.Getenv("APPLE_STOREKIT_BASE_URL")), "/"); base != "" {
		return NewAppleClientForBaseURL(bundleID, base, nil)
	}
	issuerID := strings.TrimSpace(os.Getenv("APPLE_IAP_ISSUER_ID"))
	keyID := strings.TrimSpace(os.Getenv("APPLE_IAP_KEY_ID"))
	var pemBytes []byte
	if b64 := strings.TrimSpace(os.Getenv("APPLE_IAP_PRIVATE_KEY_B64")); b64 != "" {
		if decoded, err := base64.StdEncoding.DecodeString(b64); err == nil {
			pemBytes = decoded
		}
	} else if path := strings.TrimSpace(os.Getenv("APPLE_IAP_PRIVATE_KEY_FILE")); path != "" {
		if data, err := os.ReadFile(path); err == nil {
			pemBytes = data
		}
	}
	if issuerID == "" || keyID == "" || len(pemBytes) == 0 {
		return nil
	}
	ecKey, err := parseAppleECKey(string(pemBytes))
	if err != nil {
		return nil
	}
	return &httpAppleClient{
		bundleID:   bundleID,
		issuerID:   issuerID,
		keyID:      keyID,
		key:        ecKey,
		urls:       []string{appleProductionURL, appleSandboxURL},
		httpClient: &http.Client{Timeout: 20 * time.Second},
		nowFn:      time.Now,
	}
}

// NewAppleClientForBaseURL creates an unauthenticated AppleClient targeting a test/fake server.
func NewAppleClientForBaseURL(bundleID, baseURL string, hc *http.Client) AppleClient {
	if bundleID == "" {
		bundleID = defaultAppleBundleID
	}
	if hc == nil {
		hc = &http.Client{Timeout: 10 * time.Second}
	}
	return &httpAppleClient{
		bundleID:   bundleID,
		urls:       []string{strings.TrimRight(baseURL, "/")},
		httpClient: hc,
		nowFn:      time.Now,
	}
}

func parseAppleECKey(raw string) (*ecdsa.PrivateKey, error) {
	block, _ := pem.Decode([]byte(strings.ReplaceAll(raw, `\n`, "\n")))
	if block == nil {
		return nil, errors.New("apple iap key is not valid PEM")
	}
	k, err := x509.ParsePKCS8PrivateKey(block.Bytes)
	if err != nil {
		return nil, err
	}
	ec, ok := k.(*ecdsa.PrivateKey)
	if !ok {
		return nil, errors.New("apple iap key is not an ECDSA key")
	}
	return ec, nil
}

func (c *httpAppleClient) BundleID() string { return c.bundleID }

func (c *httpAppleClient) token() (string, error) {
	if c.key == nil {
		return "test-stand-in", nil
	}
	now := c.nowFn().UTC()
	hdr, _ := json.Marshal(map[string]string{
		"alg": "ES256",
		"kid": c.keyID,
		"typ": "JWT",
	})
	claims, _ := json.Marshal(map[string]any{
		"iss": c.issuerID,
		"iat": now.Unix(),
		"exp": now.Add(5 * time.Minute).Unix(),
		"aud": "appstoreconnect-v1",
		"bid": c.bundleID,
	})
	signing := b64RawURL(hdr) + "." + b64RawURL(claims)
	digest := sha256.Sum256([]byte(signing))
	r, s, err := ecdsa.Sign(rand.Reader, c.key, digest[:])
	if err != nil {
		return "", fmt.Errorf("%w: sign apple jwt: %v", ErrStoreUnavailable, err)
	}
	sig := make([]byte, 64)
	r.FillBytes(sig[:32])
	s.FillBytes(sig[32:])
	return signing + "." + b64RawURL(sig), nil
}

func (c *httpAppleClient) do(ctx context.Context, method, path string, payload any, out any) error {
	tok, err := c.token()
	if err != nil {
		return err
	}
	var rawBody []byte
	if payload != nil {
		rawBody, err = json.Marshal(payload)
		if err != nil {
			return err
		}
	}
	for _, base := range c.urls {
		var bodyReader io.Reader
		if rawBody != nil {
			bodyReader = bytes.NewReader(rawBody)
		}
		req, err := http.NewRequestWithContext(ctx, method, base+path, bodyReader)
		if err != nil {
			return err
		}
		req.Header.Set("Authorization", "Bearer "+tok)
		req.Header.Set("Accept", "application/json")
		if rawBody != nil {
			req.Header.Set("Content-Type", "application/json")
		}
		resp, err := c.httpClient.Do(req)
		if err != nil {
			return fmt.Errorf("%w: %v", ErrStoreUnavailable, err)
		}
		respBody, _ := io.ReadAll(io.LimitReader(resp.Body, 4<<20))
		resp.Body.Close()

		if resp.StatusCode == http.StatusOK || resp.StatusCode == http.StatusAccepted || resp.StatusCode == http.StatusNoContent {
			if out != nil && len(bytes.TrimSpace(respBody)) > 0 {
				if err := json.Unmarshal(respBody, out); err != nil {
					return fmt.Errorf("%w: decode apple response: %v", ErrStoreUnavailable, err)
				}
			}
			return nil
		}
		if resp.StatusCode == http.StatusNotFound || resp.StatusCode == http.StatusBadRequest {
			continue
		}
		return fmt.Errorf("%w: apple %s HTTP %d: %.200s", ErrStoreUnavailable, path, resp.StatusCode, string(respBody))
	}
	return ErrStoreTokenInvalid
}

type appleJWSTransaction struct {
	TransactionID         string `json:"transactionId"`
	OriginalTransactionID string `json:"originalTransactionId"`
	BundleID              string `json:"bundleId"`
	ProductID             string `json:"productId"`
	Type                  string `json:"type"`
	PurchaseDate          int64  `json:"purchaseDate"`
	ExpiresDate           int64  `json:"expiresDate"`
	RevocationDate        int64  `json:"revocationDate"`
	AppAccountToken       string `json:"appAccountToken"`
	Environment           string `json:"environment"`
}

type appleJWSRenewal struct {
	AutoRenewStatus int `json:"autoRenewStatus"`
}

// decodeJWSPayload decodes a JWS payload section. Server API responses arrive over authenticated
// TLS directly from Apple; incoming notifications are treated strictly as untrusted hints.
func decodeJWSPayload(jws string, out any) error {
	parts := strings.Split(strings.TrimSpace(jws), ".")
	if len(parts) != 3 {
		return errors.New("invalid JWS format")
	}
	raw, err := base64.RawURLEncoding.DecodeString(strings.TrimRight(parts[1], "="))
	if err != nil {
		return err
	}
	return json.Unmarshal(raw, out)
}

func msPtr(ms int64) *time.Time {
	if ms <= 0 {
		return nil
	}
	t := time.UnixMilli(ms).UTC()
	return &t
}

func (c *httpAppleClient) GetTransaction(ctx context.Context, txID string) (*AppleTransactionInfo, error) {
	var res struct {
		SignedTransactionInfo string `json:"signedTransactionInfo"`
	}
	if err := c.do(ctx, http.MethodGet, "/inApps/v1/transactions/"+url.PathEscape(txID), nil, &res); err != nil {
		return nil, err
	}
	var t appleJWSTransaction
	if err := decodeJWSPayload(res.SignedTransactionInfo, &t); err != nil {
		return nil, fmt.Errorf("%w: decode transaction JWS: %v", ErrStoreUnavailable, err)
	}
	return &AppleTransactionInfo{
		TransactionID:         strings.TrimSpace(t.TransactionID),
		OriginalTransactionID: strings.TrimSpace(t.OriginalTransactionID),
		ProductID:             normalizeProductID(t.ProductID),
		BundleID:              strings.TrimSpace(t.BundleID),
		AppAccountToken:       strings.ToLower(strings.TrimSpace(t.AppAccountToken)),
		Type:                  strings.TrimSpace(t.Type),
		PurchaseDate:          msPtr(t.PurchaseDate),
		ExpiresAt:             msPtr(t.ExpiresDate),
		RevocationDate:        msPtr(t.RevocationDate),
		TestPurchase:          t.Environment != "" && !strings.EqualFold(t.Environment, "Production"),
	}, nil
}

func (c *httpAppleClient) GetSubscription(ctx context.Context, originalTxID string) (*AppleSubscriptionInfo, error) {
	var res struct {
		Environment string `json:"environment"`
		BundleID    string `json:"bundleId"`
		Data        []struct {
			LastTransactions []struct {
				OriginalTransactionID string `json:"originalTransactionId"`
				Status                int    `json:"status"`
				SignedTransactionInfo string `json:"signedTransactionInfo"`
				SignedRenewalInfo     string `json:"signedRenewalInfo"`
			} `json:"lastTransactions"`
		} `json:"data"`
	}
	if err := c.do(ctx, http.MethodGet, "/inApps/v1/subscriptions/"+url.PathEscape(originalTxID), nil, &res); err != nil {
		return nil, err
	}
	for _, group := range res.Data {
		for _, lt := range group.LastTransactions {
			if lt.OriginalTransactionID != originalTxID {
				continue
			}
			var t appleJWSTransaction
			if err := decodeJWSPayload(lt.SignedTransactionInfo, &t); err != nil {
				return nil, fmt.Errorf("%w: decode sub transaction JWS: %v", ErrStoreUnavailable, err)
			}
			var rn appleJWSRenewal
			if lt.SignedRenewalInfo != "" {
				_ = decodeJWSPayload(lt.SignedRenewalInfo, &rn)
			}
			env := strings.TrimSpace(t.Environment)
			if env == "" {
				env = strings.TrimSpace(res.Environment)
			}
			info := &AppleSubscriptionInfo{
				OriginalTransactionID: strings.TrimSpace(t.OriginalTransactionID),
				TransactionID:         strings.TrimSpace(t.TransactionID),
				ProductID:             normalizeProductID(t.ProductID),
				BundleID:              strings.TrimSpace(t.BundleID),
				AppAccountToken:       strings.ToLower(strings.TrimSpace(t.AppAccountToken)),
				AutoRenewing:          rn.AutoRenewStatus == 1,
				PeriodStart:           msPtr(t.PurchaseDate),
				ExpiresAt:             msPtr(t.ExpiresDate),
				TestPurchase:          env != "" && !strings.EqualFold(env, "Production"),
			}
			if info.BundleID == "" {
				info.BundleID = strings.TrimSpace(res.BundleID)
			}
			switch lt.Status {
			case appleStatusActive:
				info.State = "active"
				if !info.AutoRenewing {
					info.State = "canceled"
				}
			case appleStatusGrace:
				info.State = "grace"
			case appleStatusBillingRetry:
				info.State = "on_hold"
			case appleStatusExpired, appleStatusRevoked:
				info.State = "expired"
				info.AutoRenewing = false
			}
			if t.RevocationDate > 0 {
				info.State = "expired"
				info.AutoRenewing = false
			}
			return info, nil
		}
	}
	return nil, ErrStoreTokenInvalid
}

func (c *httpAppleClient) SendConsumption(ctx context.Context, txID string, req AppleConsumptionRequest) error {
	return c.do(ctx, http.MethodPut, "/inApps/v1/transactions/consumption/"+url.PathEscape(txID), req, nil)
}

// DecodeAppleNotificationHint extracts untrusted hint metadata from an App Store Server Notification V2.
func DecodeAppleNotificationHint(signedPayload string) (*AppleNotificationHint, error) {
	var p struct {
		NotificationType string `json:"notificationType"`
		Subtype          string `json:"subtype"`
		Data             struct {
			BundleID              string `json:"bundleId"`
			SignedTransactionInfo string `json:"signedTransactionInfo"`
		} `json:"data"`
	}
	if err := decodeJWSPayload(signedPayload, &p); err != nil {
		return nil, err
	}
	hint := &AppleNotificationHint{
		NotificationType: strings.ToUpper(strings.TrimSpace(p.NotificationType)),
		Subtype:          strings.ToUpper(strings.TrimSpace(p.Subtype)),
		BundleID:         strings.TrimSpace(p.Data.BundleID),
	}
	if p.Data.SignedTransactionInfo != "" {
		var t appleJWSTransaction
		if err := decodeJWSPayload(p.Data.SignedTransactionInfo, &t); err != nil {
			return nil, err
		}
		if hint.BundleID == "" {
			hint.BundleID = strings.TrimSpace(t.BundleID)
		}
		hint.TransactionID = strings.TrimSpace(t.TransactionID)
		hint.OriginalTransactionID = strings.TrimSpace(t.OriginalTransactionID)
		hint.ProductID = normalizeProductID(t.ProductID)
		hint.Type = strings.TrimSpace(t.Type)
		hint.RevocationDate = t.RevocationDate
	}
	return hint, nil
}
