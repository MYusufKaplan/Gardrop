package main

import (
	"log"
	"net/http"
	"os"

	"github.com/go-chi/chi/v5"
	chimiddleware "github.com/go-chi/chi/v5/middleware"

	"gardrop-backend/internal/database"
	"gardrop-backend/internal/handlers"
	"gardrop-backend/internal/middleware"
)

func main() {
	port := envOrDefault("PORT", "10080")
	uploadsDir := envOrDefault("UPLOADS_DIR", "./uploads")

	// Ensure uploads directory exists
	if err := os.MkdirAll(uploadsDir, 0755); err != nil {
		log.Fatalf("Failed to create uploads directory: %v", err)
	}

	// Open database
	db, err := database.Open()
	if err != nil {
		log.Fatalf("Failed to open database: %v", err)
	}
	defer db.Close()

	// Run migrations
	if err := database.RunMigrations(db); err != nil {
		log.Fatalf("Failed to run migrations: %v", err)
	}

	// Setup router
	r := chi.NewRouter()
	r.Use(middleware.CORS)
	r.Use(chimiddleware.Logger)

	// Static file server for uploaded images
	fileServer := http.StripPrefix("/uploads/", http.FileServer(http.Dir(uploadsDir)))
	r.Handle("/uploads/*", fileServer)

	// Handlers
	clothingHandler := &handlers.ClothingHandler{DB: db, UploadsDir: uploadsDir}
	outfitHandler := &handlers.OutfitHandler{DB: db}
	calendarHandler := &handlers.CalendarHandler{DB: db}
	customTagsHandler := &handlers.CustomTagsHandler{DB: db}
	imageHandler := &handlers.ImageHandler{UploadsDir: uploadsDir}

	// API route group
	r.Route("/api", func(r chi.Router) {
		// Clothing routes
		r.Route("/clothing", func(r chi.Router) {
			r.Get("/", clothingHandler.List)
			r.Get("/{uid}", clothingHandler.GetByUID)
			r.Post("/", clothingHandler.Create)
			r.Put("/{uid}", clothingHandler.Update)
			r.Delete("/{uid}", clothingHandler.Delete)
		})

		// Outfit routes
		r.Route("/outfits", func(r chi.Router) {
			r.Get("/", outfitHandler.List)
			r.Post("/", outfitHandler.Create)
			r.Put("/{uid}", outfitHandler.Update)
			r.Delete("/{uid}", outfitHandler.Delete)
		})

		// Calendar routes
		r.Route("/calendar", func(r chi.Router) {
			r.Get("/", calendarHandler.List)
			r.Post("/", calendarHandler.Create)
			r.Delete("/{uid}", calendarHandler.Delete)
		})

		// Custom tags routes
		r.Route("/custom-tags", func(r chi.Router) {
			r.Get("/", customTagsHandler.GetAll)
			r.Post("/colors", customTagsHandler.AddColor)
			r.Delete("/colors/{name}", customTagsHandler.RemoveColor)
			r.Post("/patterns", customTagsHandler.AddPattern)
			r.Delete("/patterns/{name}", customTagsHandler.RemovePattern)
			r.Post("/categories", customTagsHandler.AddCategory)
			r.Delete("/categories/{name}", customTagsHandler.RemoveCategory)
		})

		// Image routes
		r.Route("/images", func(r chi.Router) {
			r.Post("/upload", imageHandler.Upload)
		})
	})

	// Start server
	log.Printf("Gardırop API listening on :%s", port)
	if err := http.ListenAndServe(":"+port, r); err != nil {
		log.Fatalf("Server failed: %v", err)
	}
}

func envOrDefault(key, defaultValue string) string {
	if value := os.Getenv(key); value != "" {
		return value
	}
	return defaultValue
}
