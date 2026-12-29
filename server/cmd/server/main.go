package main

import (
	"fmt"
	"log"
	"net/http"
	"os"
	"path/filepath"

	"gardrop-server/internal/ai"
	"gardrop-server/internal/database"
	"gardrop-server/internal/handlers"
	authmw "gardrop-server/internal/middleware"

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

	r := chi.NewRouter()
	r.Use(middleware.Logger)
	r.Use(middleware.Recoverer)
	r.Use(middleware.Compress(5))
	r.Use(authmw.CookieAuth)

	geminiClient := ai.NewGeminiClient()
	geminiClient.SetUsageRecorder(func(ev ai.UsageEvent) {
		handlers.RecordAIUsage(db, ev)
	})
	h := handlers.New(db, uploadsDir, geminiClient)

	// Public routes (skipped by CookieAuth middleware)
	r.Get("/api/health", func(w http.ResponseWriter, _ *http.Request) {
		w.Header().Set("Content-Type", "application/json")
		w.Write([]byte(`{"status":"ok"}`))
	})
	r.Get("/login", handlers.LoginPage)
	r.Post("/api/login", handlers.LoginAPI)
	r.Get("/api/logout", handlers.LogoutAPI)

	// Image serving (public, unguessable UUIDs; supports ?thumb=1)
	r.Get("/uploads/*", func(w http.ResponseWriter, r *http.Request) {
		cleanName := filepath.Base(chi.URLParam(r, "*"))
		if r.URL.Query().Get("thumb") == "1" {
			if thumb, ok := handlers.EnsureThumbnail(uploadsDir, cleanName); ok {
				w.Header().Set("Content-Type", "image/jpeg")
				w.Header().Set("Cache-Control", "public, max-age=604800")
				w.Header().Set("Access-Control-Allow-Origin", "*")
				w.Write(thumb)
				return
			}
		}
		data, err := os.ReadFile(filepath.Join(uploadsDir, cleanName))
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
	r.Get("/api/me", handlers.MeAPI)
	r.With(authmw.RequireAdmin).Get("/admin", h.AdminDashboardPage)
	r.With(authmw.RequireAdmin).Get("/api/admin/ai-usage", h.AdminAIUsageAPI)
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

	// Flutter web app (SPA fallback)
	webDir := os.Getenv("WEB_DIR")
	if webDir == "" {
		webDir = "./web"
	}
	if _, err := os.Stat(webDir); err == nil {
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

	fmt.Printf("Ruella server running on port %s\n", port)
	log.Fatal(http.ListenAndServe(":"+port, r))
}
