package handlers

import (
	"bytes"
	"image"
	"image/color"
	"image/png"
	"net/http"
	"net/http/httptest"
	"os"
	"path/filepath"
	"strings"
	"testing"

	"gardrop-server/internal/ai"
)

func TestExtractMetaContent_AttributeOrderAndQuotes(t *testing.T) {
	htmlDoc := `
	<html><head>
		<meta property="og:title" content="Keten &amp; Pamuk Gömlek">
		<meta content='Zara&#39;dan Blazer' name='twitter:title'>
		<meta CONTENT="content önce geliyor" PROPERTY="OG:DESCRIPTION">
		<meta content="fallback desc" name="description">
	</head></html>`

	if got := extractMetaContent(htmlDoc, "og:title", "twitter:title"); got != "Keten & Pamuk Gömlek" {
		t.Fatalf("expected decoded og:title, got %q", got)
	}
	if got := extractMetaContent(htmlDoc, "twitter:title"); got != "Zara'dan Blazer" {
		t.Fatalf("expected single-quoted twitter:title, got %q", got)
	}
	if got := extractMetaContent(htmlDoc, "og:description", "description"); got != "content önce geliyor" {
		t.Fatalf("expected reversed/uppercase og:description, got %q", got)
	}
	if got := extractMetaContent(htmlDoc, "missing:key"); got != "" {
		t.Fatalf("expected empty string for missing key, got %q", got)
	}
}

func TestExtractProductImageURL_Fallbacks(t *testing.T) {
	cases := []struct {
		name string
		html string
		want string
	}{
		{
			name: "og:image wins over twitter:image even when later",
			html: `<meta name="twitter:image" content="https://cdn.example.com/tw.jpg"><meta content="https://cdn.example.com/og.jpg" property="og:image">`,
			want: "https://cdn.example.com/og.jpg",
		},
		{
			name: "og:image:secure_url",
			html: `<meta property='og:image:secure_url' content='https://cdn.example.com/sec.jpg'>`,
			want: "https://cdn.example.com/sec.jpg",
		},
		{
			name: "twitter:image fallback",
			html: `<meta content="https://cdn.example.com/tw.jpg" name="twitter:image">`,
			want: "https://cdn.example.com/tw.jpg",
		},
		{
			name: "JSON-LD string image",
			html: `<script type="application/ld+json">{"@type":"Product","image":"https://cdn.example.com/ld1.jpg"}</script>`,
			want: "https://cdn.example.com/ld1.jpg",
		},
		{
			name: "JSON-LD array image",
			html: `<script type="application/ld+json">{"@type":"Product","image":["https://cdn.example.com/ld2.jpg","https://cdn.example.com/ld3.jpg"]}</script>`,
			want: "https://cdn.example.com/ld2.jpg",
		},
		{
			name: "none found",
			html: `<html><head><title>Empty</title></head></html>`,
			want: "",
		},
	}

	for _, tc := range cases {
		t.Run(tc.name, func(t *testing.T) {
			if got := extractProductImageURL(tc.html); got != tc.want {
				t.Fatalf("got %q, want %q", got, tc.want)
			}
		})
	}
}

func makeScrapeTestPNG(t *testing.T) []byte {
	t.Helper()
	img := image.NewRGBA(image.Rect(0, 0, 64, 64))
	for y := 0; y < 64; y++ {
		for x := 0; x < 64; x++ {
			img.SetRGBA(x, y, color.RGBA{
				R: uint8((x * 7) % 256),
				G: uint8((y * 9) % 256),
				B: uint8(((x ^ y) * 13) % 256),
				A: 255,
			})
		}
	}
	var buf bytes.Buffer
	if err := png.Encode(&buf, img); err != nil {
		t.Fatalf("encode png: %v", err)
	}
	if buf.Len() < 256 {
		t.Fatalf("expected test PNG >= 256 bytes, got %d", buf.Len())
	}
	return buf.Bytes()
}

func TestDownloadImageToUploads_SavesCompressedAndThumb(t *testing.T) {
	pngBytes := makeScrapeTestPNG(t)
	srv := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		switch r.URL.Path {
		case "/ok.png":
			w.Header().Set("Content-Type", "image/png")
			_, _ = w.Write(pngBytes)
		case "/text":
			w.Header().Set("Content-Type", "text/plain")
			_, _ = w.Write([]byte(strings.Repeat("not an image ", 30)))
		default:
			http.NotFound(w, r)
		}
	}))
	defer srv.Close()

	uploadsDir := t.TempDir()
	h := &Handler{uploadsDir: uploadsDir}
	req := httptest.NewRequest(http.MethodPost, "/api/ai/scrape-wishlist", nil)

	filename := h.downloadImageToUploads(req, srv.Client(), srv.URL+"/ok.png")
	if !strings.HasSuffix(filename, ".jpg") {
		t.Fatalf("expected compressed .jpg filename, got %q", filename)
	}
	if _, err := os.Stat(filepath.Join(uploadsDir, filename)); err != nil {
		t.Fatalf("expected full image on disk: %v", err)
	}
	if _, err := os.Stat(filepath.Join(uploadsDir, "thumb_"+filename)); err != nil {
		t.Fatalf("expected thumbnail on disk: %v", err)
	}

	if got := h.downloadImageToUploads(req, srv.Client(), srv.URL+"/missing"); got != "" {
		t.Fatalf("expected empty filename on 404, got %q", got)
	}
	if got := h.downloadImageToUploads(req, srv.Client(), srv.URL+"/text"); got != "" {
		t.Fatalf("expected empty filename on non-image, got %q", got)
	}
}

func TestAIScrapeWishlist_ValidationErrors(t *testing.T) {
	t.Setenv("GEMINI_API_KEY", "test-key")
	h := &Handler{
		gemini:     ai.NewGeminiClient(),
		uploadsDir: t.TempDir(),
	}

	cases := []struct {
		name string
		body string
	}{
		{name: "invalid scheme", body: `{"url":"ftp://example.com/item"}`},
		{name: "empty body", body: `{}`},
	}

	for _, tc := range cases {
		t.Run(tc.name, func(t *testing.T) {
			req := httptest.NewRequest(http.MethodPost, "/api/ai/scrape-wishlist", strings.NewReader(tc.body))
			rec := httptest.NewRecorder()
			h.AIScrapeWishlist(rec, req)
			if rec.Code != http.StatusBadRequest {
				t.Fatalf("got status %d (%q), want %d", rec.Code, rec.Body.String(), http.StatusBadRequest)
			}
		})
	}
}
