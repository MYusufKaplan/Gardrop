package handlers

import (
	"bytes"
	"encoding/json"
	"mime/multipart"
	"net/http"
	"net/http/httptest"
	"os"
	"path/filepath"
	"regexp"
	"testing"

	"github.com/go-chi/chi/v5"
)

func setupImageHandler(t *testing.T) (*ImageHandler, *chi.Mux) {
	t.Helper()
	uploadsDir := t.TempDir()

	h := &ImageHandler{UploadsDir: uploadsDir}
	r := chi.NewRouter()
	r.Post("/api/images/upload", h.Upload)

	return h, r
}

func createMultipartRequest(t *testing.T, fieldName, filename string, content []byte) *http.Request {
	t.Helper()
	var buf bytes.Buffer
	writer := multipart.NewWriter(&buf)

	part, err := writer.CreateFormFile(fieldName, filename)
	if err != nil {
		t.Fatalf("failed to create form file: %v", err)
	}
	if _, err := part.Write(content); err != nil {
		t.Fatalf("failed to write file content: %v", err)
	}
	writer.Close()

	req := httptest.NewRequest(http.MethodPost, "/api/images/upload", &buf)
	req.Header.Set("Content-Type", writer.FormDataContentType())
	return req
}

func TestImageUpload_Success(t *testing.T) {
	h, router := setupImageHandler(t)

	fileContent := []byte("fake image data for testing")
	req := createMultipartRequest(t, "image", "photo.png", fileContent)
	w := httptest.NewRecorder()
	router.ServeHTTP(w, req)

	if w.Code != http.StatusCreated {
		t.Fatalf("expected 201, got %d: %s", w.Code, w.Body.String())
	}

	var resp map[string]string
	if err := json.NewDecoder(w.Body).Decode(&resp); err != nil {
		t.Fatalf("failed to decode response: %v", err)
	}

	imagePath, ok := resp["imagePath"]
	if !ok || imagePath == "" {
		t.Fatal("expected imagePath in response")
	}

	// Verify extension is preserved
	if filepath.Ext(imagePath) != ".png" {
		t.Fatalf("expected .png extension, got %s", filepath.Ext(imagePath))
	}

	// Verify file was saved to disk
	savedPath := filepath.Join(h.UploadsDir, imagePath)
	savedContent, err := os.ReadFile(savedPath)
	if err != nil {
		t.Fatalf("failed to read saved file: %v", err)
	}
	if !bytes.Equal(savedContent, fileContent) {
		t.Fatal("saved file content does not match uploaded content")
	}
}

func TestImageUpload_DefaultExtension(t *testing.T) {
	_, router := setupImageHandler(t)

	fileContent := []byte("fake image data")
	req := createMultipartRequest(t, "image", "photo", fileContent)
	w := httptest.NewRecorder()
	router.ServeHTTP(w, req)

	if w.Code != http.StatusCreated {
		t.Fatalf("expected 201, got %d: %s", w.Code, w.Body.String())
	}

	var resp map[string]string
	if err := json.NewDecoder(w.Body).Decode(&resp); err != nil {
		t.Fatalf("failed to decode response: %v", err)
	}

	// Should default to .jpg when no extension
	if filepath.Ext(resp["imagePath"]) != ".jpg" {
		t.Fatalf("expected .jpg default extension, got %s", filepath.Ext(resp["imagePath"]))
	}
}

func TestImageUpload_MissingFile(t *testing.T) {
	_, router := setupImageHandler(t)

	// Send a multipart request without the "image" field
	var buf bytes.Buffer
	writer := multipart.NewWriter(&buf)
	writer.WriteField("other", "value")
	writer.Close()

	req := httptest.NewRequest(http.MethodPost, "/api/images/upload", &buf)
	req.Header.Set("Content-Type", writer.FormDataContentType())
	w := httptest.NewRecorder()
	router.ServeHTTP(w, req)

	if w.Code != http.StatusBadRequest {
		t.Fatalf("expected 400, got %d: %s", w.Code, w.Body.String())
	}

	var resp map[string]string
	if err := json.NewDecoder(w.Body).Decode(&resp); err != nil {
		t.Fatalf("failed to decode response: %v", err)
	}
	if resp["error"] != "no file provided" {
		t.Fatalf("expected 'no file provided' error, got %q", resp["error"])
	}
}

func TestImageUpload_UUIDFilenameFormat(t *testing.T) {
	_, router := setupImageHandler(t)

	fileContent := []byte("test image content")
	req := createMultipartRequest(t, "image", "my-photo.jpg", fileContent)
	w := httptest.NewRecorder()
	router.ServeHTTP(w, req)

	if w.Code != http.StatusCreated {
		t.Fatalf("expected 201, got %d: %s", w.Code, w.Body.String())
	}

	var resp map[string]string
	if err := json.NewDecoder(w.Body).Decode(&resp); err != nil {
		t.Fatalf("failed to decode response: %v", err)
	}

	imagePath := resp["imagePath"]

	// Verify UUID format: xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx.ext
	uuidPattern := regexp.MustCompile(`^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}\.[a-z]+$`)
	if !uuidPattern.MatchString(imagePath) {
		t.Fatalf("imagePath %q does not match UUID v4 filename pattern", imagePath)
	}
}

func TestImageUpload_NoBody(t *testing.T) {
	_, router := setupImageHandler(t)

	req := httptest.NewRequest(http.MethodPost, "/api/images/upload", nil)
	req.Header.Set("Content-Type", "multipart/form-data; boundary=something")
	w := httptest.NewRecorder()
	router.ServeHTTP(w, req)

	if w.Code != http.StatusBadRequest {
		t.Fatalf("expected 400, got %d: %s", w.Code, w.Body.String())
	}
}
