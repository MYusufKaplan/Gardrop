package middleware

import (
	"bytes"
	"context"
	"crypto"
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
	"strconv"
	"strings"
	"sync"
	"time"
)

const (
	defaultIDTokenCertURL       = "https://www.googleapis.com/robot/v1/metadata/x509/securetoken@system.gserviceaccount.com"
	defaultSessionCookieCertURL = "https://www.googleapis.com/identitytoolkit/v3/relyingparty/publicKeys"
	defaultIdentityToolkitURL   = "https://identitytoolkit.googleapis.com/v1"
	defaultMetadataTokenURL     = "http://metadata.google.internal/computeMetadata/v1/instance/service-accounts/default/token"
	defaultCertTTL              = time.Hour
	minCertTTL                  = time.Minute
	minForceRefreshInterval     = time.Minute
	jwtClockSkewSeconds         = int64(30)
)

// FirebaseClaims holds verified claims extracted from a Firebase ID Token or Session Cookie.
type FirebaseClaims struct {
	UID           string
	Email         string
	EmailVerified bool
	DisplayName   string
	Provider      string
	IssuedAt      int64
	ExpiresAt     int64
	AuthTime      int64
}

// TokenVerifier validates Firebase ID tokens and Firebase session cookies.
type TokenVerifier interface {
	VerifyIDToken(ctx context.Context, rawToken string) (*FirebaseClaims, error)
	VerifySessionCookie(ctx context.Context, rawCookie string) (*FirebaseClaims, error)
}

// IdentityClient covers Firebase token verification plus privileged account actions.
type IdentityClient interface {
	TokenVerifier
	CreateSessionCookie(ctx context.Context, idToken string, validDuration time.Duration) (string, error)
	DeleteUser(ctx context.Context, uid string) error
}

type certCache struct {
	mu          sync.RWMutex
	keys        map[string]*rsa.PublicKey
	expiresAt   time.Time
	lastRefresh time.Time
}

// FirebaseClient verifies Firebase RS256 JWTs and calls Identity Toolkit REST APIs
// using only the Go standard library (zero external SDK bloat).
type FirebaseClient struct {
	projectID            string
	idTokenCertURL       string
	sessionCookieCertURL string
	toolkitBaseURL       string
	metadataTokenURL     string
	httpClient           *http.Client
	now                  func() time.Time
	accessTokenFn        func(context.Context) (string, error)

	idTokenCerts       certCache
	sessionCookieCerts certCache

	tokenMu     sync.Mutex
	cachedToken string
	tokenExpiry time.Time
}

// NewFirebaseClient constructs a FirebaseClient configured for production Google endpoints.
func NewFirebaseClient(projectID string) *FirebaseClient {
	c := &FirebaseClient{
		projectID:            strings.TrimSpace(projectID),
		idTokenCertURL:       defaultIDTokenCertURL,
		sessionCookieCertURL: defaultSessionCookieCertURL,
		toolkitBaseURL:       defaultIdentityToolkitURL,
		metadataTokenURL:     defaultMetadataTokenURL,
		httpClient:           &http.Client{Timeout: 10 * time.Second},
		now:                  time.Now,
	}
	c.accessTokenFn = c.fetchMetadataAccessToken
	return c
}

// VerifyIDToken validates a Firebase ID token JWT against Google's rotating x509 certs.
func (c *FirebaseClient) VerifyIDToken(ctx context.Context, rawToken string) (*FirebaseClaims, error) {
	if c.projectID == "" {
		return nil, errors.New("firebase project id not configured")
	}
	issuer := "https://securetoken.google.com/" + c.projectID
	return c.verifyJWT(ctx, rawToken, c.idTokenCertURL, &c.idTokenCerts, issuer)
}

// VerifySessionCookie validates a Firebase session cookie JWT against Google's public keys.
func (c *FirebaseClient) VerifySessionCookie(ctx context.Context, rawCookie string) (*FirebaseClaims, error) {
	if c.projectID == "" {
		return nil, errors.New("firebase project id not configured")
	}
	issuer := "https://session.firebase.google.com/" + c.projectID
	return c.verifyJWT(ctx, rawCookie, c.sessionCookieCertURL, &c.sessionCookieCerts, issuer)
}

