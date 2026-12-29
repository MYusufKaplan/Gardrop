package handlers

import (
	"database/sql"

	"gardrop-server/internal/ai"
	authmw "gardrop-server/internal/middleware"
)

type Handler struct {
	db         *sql.DB
	uploadsDir string
	gemini     *ai.GeminiClient
	authMode   string
	identity   authmw.IdentityClient
}

func New(db *sql.DB, uploadsDir string, gemini *ai.GeminiClient) *Handler {
	return &Handler{
		db:         db,
		uploadsDir: uploadsDir,
		gemini:     gemini,
		authMode:   "legacy",
	}
}

func (h *Handler) SetAuthMode(mode string) {
	h.authMode = mode
}

func (h *Handler) SetIdentityClient(client authmw.IdentityClient) {
	h.identity = client
}
