package handlers

import (
	"bytes"
	"encoding/json"
	"image"
	"image/color"
	"image/png"
	"mime/multipart"
	"net/http"
	"net/http/httptest"
	"os"
	"path/filepath"
	"strings"
	"testing"

	authmw "gardrop-server/internal/middleware"
)

func makeTestPNG(t *testing.T, w, h int, c color.RGBA) []byte {
	t.Helper()
	img := image.NewNRGBA(image.Rect(0, 0, w, h))
	for y := 0; y < h; y++ {
		for x := 0; x < w; x++ {
			img.SetNRGBA(x, y, color.NRGBA{R: c.R, G: c.G, B: c.B, A: c.A})
		}
	}
	var buf bytes.Buffer
	if err := png.Encode(&buf, img); err != nil {
		t.Fatalf("encode png: %v", err)
	}
	return buf.Bytes()
}

func TestUploadImage_CompressesAndCreatesThumb(t *testing.T) {
	dir := t.TempDir()
	h := New(nil, dir, nil)

	pngBytes := makeTestPNG(t, 1600, 1200, color.RGBA{R: 181, G: 101, B: 77, A: 255})

	var body bytes.Buffer
	writer := multipart.NewWriter(&body)
	part, err := writer.CreateFormFile("image", "camera_photo.png")
	if err != nil {
		t.Fatalf("create form file: %v", err)
	}
	if _, err := part.Write(pngBytes); err != nil {
		t.Fatalf("write form file: %v", err)
	}
	writer.Close()

	req := httptest.NewRequest(http.MethodPost, "/api/images/upload", &body)
	req.Header.Set("Content-Type", writer.FormDataContentType())
	rec := httptest.NewRecorder()

	h.UploadImage(rec, req)

	if rec.Code != http.StatusCreated {
		t.Fatalf("expected 201, got %d: %s", rec.Code, rec.Body.String())
	}

	var resp map[string]string
	if err := json.Unmarshal(rec.Body.Bytes(), &resp); err != nil {
		t.Fatalf("unmarshal response: %v", err)
	}
	imagePath := resp["imagePath"]
	if filepath.Ext(imagePath) != ".jpg" {
		t.Fatalf("expected compressed .jpg extension, got %q", imagePath)
	}

	fullData, err := os.ReadFile(filepath.Join(dir, imagePath))
	if err != nil {
		t.Fatalf("read full image: %v", err)
	}
	fullCfg, _, err := image.DecodeConfig(bytes.NewReader(fullData))
	if err != nil {
		t.Fatalf("decode full config: %v", err)
	}
	if fullCfg.Width > fullImageMaxDim || fullCfg.Height > fullImageMaxDim {
		t.Fatalf("expected full image <= %d, got %dx%d", fullImageMaxDim, fullCfg.Width, fullCfg.Height)
	}

	thumbData, err := os.ReadFile(filepath.Join(dir, "thumb_"+imagePath))
	if err != nil {
		t.Fatalf("expected pre-generated thumbnail: %v", err)
	}
	thumbCfg, _, err := image.DecodeConfig(bytes.NewReader(thumbData))
	if err != nil {
		t.Fatalf("decode thumb config: %v", err)
	}
	if thumbCfg.Width > thumbMaxDim || thumbCfg.Height > thumbMaxDim {
		t.Fatalf("expected thumb <= %d, got %dx%d", thumbMaxDim, thumbCfg.Width, thumbCfg.Height)
	}
}

func TestEnsureThumbnail_ExistingAndLazy(t *testing.T) {
	dir := t.TempDir()
	pngBytes := makeTestPNG(t, 800, 600, color.RGBA{R: 0, G: 0, B: 0, A: 0})
	saved, err := saveCompressedAndThumb(dir, ".png", pngBytes)
	if err != nil {
		t.Fatalf("saveCompressedAndThumb: %v", err)
	}

	// Verify transparent PNG flattened onto warm Studio Stone (#EDEBE8).
	fullBytes, err := os.ReadFile(filepath.Join(dir, saved))
	if err != nil {
		t.Fatalf("read saved: %v", err)
	}
	fullImg, _, err := image.Decode(bytes.NewReader(fullBytes))
	if err != nil {
		t.Fatalf("decode saved: %v", err)
	}
	r, g, b, _ := fullImg.At(10, 10).RGBA()
	if absDiff(r>>8, 237) > 6 || absDiff(g>>8, 235) > 6 || absDiff(b>>8, 232) > 6 {
		t.Fatalf("expected warm #EDEBE8 matte, got rgb(%d,%d,%d)", r>>8, g>>8, b>>8)
	}

	// Existing thumbnail served
	got, ok := EnsureThumbnail(dir, saved)
	if !ok || len(got) == 0 {
		t.Fatalf("expected existing thumbnail")
	}

	// Delete thumbnail and verify lazy regeneration
	if err := os.Remove(filepath.Join(dir, "thumb_"+saved)); err != nil {
		t.Fatalf("remove thumb: %v", err)
	}
	lazy, ok := EnsureThumbnail(dir, saved)
	if !ok || len(lazy) == 0 {
		t.Fatalf("expected lazy thumbnail generation")
	}
	if _, err := os.Stat(filepath.Join(dir, "thumb_"+saved)); err != nil {
		t.Fatalf("expected lazy thumbnail written to disk: %v", err)
	}
}