// CreateSessionCookie exchanges a verified Firebase ID token for a Firebase session cookie.
func (c *FirebaseClient) CreateSessionCookie(ctx context.Context, idToken string, validDuration time.Duration) (string, error) {
	if c.projectID == "" {
		return "", errors.New("firebase project id not configured")
	}
	tok, err := c.accessTokenFn(ctx)
	if err != nil {
		return "", fmt.Errorf("firebase access token: %w", err)
	}
	seconds := int64(validDuration.Seconds())
	if seconds < 300 {
		seconds = 300
	}
	payload, err := json.Marshal(map[string]any{
		"idToken":       idToken,
		"validDuration": seconds,
	})
	if err != nil {
		return "", err
	}
	endpoint := fmt.Sprintf("%s/projects/%s:createSessionCookie", strings.TrimRight(c.toolkitBaseURL, "/"), c.projectID)
	req, err := http.NewRequestWithContext(ctx, http.MethodPost, endpoint, bytes.NewReader(payload))
	if err != nil {
		return "", err
	}
	req.Header.Set("Content-Type", "application/json")
	req.Header.Set("Authorization", "Bearer "+tok)

	resp, err := c.httpClient.Do(req)
	if err != nil {
		return "", err
	}
	defer resp.Body.Close()

	body, err := io.ReadAll(io.LimitReader(resp.Body, 1<<20))
	if err != nil {
		return "", err
	}
	if resp.StatusCode < 200 || resp.StatusCode >= 300 {
		return "", fmt.Errorf("createSessionCookie HTTP %d: %s", resp.StatusCode, strings.TrimSpace(string(body)))
	}
	var parsed struct {
		SessionCookie string `json:"sessionCookie"`
	}
	if err := json.Unmarshal(body, &parsed); err != nil {
		return "", fmt.Errorf("decode createSessionCookie response: %w", err)
	}
	if parsed.SessionCookie == "" {
		return "", errors.New("empty sessionCookie in response")
	}
	return parsed.SessionCookie, nil
}

// DeleteUser removes a Firebase Auth user record via Identity Toolkit REST API.
func (c *FirebaseClient) DeleteUser(ctx context.Context, uid string) error {
	if c.projectID == "" {
		return errors.New("firebase project id not configured")
	}
	uid = strings.TrimSpace(uid)
	if uid == "" {
		return errors.New("empty uid")
	}
	tok, err := c.accessTokenFn(ctx)
	if err != nil {
		return fmt.Errorf("firebase access token: %w", err)
	}
	payload, err := json.Marshal(map[string]string{
		"localId": uid,
	})
	if err != nil {
		return err
	}
	endpoint := fmt.Sprintf("%s/projects/%s/accounts:delete", strings.TrimRight(c.toolkitBaseURL, "/"), c.projectID)
	req, err := http.NewRequestWithContext(ctx, http.MethodPost, endpoint, bytes.NewReader(payload))
	if err != nil {
		return err
	}
	req.Header.Set("Content-Type", "application/json")
	req.Header.Set("Authorization", "Bearer "+tok)

	resp, err := c.httpClient.Do(req)
	if err != nil {
		return err
	}
	defer resp.Body.Close()

	body, err := io.ReadAll(io.LimitReader(resp.Body, 1<<20))
	if err != nil {
		return err
	}
	if resp.StatusCode < 200 || resp.StatusCode >= 300 {
		return fmt.Errorf("deleteUser HTTP %d: %s", resp.StatusCode, strings.TrimSpace(string(body)))
	}
	return nil
}

