package handlers

import (
	"io"
	"net/http"
	"os"
	"path/filepath"
	"strings"

	"github.com/google/uuid"
)

// ImageHandler handles image upload operations.
type ImageHandler struct {
	UploadsDir string
}

// Upload handles POST /api/images/upload — parses multipart form (max 10MB),
// extracts file from "image" field, generates UUID filename, preserves extension
// (default .jpg), saves to uploads dir, returns 201 with {"imagePath": "uuid.ext"}.
func (h *ImageHandler) Upload(w http.ResponseWriter, r *http.Request) {
	// Limit request body to 10MB + some overhead for multipart headers
	const maxUploadSize = 10 << 20 // 10MB
	r.Body = http.MaxBytesReader(w, r.Body, maxUploadSize+512)

	err := r.ParseMultipartForm(maxUploadSize)
	if err != nil {
		if err.Error() == "http: request body too large" || strings.Contains(err.Error(), "too large") {
			writeError(w, http.StatusRequestEntityTooLarge, "file too large, max 10MB")
			return
		}
		writeError(w, http.StatusBadRequest, "no file provided")
		return
	}

	file, header, err := r.FormFile("image")
	if err != nil {
		writeError(w, http.StatusBadRequest, "no file provided")
		return
	}
	defer file.Close()

	// Determine extension from original filename (default to .jpg)
	ext := filepath.Ext(header.Filename)
	if ext == "" {
		ext = ".jpg"
	}
	ext = strings.ToLower(ext)

	// Generate UUID v4 filename
	filename := uuid.New().String() + ext

	// Save file to uploads directory
	dstPath := filepath.Join(h.UploadsDir, filename)
	dst, err := os.Create(dstPath)
	if err != nil {
		writeError(w, http.StatusInternalServerError, "internal server error")
		return
	}
	defer dst.Close()

	if _, err := io.Copy(dst, file); err != nil {
		writeError(w, http.StatusInternalServerError, "internal server error")
		return
	}

	writeJSON(w, http.StatusCreated, map[string]string{"imagePath": filename})
}
