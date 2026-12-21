package handlers

import (
	"bytes"
	"encoding/json"
	"math/rand"
	"net/http"
	"net/http/httptest"
	"os"
	"path/filepath"
	"regexp"
	"testing"
	"testing/quick"
)

// TestProperty9_ImageUploadRoundTrip verifies that for any valid image file under 10MB,
// upload then fetch returns identical content.
// **Validates: Requirements 5.1, 5.2, 5.5**
func TestProperty9_ImageUploadRoundTrip(t *testing.T) {
	h, router := setupImageHandler(t)

	extensions := []string{".jpg", ".png", ".webp", ".gif"}

	f := func(seed int64) bool {
		rng := rand.New(rand.NewSource(seed))

		// Generate random byte content (1-1000 bytes)
		contentLen := rng.Intn(1000) + 1
		content := make([]byte, contentLen)
		for i := range content {
			content[i] = byte(rng.Intn(256))
		}

		// Generate random filename with a random extension
		ext := extensions[rng.Intn(len(extensions))]
		filename := "testfile_" + randomString(rng) + ext

		// Upload via POST multipart
		req := createMultipartRequest(t, "image", filename, content)
		w := httptest.NewRecorder()
		router.ServeHTTP(w, req)

		if w.Code != http.StatusCreated {
			t.Logf("Upload failed with status %d: %s", w.Code, w.Body.String())
			return false
		}

		var resp map[string]string
		if err := json.NewDecoder(w.Body).Decode(&resp); err != nil {
			t.Logf("Failed to decode upload response: %v", err)
			return false
		}

		imagePath, ok := resp["imagePath"]
		if !ok || imagePath == "" {
			t.Logf("Missing imagePath in response")
			return false
		}

		// Read the saved file from the uploads directory
		savedPath := filepath.Join(h.UploadsDir, imagePath)
		savedContent, err := os.ReadFile(savedPath)
		if err != nil {
			t.Logf("Failed to read saved file %s: %v", savedPath, err)
			return false
		}

		// Verify content matches exactly
		if !bytes.Equal(savedContent, content) {
			t.Logf("Content mismatch: uploaded %d bytes, saved %d bytes", len(content), len(savedContent))
			return false
		}

		return true
	}

	cfg := &quick.Config{MaxCount: 30}
	if err := quick.Check(f, cfg); err != nil {
		t.Fatalf("Property 9 failed: %v", err)
	}
}

// TestProperty10_ImageFilenameIsUUIDFormat verifies that for any upload,
// the returned filename matches the {uuid-v4}.{ext} pattern.
// **Validates: Requirements 5.1, 5.2, 5.5**
func TestProperty10_ImageFilenameIsUUIDFormat(t *testing.T) {
	_, router := setupImageHandler(t)

	// UUID v4 pattern: 8-4-4-4-12 hex chars with version 4 and variant bits
	uuidPattern := regexp.MustCompile(`^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}\.[a-z]+$`)

	extensions := []string{".jpg", ".png", ".webp", ".gif"}

	f := func(seed int64) bool {
		rng := rand.New(rand.NewSource(seed))

		// Generate random content (1-100 bytes)
		contentLen := rng.Intn(100) + 1
		content := make([]byte, contentLen)
		for i := range content {
			content[i] = byte(rng.Intn(256))
		}

		// Generate random filename with a random extension
		ext := extensions[rng.Intn(len(extensions))]
		filename := "upload_" + randomString(rng) + ext

		// Upload via POST multipart
		req := createMultipartRequest(t, "image", filename, content)
		w := httptest.NewRecorder()
		router.ServeHTTP(w, req)

		if w.Code != http.StatusCreated {
			t.Logf("Upload failed with status %d: %s", w.Code, w.Body.String())
			return false
		}

		var resp map[string]string
		if err := json.NewDecoder(w.Body).Decode(&resp); err != nil {
			t.Logf("Failed to decode upload response: %v", err)
			return false
		}

		imagePath, ok := resp["imagePath"]
		if !ok || imagePath == "" {
			t.Logf("Missing imagePath in response")
			return false
		}

		// Verify the filename matches UUID v4 format with extension
		if !uuidPattern.MatchString(imagePath) {
			t.Logf("imagePath %q does not match UUID v4 filename pattern", imagePath)
			return false
		}

		// Also verify the extension matches what was uploaded
		returnedExt := filepath.Ext(imagePath)
		if returnedExt != ext {
			t.Logf("Extension mismatch: expected %q, got %q", ext, returnedExt)
			return false
		}

		return true
	}

	cfg := &quick.Config{MaxCount: 30}
	if err := quick.Check(f, cfg); err != nil {
		t.Fatalf("Property 10 failed: %v", err)
	}
}