func (c *FirebaseClient) verifyJWT(ctx context.Context, rawToken, certURL string, cache *certCache, expectedIssuer string) (*FirebaseClaims, error) {
	parts := strings.Split(strings.TrimSpace(rawToken), ".")
	if len(parts) != 3 {
		return nil, errors.New("invalid jwt format")
	}

	headerBytes, err := base64.RawURLEncoding.DecodeString(parts[0])
	if err != nil {
		return nil, fmt.Errorf("decode jwt header: %w", err)
	}
	var header struct {
		Alg string `json:"alg"`
		Kid string `json:"kid"`
	}
	if err := json.Unmarshal(headerBytes, &header); err != nil {
		return nil, fmt.Errorf("unmarshal jwt header: %w", err)
	}
	if header.Alg != "RS256" {
		return nil, fmt.Errorf("unsupported jwt alg: %q", header.Alg)
	}
	if header.Kid == "" {
		return nil, errors.New("missing jwt kid")
	}

	pubKey, err := c.getPublicKey(ctx, certURL, cache, header.Kid)
	if err != nil {
		return nil, err
	}

	sigBytes, err := base64.RawURLEncoding.DecodeString(parts[2])
	if err != nil {
		return nil, fmt.Errorf("decode jwt signature: %w", err)
	}
	signedContent := parts[0] + "." + parts[1]
	digest := sha256.Sum256([]byte(signedContent))
	if err := rsa.VerifyPKCS1v15(pubKey, crypto.SHA256, digest[:], sigBytes); err != nil {
		return nil, errors.New("invalid jwt signature")
	}

	payloadBytes, err := base64.RawURLEncoding.DecodeString(parts[1])
	if err != nil {
		return nil, fmt.Errorf("decode jwt payload: %w", err)
	}
	var payload struct {
		Aud           string `json:"aud"`
		Iss           string `json:"iss"`
		Sub           string `json:"sub"`
		Iat           int64  `json:"iat"`
		Exp           int64  `json:"exp"`
		AuthTime      int64  `json:"auth_time"`
		Email         string `json:"email"`
		EmailVerified bool   `json:"email_verified"`
		Name          string `json:"name"`
		Firebase      struct {
			SignInProvider string `json:"sign_in_provider"`
		} `json:"firebase"`
	}
	if err := json.Unmarshal(payloadBytes, &payload); err != nil {
		return nil, fmt.Errorf("unmarshal jwt payload: %w", err)
	}

	nowSec := c.now().Unix()
	if payload.Aud != c.projectID {
		return nil, fmt.Errorf("invalid jwt aud: %q", payload.Aud)
	}
	if payload.Iss != expectedIssuer {
		return nil, fmt.Errorf("invalid jwt iss: %q", payload.Iss)
	}
	if payload.Sub == "" || len(payload.Sub) > 128 {
		return nil, errors.New("invalid jwt sub")
	}
	if payload.Exp <= nowSec {
		return nil, errors.New("jwt expired")
	}
	if payload.Iat > nowSec+jwtClockSkewSeconds {
		return nil, errors.New("jwt issued in the future")
	}
	if payload.AuthTime <= 0 || payload.AuthTime > nowSec+jwtClockSkewSeconds {
		return nil, errors.New("invalid jwt auth_time")
	}

	return &FirebaseClaims{
		UID:           payload.Sub,
		Email:         strings.TrimSpace(payload.Email),
		EmailVerified: payload.EmailVerified,
		DisplayName:   strings.TrimSpace(payload.Name),
		Provider:      strings.TrimSpace(payload.Firebase.SignInProvider),
		IssuedAt:      payload.Iat,
		ExpiresAt:     payload.Exp,
		AuthTime:      payload.AuthTime,
	}, nil
}

func (c *FirebaseClient) getPublicKey(ctx context.Context, certURL string, cache *certCache, kid string) (*rsa.PublicKey, error) {
	now := c.now()
	cache.mu.RLock()
	if now.Before(cache.expiresAt) {
		if key, ok := cache.keys[kid]; ok {
			cache.mu.RUnlock()
			return key, nil
		}
		canForceRefresh := cache.lastRefresh.IsZero() || now.Sub(cache.lastRefresh) >= minForceRefreshInterval
		cache.mu.RUnlock()
		if !canForceRefresh {
			return nil, fmt.Errorf("unknown jwt kid: %q", kid)
		}
	} else {
		cache.mu.RUnlock()
	}

	keys, err := c.refreshCerts(ctx, certURL, cache)
	if err != nil {
		return nil, err
	}
	key, ok := keys[kid]
	if !ok {
		return nil, fmt.Errorf("unknown jwt kid: %q", kid)
	}
	return key, nil
}

