package handlers

import (
	"database/sql"

	"gardrop-server/internal/ai"
)

type Handler struct {
	db         *sql.DB
	uploadsDir string
	gemini     *ai.GeminiClient
}

func New(db *sql.DB, uploadsDir string, gemini *ai.GeminiClient) *Handler {
	return &Handler{
		db:         db,
		uploadsDir: uploadsDir,
		gemini:     gemini,
	}
}
