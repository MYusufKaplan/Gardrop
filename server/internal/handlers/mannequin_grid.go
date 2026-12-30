package handlers

import (
	"bytes"
	"fmt"
	"image"
	"image/draw"
	"image/jpeg"
	_ "image/png"
	"os"
	"path/filepath"
	"strings"

	"github.com/google/uuid"
)

// slice2x2GridToJPEG decodes a PNG or JPEG 2x2 turnaround sheet and slices it
// into 4 individual portrait JPEG frames in clockwise order:
//   [0] = top-left (Front 0°)
//   [1] = top-right (Right profile 90°)
//   [2] = bottom-left (Back 180°)
//   [3] = bottom-right (Left profile 270°)
//
// A small 1% trim is applied to the inner cell boundaries to remove any faint
// divider seam if the model introduces one.
func slice2x2GridToJPEG(raw []byte) ([4][]byte, error) {
	var out [4][]byte
	img, _, err := image.Decode(bytes.NewReader(raw))
	if err != nil {
		return out, fmt.Errorf("decode 2x2 mannequin image: %w", err)
	}
	b := img.Bounds()
	w := b.Dx()
	h := b.Dy()
	if w < 16 || h < 16 {
		return out, fmt.Errorf("2x2 mannequin image too small: %dx%d", w, h)
	}

	halfW := w / 2
	halfH := h / 2
	padX := halfW / 100 // ~1% inner seam trim
	padY := halfH / 100

	rects := [4]image.Rectangle{
		image.Rect(b.Min.X, b.Min.Y, b.Min.X+halfW-padX, b.Min.Y+halfH-padY),               // (1,1) Front 0°
		image.Rect(b.Min.X+halfW+padX, b.Min.Y, b.Max.X, b.Min.Y+halfH-padY),               // (1,2) Right 90°
		image.Rect(b.Min.X, b.Min.Y+halfH+padY, b.Min.X+halfW-padX, b.Max.Y),               // (2,1) Back 180°
		image.Rect(b.Min.X+halfW+padX, b.Min.Y+halfH+padY, b.Max.X, b.Max.Y),               // (2,2) Left 270°
	}

	for i, r := range rects {
		dst := image.NewRGBA(image.Rect(0, 0, r.Dx(), r.Dy()))
		draw.Draw(dst, dst.Bounds(), img, r.Min, draw.Src)
		var buf bytes.Buffer
		if err := jpeg.Encode(&buf, dst, &jpeg.Options{Quality: 90}); err != nil {
			return out, fmt.Errorf("encode quadrant %d: %w", i, err)
		}
		out[i] = buf.Bytes()
	}
	return out, nil
}

// saveMannequinViewsForOwner persists 4 sliced 2x2 mannequin frames under the
// owner's upload directory using a zero-migration filename convention:
//   <uuid>_4v.jpg      -> Front (0°), returned as primary imagePath
//   <uuid>_4v_v1.jpg   -> Right (90°)
//   <uuid>_4v_v2.jpg   -> Back (180°)
//   <uuid>_4v_v3.jpg   -> Left (270°)
func saveMannequinViewsForOwner(uploadsDir, owner string, views [4][]byte) (string, [4]string, error) {
	var paths [4]string
	owner = strings.TrimSpace(owner)
	targetDir := uploadsDir
	relPrefix := ""
	if owner != "" {
		if !isValidOwnerSegment(owner) {
			return "", paths, fmt.Errorf("invalid owner segment")
		}
		targetDir = filepath.Join(uploadsDir, "users", owner)
		if err := os.MkdirAll(targetDir, 0o755); err != nil {
			return "", paths, err
		}
		relPrefix = "users/" + owner + "/"
	}

	base := uuid.New().String() + "_4v"
	names := [4]string{
		base + ".jpg",
		base + "_v1.jpg",
		base + "_v2.jpg",
		base + "_v3.jpg",
	}

	for i, name := range names {
		if err := os.WriteFile(filepath.Join(targetDir, name), views[i], 0o644); err != nil {
			for j := 0; j < i; j++ {
				_ = os.Remove(filepath.Join(targetDir, names[j]))
			}
			return "", paths, err
		}
		paths[i] = relPrefix + name
	}
	return paths[0], paths, nil
}