func (c *FirebaseClient) refreshCerts(ctx context.Context, certURL string, cache *certCache) (map[string]*rsa.PublicKey, error) {
	req, err := http.NewRequestWithContext(ctx, http.MethodGet, certURL, nil)
	if err != nil {
		return nil, err
	}
	resp, err := c.httpClient.Do(req)
	if err != nil {
		return nil, fmt.Errorf("fetch firebase certs: %w", err)
	}
	defer resp.Body.Close()

	body, err := io.ReadAll(io.LimitReader(resp.Body, 1<<20))
	if err != nil {
		return nil, fmt.Errorf("read firebase certs: %w", err)
	}
	if resp.StatusCode != http.StatusOK {
		return nil, fmt.Errorf("firebase certs HTTP %d", resp.StatusCode)
	}

	var certMap map[string]string
	if err := json.Unmarshal(body, &certMap); err != nil {
		return nil, fmt.Errorf("decode firebase certs: %w", err)
	}
	parsed := make(map[string]*rsa.PublicKey, len(certMap))
	for kid, pemData := range certMap {
		block, _ := pem.Decode([]byte(pemData))
		if block == nil {
			continue
		}
		cert, err := x509.ParseCertificate(block.Bytes)
		if err != nil {
			continue
		}
		if rsaKey, ok := cert.PublicKey.(*rsa.PublicKey); ok {
			parsed[kid] = rsaKey
		}
	}
	if len(parsed) == 0 {
		return nil, errors.New("no valid rsa certs returned by firebase")
	}

	ttl := parseMaxAge(resp.Header.Get("Cache-Control"))
	now := c.now()
	cache.mu.Lock()
	cache.keys = parsed
	cache.expiresAt = now.Add(ttl)
	cache.lastRefresh = now
	cache.mu.Unlock()
	return parsed, nil
}

func parseMaxAge(cacheControl string) time.Duration {
	if cacheControl == "" {
		return defaultCertTTL
	}
	for _, part := range strings.Split(cacheControl, ",") {
		p := strings.TrimSpace(strings.ToLower(part))
		if strings.HasPrefix(p, "max-age=") {
			raw := strings.TrimPrefix(p, "max-age=")
			if secs, err := strconv.Atoi(strings.TrimSpace(raw)); err == nil && secs > 0 {
				d := time.Duration(secs) * time.Second
				if d < minCertTTL {
					return minCertTTL
				}
				return d
			}
		}
	}
	return defaultCertTTL
}

func (c *FirebaseClient) fetchMetadataAccessToken(ctx context.Context) (string, error) {
	c.tokenMu.Lock()
	defer c.tokenMu.Unlock()

	if c.cachedToken != "" && c.now().Before(c.tokenExpiry) {
		return c.cachedToken, nil
	}
	req, err := http.NewRequestWithContext(ctx, http.MethodGet, c.metadataTokenURL, nil)
	if err != nil {
		return "", err
	}
	req.Header.Set("Metadata-Flavor", "Google")
	resp, err := c.httpClient.Do(req)
	if err != nil {
		return "", err
	}
	defer resp.Body.Close()

	body, err := io.ReadAll(io.LimitReader(resp.Body, 1<<20))
	if err != nil {
		return "", err
	}
	if resp.StatusCode != http.StatusOK {
		return "", fmt.Errorf("metadata token HTTP %d: %s", resp.StatusCode, strings.TrimSpace(string(body)))
	}
	var parsed struct {
		AccessToken string `json:"access_token"`
		ExpiresIn   int    `json:"expires_in"`
	}
	if err := json.Unmarshal(body, &parsed); err != nil {
		return "", err
	}
	if parsed.AccessToken == "" {
		return "", errors.New("empty metadata access token")
	}
	ttl := parsed.ExpiresIn - 60
	if ttl < 30 {
		ttl = 30
	}
	c.cachedToken = parsed.AccessToken
	c.tokenExpiry = c.now().Add(time.Duration(ttl) * time.Second)
	return c.cachedToken, nil
}
