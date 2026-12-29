package handlers

import (
	"context"
	"database/sql"
	"log/slog"

	"gardrop-server/internal/ai"
	"gardrop-server/internal/billing"
	authmw "gardrop-server/internal/middleware"
)

type Handler struct {
	db         *sql.DB
	uploadsDir string
	gemini     *ai.GeminiClient
	billing    *billing.Engine
	authMode   string
	identity   authmw.IdentityClient
}

func New(db *sql.DB, uploadsDir string, gemini *ai.GeminiClient) *Handler {
	var eng *billing.Engine
	if db != nil {
		eng = billing.NewEngine(db)
	}
	return &Handler{
		db:         db,
		uploadsDir: uploadsDir,
		gemini:     gemini,
		billing:    eng,
		authMode:   "legacy",
	}
}

func (h *Handler) SetBilling(eng *billing.Engine) {
	h.billing = eng
}

func (h *Handler) SyncBillingDefaults(ctx context.Context) {
	if h.billing == nil {
		return
	}
	if err := h.billing.SyncUnlimitedUsers(ctx); err != nil {
		slog.Warn("billing.sync_unlimited_failed", "err", err)
	}
	if err := h.billing.SyncComplimentaryPlusUsers(ctx); err != nil {
		slog.Warn("billing.sync_complimentary_plus_failed", "err", err)
	}
}

func (h *Handler) SetAuthMode(mode string) {
	h.authMode = mode
}

func (h *Handler) SetIdentityClient(client authmw.IdentityClient) {
	h.identity = client
}
