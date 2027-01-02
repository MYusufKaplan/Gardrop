// Package webapp shares browser routes between the server, authentication
// middleware and login page. Flutter owns / only on deployments without a landing.
package webapp

import (
	"net/http"
	"net/url"
	"os"
	"slices"
	"strings"
)

var landingPages = []string{
	"/", "/story", "/atelier", "/fitting-rooms", "/should-i-buy", "/the-science", "/pricing", "/download",
}

// FlutterRoutes mirrors the user-facing routes in lib/main.dart. Login and
// the admin dashboard stay on the server.
var FlutterRoutes = []string{
	"/wardrobe", "/outfits", "/stylist", "/stats", "/add", "/welcome", "/settings",
}

func LandingDir() string {
	return strings.TrimSpace(os.Getenv("LANDING_DIR"))
}

func IsPublic(r *http.Request) bool {
	if LandingDir() == "" || (r.Method != http.MethodGet && r.Method != http.MethodHead) {
		return false
	}
	path := r.URL.Path
	return slices.Contains(landingPages, path) || strings.HasPrefix(path, "/_l/") ||
		path == "/flutter_service_worker.js" || path == "/app" // canonical redirect only
}

// Destination converts only known bookmarks to Flutter hash routes. Never use
// the supplied URL itself as a redirect target.
func Destination(raw string) string {
	path, query, hasQuery := strings.Cut(raw, "?")
	if strings.ContainsAny(query, "#\r\n") {
		return ""
	}
	target := "/app/"
	if path != "/app/" {
		route := strings.TrimPrefix(path, "/app")
		if !slices.Contains(FlutterRoutes, route) {
			return ""
		}
		target += "#" + route
	}
	if hasQuery {
		target += "?" + query
	}
	return target
}

func LoginURL(r *http.Request) string {
	if LandingDir() == "" {
		return "/login"
	}
	next := r.URL.RequestURI()
	if next == "/app/" || Destination(next) == "" {
		return "/login"
	}
	query := url.Values{"next": {next}}
	if r.URL.Query().Get("lang") == "en" {
		query.Set("lang", "en")
	}
	return "/login?" + query.Encode()
}
