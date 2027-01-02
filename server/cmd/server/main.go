package main

import (
	"context"
	"fmt"
	"log"
	"net/http"
	"os"
	"path/filepath"
	"strings"

	"gardrop-server/internal/ai"
	"gardrop-server/internal/database"
	"gardrop-server/internal/handlers"
	authmw "gardrop-server/internal/middleware"
	"gardrop-server/internal/webapp"

	"github.com/go-chi/chi/v5"
	"github.com/go-chi/chi/v5/middleware"
)

func main() {
	port := os.Getenv("PORT")
	if port == "" {
		port = "10180"
	}

	uploadsDir := os.Getenv("UPLOADS_DIR")
	if uploadsDir == "" {
		uploadsDir = "./uploads"
	}

	dbPath := os.Getenv("DB_PATH")
	if dbPath == "" {
		dbPath = "./data/gardrop.db"
	}

	os.MkdirAll(uploadsDir, 0755)
	os.MkdirAll("./data", 0755)

	db, err := database.Init(dbPath)
	if err != nil {
		log.Fatalf("Failed to initialize database: %v", err)
	}
	defer db.Close()

	authMode := authmw.AuthMode()
	var fbClient *authmw.FirebaseClient

	r := chi.NewRouter()
	r.Use(middleware.Logger)
	r.Use(middleware.Recoverer)
	r.Use(middleware.Compress(5))

	if authMode == "firebase" {
		projectID := strings.TrimSpace(os.Getenv("FIREBASE_PROJECT_ID"))
		if projectID == "" {
			projectID = strings.TrimSpace(os.Getenv("VERTEX_PROJECT"))
		}
		if projectID == "" {
			log.Fatal("FIREBASE_PROJECT_ID (or VERTEX_PROJECT) is required when AUTH_MODE=firebase")
		}
		fbClient = authmw.NewFirebaseClient(projectID)
		r.Use(authmw.NewAuthMiddleware(authmw.AuthConfig{
			Mode:           "firebase",
			Verifier:       fbClient,
			DB:             db,
			LegacyOwnerMap: authmw.ParseLegacyOwnerMap(os.Getenv("LEGACY_OWNER_MAP")),
		}))
	} else {
		r.Use(authmw.CookieAuth)
	}

	geminiClient := ai.NewGeminiClient()
	geminiClient.SetUsageRecorder(func(ev ai.UsageEvent) {
		handlers.RecordAIUsage(db, ev)
	})
	h := handlers.New(db, uploadsDir, geminiClient)
	h.SyncBillingDefaults(context.Background())
	h.SetAuthMode(authMode)
	if fbClient != nil {
		h.SetIdentityClient(fbClient)
	}

	registerRoutes(r, h, uploadsDir)
	fmt.Printf("Ruella server running on port %s\n", port)
	log.Fatal(http.ListenAndServe(":"+port, r))
}

