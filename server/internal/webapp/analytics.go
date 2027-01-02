package webapp

import (
	"bytes"
	"encoding/json"
	"fmt"
	"net/http"
	"os"
	"regexp"
	"strings"
)

var ga4IDRe = regexp.MustCompile(`^G-[A-Za-z0-9]+$`)

// GA4MeasurementID returns the configured GA4 Measurement ID from
// GA4_MEASUREMENT_ID or the measurementId field of FIREBASE_WEB_CONFIG.
func GA4MeasurementID() string {
	id := strings.TrimSpace(os.Getenv("GA4_MEASUREMENT_ID"))
	if id == "" {
		if rawCfg := strings.TrimSpace(os.Getenv("FIREBASE_WEB_CONFIG")); rawCfg != "" {
			var cfg map[string]any
			if err := json.Unmarshal([]byte(rawCfg), &cfg); err == nil {
				if v, ok := cfg["measurementId"].(string); ok {
					id = strings.TrimSpace(v)
				}
			}
		}
	}
	if !ga4IDRe.MatchString(id) {
		return ""
	}
	return id
}

// PrivacyFirstGtagSnippet renders the privacy-first GA4 snippet for HTML templates.
func PrivacyFirstGtagSnippet(id string, sendInitialPageView bool) string {
	if !ga4IDRe.MatchString(id) {
		return ""
	}
	sendPV := "false"
	if sendInitialPageView {
		sendPV = "true"
	}
	return fmt.Sprintf(
		`<script>window.__RUELLA_GA_ID__=%q;window.dataLayer=window.dataLayer||[];function gtag(){dataLayer.push(arguments);}gtag('js',new Date());gtag('config',%q,{send_page_view:%s,allow_google_signals:false,allow_ad_personalization_signals:false,anonymize_ip:true});</script><script async src="https://www.googletagmanager.com/gtag/js?id=%s"></script>`,
		id, id, sendPV, id,
	)
}

// ServeHTMLWithAnalytics serves an HTML file and injects the privacy-first GA4
// gtag snippet before </head> when GA4MeasurementID() is configured.
// If no GA4 ID is set or </head> is absent, bytes are served verbatim.
func ServeHTMLWithAnalytics(w http.ResponseWriter, r *http.Request, filePath string, sendInitialPageView bool) {
	data, err := os.ReadFile(filePath)
	if err != nil {
		http.NotFound(w, r)
		return
	}
	w.Header().Set("Content-Type", "text/html; charset=utf-8")
	gaID := GA4MeasurementID()
	if gaID != "" {
		if idx := bytes.Index(bytes.ToLower(data), []byte("</head>")); idx >= 0 {
			snippet := []byte(PrivacyFirstGtagSnippet(gaID, sendInitialPageView))
			out := make([]byte, 0, len(data)+len(snippet))
			out = append(out, data[:idx]...)
			out = append(out, snippet...)
			out = append(out, data[idx:]...)
			data = out
		}
	}
	if r.Method == http.MethodHead {
		w.WriteHeader(http.StatusOK)
		return
	}
	_, _ = w.Write(data)
}