func absDiff(a, b uint32) uint32 {
	if a > b {
		return a - b
	}
	return b - a
}

func TestSafeRelUploadPathAndResolve(t *testing.T) {
	validCases := []struct {
		in    string
		want  string
		thumb string
	}{
		{"abc-123.jpg", "abc-123.jpg", "thumb_abc-123.jpg"},
		{"/abc-123.jpg", "abc-123.jpg", "thumb_abc-123.jpg"},
		{"users/uid_01-AB/photo.jpg", "users/uid_01-AB/photo.jpg", "users/uid_01-AB/thumb_photo.jpg"},
		{"/users/fb123/photo.jpg", "users/fb123/photo.jpg", "users/fb123/thumb_photo.jpg"},
	}
	dir := t.TempDir()
	for _, tc := range validCases {
		got, ok := SafeRelUploadPath(tc.in)
		if !ok || got != tc.want {
			t.Fatalf("SafeRelUploadPath(%q) = (%q, %v), want (%q, true)", tc.in, got, ok, tc.want)
		}
		if tr := ThumbRelPath(got); tr != tc.thumb {
			t.Fatalf("ThumbRelPath(%q) = %q, want %q", got, tr, tc.thumb)
		}
		full, rel, ok := ResolveUploadPath(dir, tc.in)
		if !ok || rel != tc.want || !strings.HasPrefix(full, filepath.Clean(dir)+string(filepath.Separator)) {
			t.Fatalf("ResolveUploadPath(%q) failed: full=%q rel=%q ok=%v", tc.in, full, rel, ok)
		}
	}

	invalidCases := []string{
		"",
		".",
		"..",
		"../secret.jpg",
		"users/../secret.jpg",
		"users/uid1/../../etc/passwd",
		"users/uid1/nested/photo.jpg",
		"users/bad.owner/photo.jpg",
		"other/uid1/photo.jpg",
		`users\uid1\photo.jpg`,
		"/etc/passwd",
	}
	for _, raw := range invalidCases {
		if got, ok := SafeRelUploadPath(raw); ok {
			t.Fatalf("expected SafeRelUploadPath(%q) rejected, got %q", raw, got)
		}
		if _, _, ok := ResolveUploadPath(dir, raw); ok {
			t.Fatalf("expected ResolveUploadPath(%q) rejected", raw)
		}
	}
}

func TestUploadImage_UserScopedPathAndLazyThumb(t *testing.T) {
	dir := t.TempDir()
	h := New(nil, dir, nil)
	pngBytes := makeTestPNG(t, 600, 400, color.RGBA{R: 120, G: 90, B: 70, A: 255})

	var body bytes.Buffer
	writer := multipart.NewWriter(&body)
	part, err := writer.CreateFormFile("image", "scarf.png")
	if err != nil {
		t.Fatalf("create form file: %v", err)
	}
	if _, err := part.Write(pngBytes); err != nil {
		t.Fatalf("write form file: %v", err)
	}
	writer.Close()

	req := httptest.NewRequest(http.MethodPost, "/api/images/upload", &body)
	req.Header.Set("Content-Type", writer.FormDataContentType())
	req = req.WithContext(authmw.WithUser(req.Context(), "uid_user_77"))
	rec := httptest.NewRecorder()

	h.UploadImage(rec, req)
	if rec.Code != http.StatusCreated {
		t.Fatalf("expected 201, got %d: %s", rec.Code, rec.Body.String())
	}

	var resp map[string]string
	if err := json.Unmarshal(rec.Body.Bytes(), &resp); err != nil {
		t.Fatalf("unmarshal: %v", err)
	}
	imagePath := resp["imagePath"]
	if !strings.HasPrefix(imagePath, "users/uid_user_77/") || !strings.HasSuffix(imagePath, ".jpg") {
		t.Fatalf("expected user-scoped .jpg path, got %q", imagePath)
	}
	thumbFull := filepath.Join(dir, filepath.FromSlash(ThumbRelPath(imagePath)))
	if _, err := os.Stat(thumbFull); err != nil {
		t.Fatalf("expected user-scoped thumbnail at %s: %v", thumbFull, err)
	}

	// Remove thumb and verify lazy regeneration on user-scoped path.
	os.Remove(thumbFull)
	lazy, ok := EnsureThumbnail(dir, imagePath)
	if !ok || len(lazy) == 0 {
		t.Fatalf("expected lazy thumbnail for user-scoped path %q", imagePath)
	}
	if _, err := os.Stat(thumbFull); err != nil {
		t.Fatalf("expected regenerated thumbnail at %s: %v", thumbFull, err)
	}
}