func registerRoutes(r chi.Router, h *handlers.Handler, uploadsDir string) {
	// Public routes (skipped by auth middleware)
	healthHandler := func(w http.ResponseWriter, _ *http.Request) {
		w.Header().Set("Content-Type", "application/json")
		w.Write([]byte(`{"status":"ok"}`))
	}
	r.Get("/api/health", healthHandler)
	r.Head("/api/health", healthHandler)
	r.Get("/login", h.LoginPage)
	r.Head("/login", h.LoginPage)

	siteDir := strings.TrimSpace(os.Getenv("SITE_DIR"))
	if siteDir == "" {
		siteDir = "./site"
	}
	serveLegalPage := func(filename string) http.HandlerFunc {
		return func(w http.ResponseWriter, r *http.Request) {
			w.Header().Set("Cache-Control", "public, max-age=3600")
			webapp.ServeHTMLWithAnalytics(w, r, filepath.Join(siteDir, filename), true)
		}
	}
	for route, filename := range map[string]string{
		"/privacy":             "privacy.html",
		"/privacy.html":        "privacy.html",
		"/terms":               "terms.html",
		"/terms.html":          "terms.html",
		"/delete-account":      "delete-account.html",
		"/delete-account.html": "delete-account.html",
	} {
		handler := serveLegalPage(filename)
		r.Get(route, handler)
		r.Head(route, handler)
	}

	webDir := os.Getenv("WEB_DIR")
	if webDir == "" {
		webDir = "./web"
	}
	faviconPath := filepath.Join(webDir, "favicon.png")
	if _, err := os.Stat(faviconPath); err == nil {
		faviconHandler := func(w http.ResponseWriter, r *http.Request) {
			http.ServeFile(w, r, faviconPath)
		}
		r.Get("/favicon.png", faviconHandler)
		r.Head("/favicon.png", faviconHandler)
	}
	r.Post("/api/login", handlers.LoginAPI)
	r.Post("/api/session", h.SessionAPI)
	r.Post("/api/analytics/public", h.IngestPublicAnalyticsAPI)
	r.Get("/api/logout", handlers.LogoutAPI)
	r.Post("/api/billing/play/rtdn", h.PlayRTDNWebhookAPI)
	r.Post("/api/billing/apple/notifications", h.AppleNotificationsAPI)
	r.Post("/api/internal/billing-sync", h.BillingSyncAPI)

	// Image serving (supports legacy flat UUIDs and users/<uid>/<file>; supports ?thumb=1)
	r.Get("/uploads/*", func(w http.ResponseWriter, r *http.Request) {
		fullPath, relPath, ok := handlers.ResolveUploadPath(uploadsDir, chi.URLParam(r, "*"))
		if !ok {
			http.NotFound(w, r)
			return
		}
		if r.URL.Query().Get("thumb") == "1" {
			if thumb, tOk := handlers.EnsureThumbnail(uploadsDir, relPath); tOk {
				w.Header().Set("Content-Type", "image/jpeg")
				w.Header().Set("Cache-Control", "public, max-age=604800")
				w.Header().Set("Access-Control-Allow-Origin", "*")
				w.Write(thumb)
				return
			}
		}
		data, err := os.ReadFile(fullPath)
		if err != nil {
			http.NotFound(w, r)
			return
		}
		w.Header().Set("Content-Type", http.DetectContentType(data))
		w.Header().Set("Cache-Control", "public, max-age=86400")
		w.Header().Set("Access-Control-Allow-Origin", "*")
		w.Write(data)
	})

	// Protected API
	r.Get("/api/me", h.MeAPI)
	r.Post("/api/analytics/events", h.IngestAnalyticsEventsAPI)
	r.Get("/api/billing/status", h.BillingStatusAPI)
	r.Post("/api/billing/verify/play", h.VerifyPlayPurchaseAPI)
	r.Post("/api/billing/verify/apple", h.VerifyApplePurchaseAPI)
	r.Delete("/api/account", h.DeleteAccount)
	r.With(authmw.RequireAdmin).Get("/admin", h.AdminDashboardPage)
	r.With(authmw.RequireAdmin).Get("/api/admin/ai-usage", h.AdminAIUsageAPI)
	r.With(authmw.RequireAdmin).Get("/api/admin/product-analytics", h.AdminProductAnalyticsAPI)
	r.With(authmw.RequireAdmin).Get("/api/admin/product-analytics/export", h.AdminProductAnalyticsExportAPI)
	r.With(authmw.RequireAdmin).Post("/api/admin/credits/grant", h.AdminGrantCreditsAPI)
	r.Get("/api/profile", h.GetProfile)
	r.Put("/api/profile", h.UpdateProfile)
	r.Route("/api/clothing", func(r chi.Router) {
		r.Get("/", h.ListClothing)
		r.Post("/", h.CreateClothing)
		r.Get("/{uid}", h.GetClothing)
		r.Put("/{uid}", h.UpdateClothing)
		r.Delete("/{uid}", h.DeleteClothing)
	})
	r.Route("/api/outfits", func(r chi.Router) {
		r.Get("/", h.ListOutfits)
		r.Post("/", h.CreateOutfit)
		r.Get("/{uid}", h.GetOutfit)
		r.Put("/{uid}", h.UpdateOutfit)
		r.Delete("/{uid}", h.DeleteOutfit)
	})
	r.Route("/api/calendar", func(r chi.Router) {
		r.Get("/", h.ListCalendarEntries)
		r.Post("/", h.CreateCalendarEntry)
		r.Delete("/{uid}", h.DeleteCalendarEntry)
	})
	r.Route("/api/custom-tags", func(r chi.Router) {
		r.Get("/", h.ListCustomTags)
		r.Post("/colors", h.AddCustomColor)
		r.Delete("/colors/{name}", h.RemoveCustomColor)
		r.Post("/patterns", h.AddCustomPattern)
		r.Delete("/patterns/{name}", h.RemoveCustomPattern)
		r.Post("/categories", h.AddCustomCategory)
		r.Delete("/categories/{name}", h.RemoveCustomCategory)
	})
	r.Post("/api/images/upload", h.UploadImage)
	r.Route("/api/ai", func(r chi.Router) {
		r.Post("/report", h.ReportAIContent)
		r.Group(func(r chi.Router) {
			r.Use(h.RequireAIConsent)
			r.Post("/auto-tag", h.AIAutoTag)
			r.Post("/critique-outfit", h.AICritiqueOutfit)
			r.Post("/outfit-chat", h.AIOutfitChat)
			r.Post("/scrape-wishlist", h.AIScrapeWishlist)
			r.Post("/wardrobe-gaps", h.AIWardrobeGaps)
			r.Post("/backfill-missing", h.AIBackfillMissing)
			r.Post("/name-outfit", h.AINameOutfit)
			r.Post("/voice-session", h.AIVoiceSession)
			r.Post("/style-dna", h.AIStyleDNA)
			r.Post("/audit-wardrobe", h.AIAuditWardrobe)
			r.Post("/organize-folders", h.AIOrganizeFolders)
			r.Post("/touch-up", h.AITouchUpImage)
			r.Post("/check-studio", h.AICheckStudioPhoto)
			r.Post("/mannequin", h.AIGenerateMannequin)
			r.Post("/extract-colors", h.AIExtractColors)
			r.Post("/recreate-outfit", h.AIRecreateOutfit)
			r.Post("/evaluate-addition", h.AIEvaluateAddition)
			r.Post("/evaluate-addition/touch-up", h.AIEvaluateAdditionTouchUp)
			r.Post("/evaluate-addition/mannequin", h.AIEvaluateAdditionMannequin)
		})
	})

	if landingDir := webapp.LandingDir(); landingDir != "" {
		webapp.Register(r, landingDir, webDir)
	} else if _, err := os.Stat(webDir); err == nil {
		// Older deployments still build Flutter with a root base href.
		r.Get("/*", func(w http.ResponseWriter, r *http.Request) {
			if r.URL.Path == "/" && authmw.IsAdmin(authmw.UserFromContext(r)) {
				http.Redirect(w, r, "/admin", http.StatusFound)
				return
			}
			filePath := webDir + r.URL.Path
			if _, err := os.Stat(filePath); os.IsNotExist(err) {
				http.ServeFile(w, r, webDir+"/index.html")
				return
			}
			http.FileServer(http.Dir(webDir)).ServeHTTP(w, r)
		})
	}
}
