package webapp

import (
	"io"
	"io/fs"
	"net/http"
	"os"
	"path/filepath"
	"strings"

	"github.com/go-chi/chi/v5"
)

// Register mounts the public Vite build and the authenticated Flutter build.
func Register(r chi.Router, landingDir, webDir string) {
	read := func(route string, handler http.HandlerFunc) {
		r.Get(route, handler)
		r.Head(route, handler)
	}
	for _, route := range landingPages {
		index := filepath.Join(landingDir, route, "index.html")
		if _, err := os.Stat(index); os.IsNotExist(err) {
			// A basic Vite build has one index for all the landing pages.
			index = filepath.Join(landingDir, "index.html")
		}
		read(route, func(w http.ResponseWriter, req *http.Request) {
			w.Header().Set("Cache-Control", "no-cache")
			ServeHTMLWithAnalytics(w, req, index, false)
		})
	}
	read("/_l/*", func(w http.ResponseWriter, req *http.Request) {
		cache := "public, max-age=3600"
		if strings.HasPrefix(req.URL.Path, "/_l/app/") {
			// Vite emits content-hashed bundles here.
			cache = "public, max-age=31536000, immutable"
		}
		serveAsset(w, req, filepath.Join(landingDir, "_l"), "/_l/", cache)
	})

	// Old clients check this root URL even when signed out. Retire only
	// this registration, without touching app storage or any other worker.
	read("/flutter_service_worker.js", func(w http.ResponseWriter, req *http.Request) {
		w.Header().Set("Content-Type", "text/javascript; charset=utf-8")
		w.Header().Set("Cache-Control", "no-cache, no-store, must-revalidate")
		if req.Method == http.MethodGet {
			io.WriteString(w, retireWorker)
		}
	})

	read("/app", func(w http.ResponseWriter, req *http.Request) {
		target := "/app/"
		if req.URL.RawQuery != "" {
			target += "?" + req.URL.RawQuery
		}
		http.Redirect(w, req, target, http.StatusPermanentRedirect)
	})
	for _, route := range FlutterRoutes {
		read(route, redirectBookmark)
		read("/app"+route, redirectBookmark)
	}
	read("/app/", func(w http.ResponseWriter, req *http.Request) {
		w.Header().Set("Cache-Control", "private, no-cache")
		ServeHTMLWithAnalytics(w, req, filepath.Join(webDir, "index.html"), false)
	})
	read("/app/*", func(w http.ResponseWriter, req *http.Request) {
		serveAsset(w, req, webDir, "/app/", "private, no-cache")
	})
}

func redirectBookmark(w http.ResponseWriter, req *http.Request) {
	target := Destination(req.URL.RequestURI())
	if target == "" {
		http.NotFound(w, req)
		return
	}
	http.Redirect(w, req, target, http.StatusFound)
}

func serveAsset(w http.ResponseWriter, req *http.Request, dir, prefix, cache string) {
	name, ok := strings.CutPrefix(req.URL.Path, prefix)
	if !ok || !fs.ValidPath(name) || !filepath.IsLocal(name) {
		http.NotFound(w, req)
		return
	}
	f, err := os.Open(filepath.Join(dir, name))
	if err != nil {
		http.NotFound(w, req)
		return
	}
	defer f.Close()
	info, err := f.Stat()
	if err != nil || !info.Mode().IsRegular() {
		http.NotFound(w, req)
		return
	}
	w.Header().Set("Cache-Control", cache)
	http.ServeContent(w, req, name, info.ModTime(), f)
}

const retireWorker = `self.addEventListener("install", event => event.waitUntil(self.skipWaiting()));
self.addEventListener("activate", event => event.waitUntil(self.registration.unregister()));
`
