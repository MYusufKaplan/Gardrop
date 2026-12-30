package handlers

import (
	"bytes"
	"image"
	"image/color"
	"image/jpeg"
	"image/png"
	"os"
	"path/filepath"
	"strings"
	"testing"
)

func makeTest2x2PNG(t *testing.T, w, h int) []byte {
	t.Helper()
	img := image.NewRGBA(image.Rect(0, 0, w, h))
	halfW, halfH := w/2, h/2
	colors := [4]color.RGBA{
		{255, 0, 0, 255},   // top-left: red
		{0, 255, 0, 255},   // top-right: green
		{0, 0, 255, 255},   // bottom-left: blue
		{255, 255, 0, 255}, // bottom-right: yellow
	}
	for y := 0; y < h; y++ {
		for x := 0; x < w; x++ {
			idx := 0
			if x >= halfW {
				idx += 1
			}
			if y >= halfH {
				idx += 2
			}
			img.SetRGBA(x, y, colors[idx])
		}
	}
	var buf bytes.Buffer
	if err := png.Encode(&buf, img); err != nil {
		t.Fatalf("encode png: %v", err)
	}
	return buf.Bytes()
}

func TestSlice2x2GridToJPEG(t *testing.T) {
	raw := makeTest2x2PNG(t, 896, 1200)
	views, err := slice2x2GridToJPEG(raw)
	if err != nil {
		t.Fatalf("slice2x2GridToJPEG failed: %v", err)
	}

	// Verify dominant color of each quadrant matches (1,1), (1,2), (2,1), (2,2)
	expectedRGB := [4][3]int{
		{255, 0, 0},   // front (top-left)
		{0, 255, 0},   // right (top-right)
		{0, 0, 255},   // back (bottom-left)
		{255, 255, 0}, // left (bottom-right)
	}
	for i, vb := range views {
		decoded, err := jpeg.Decode(bytes.NewReader(vb))
		if err != nil {
			t.Fatalf("decode view %d: %v", i, err)
		}
		b := decoded.Bounds()
		if b.Dx() < 400 || b.Dy() < 550 {
			t.Fatalf("unexpected view %d dimensions: %dx%d", i, b.Dx(), b.Dy())
		}
		r, g, bl, _ := decoded.At(b.Min.X+b.Dx()/2, b.Min.Y+b.Dy()/2).RGBA()
		ri, gi, bi := int(r>>8), int(g>>8), int(bl>>8)
		er, eg, eb := expectedRGB[i][0], expectedRGB[i][1], expectedRGB[i][2]
		if absInt(ri-er) > 25 || absInt(gi-eg) > 25 || absInt(bi-eb) > 25 {
			t.Fatalf("view %d color mismatch: got (%d,%d,%d), want ~(%d,%d,%d)", i, ri, gi, bi, er, eg, eb)
		}
	}
}

func TestSaveMannequinViewsForOwner(t *testing.T) {
	dir := t.TempDir()
	raw := makeTest2x2PNG(t, 200, 300)
	views, err := slice2x2GridToJPEG(raw)
	if err != nil {
		t.Fatalf("slice: %v", err)
	}

	primary, all, err := saveMannequinViewsForOwner(dir, "owner123", views)
	if err != nil {
		t.Fatalf("saveMannequinViewsForOwner: %v", err)
	}
	if !strings.HasPrefix(primary, "users/owner123/") || !strings.HasSuffix(primary, "_4v.jpg") {
		t.Fatalf("unexpected primary path: %q", primary)
	}
	base := strings.TrimSuffix(primary, ".jpg")
	wantSuffixes := []string{".jpg", "_v1.jpg", "_v2.jpg", "_v3.jpg"}
	for i, p := range all {
		if p != base+wantSuffixes[i] {
			t.Fatalf("view %d path mismatch: got %q, want %q", i, p, base+wantSuffixes[i])
		}
		full := filepath.Join(dir, filepath.FromSlash(p))
		if info, statErr := os.Stat(full); statErr != nil || info.Size() == 0 {
			t.Fatalf("view %d missing or empty at %s: %v", i, full, statErr)
		}
	}
}

func absInt(v int) int {
	if v < 0 {
		return -v
	}
	return v
}
