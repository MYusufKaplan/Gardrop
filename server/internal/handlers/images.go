package handlers

import (
	"bytes"
	"encoding/json"
	"fmt"
	"image"
	"image/color"
	"image/jpeg"
	_ "image/png"
	"io"
	"math"
	"net/http"
	"os"
	"path/filepath"
	"strings"

	"github.com/google/uuid"
)

const (
	fullImageMaxDim = 1200
	fullImageQual   = 82
	thumbMaxDim     = 320
	thumbQual       = 78
)

// resizeImage performs a clean bilinear resize preserving aspect ratio.
// Returns src unchanged if both dimensions are already <= maxDim.
func resizeImage(src image.Image, maxDim int) image.Image {
	b := src.Bounds()
	srcW, srcH := b.Dx(), b.Dy()
	if srcW <= 0 || srcH <= 0 || (srcW <= maxDim && srcH <= maxDim) {
		return src
	}

	var dstW, dstH int
	if srcW >= srcH {
		dstW = maxDim
		dstH = int(math.Round(float64(srcH) * float64(maxDim) / float64(srcW)))
	} else {
		dstH = maxDim
		dstW = int(math.Round(float64(srcW) * float64(maxDim) / float64(srcH)))
	}
	if dstW < 1 {
		dstW = 1
	}
	if dstH < 1 {
		dstH = 1
	}

	dst := image.NewRGBA(image.Rect(0, 0, dstW, dstH))
	xRatio := float64(srcW-1) / math.Max(1, float64(dstW-1))
	yRatio := float64(srcH-1) / math.Max(1, float64(dstH-1))

	for y := 0; y < dstH; y++ {
		sy := float64(y) * yRatio
		y0 := int(sy)
		y1 := y0 + 1
		if y1 >= srcH {
			y1 = srcH - 1
		}
		wy := sy - float64(y0)

		for x := 0; x < dstW; x++ {
			sx := float64(x) * xRatio
			x0 := int(sx)
			x1 := x0 + 1
			if x1 >= srcW {
				x1 = srcW - 1
			}
			wx := sx - float64(x0)

			c00 := color.RGBAModel.Convert(src.At(b.Min.X+x0, b.Min.Y+y0)).(color.RGBA)
			c10 := color.RGBAModel.Convert(src.At(b.Min.X+x1, b.Min.Y+y0)).(color.RGBA)
			c01 := color.RGBAModel.Convert(src.At(b.Min.X+x0, b.Min.Y+y1)).(color.RGBA)
			c11 := color.RGBAModel.Convert(src.At(b.Min.X+x1, b.Min.Y+y1)).(color.RGBA)

			interp := func(v00, v10, v01, v11 uint8) uint8 {
				top := float64(v00)*(1-wx) + float64(v10)*wx
				bot := float64(v01)*(1-wx) + float64(v11)*wx
				return uint8(math.Round(top*(1-wy) + bot*wy))
			}

			// Flatten transparent PNGs onto light studio neutral so JPEG looks crisp
			a := interp(c00.A, c10.A, c01.A, c11.A)
			r := interp(c00.R, c10.R, c01.R, c11.R)
			g := interp(c00.G, c10.G, c01.G, c11.G)
			bl := interp(c00.B, c10.B, c01.B, c11.B)
			if a < 255 {
				af := float64(a) / 255.0
				r = uint8(math.Round(float64(r)*af + 246*(1-af)))
				g = uint8(math.Round(float64(g)*af + 245*(1-af)))
				bl = uint8(math.Round(float64(bl)*af + 248*(1-af)))
			}
			dst.SetRGBA(x, y, color.RGBA{R: r, G: g, B: bl, A: 255})
		}
	}
	return dst
}

func flattenForJPEG(src image.Image) image.Image {
	b := src.Bounds()
	dst := image.NewRGBA(image.Rect(0, 0, b.Dx(), b.Dy()))
	for y := 0; y < b.Dy(); y++ {
		for x := 0; x < b.Dx(); x++ {
			c := color.RGBAModel.Convert(src.At(b.Min.X+x, b.Min.Y+y)).(color.RGBA)
			if c.A < 255 {
				af := float64(c.A) / 255.0
				c.R = uint8(math.Round(float64(c.R)*af + 246*(1-af)))
				c.G = uint8(math.Round(float64(c.G)*af + 245*(1-af)))
				c.B = uint8(math.Round(float64(c.B)*af + 248*(1-af)))
				c.A = 255
			}
			dst.SetRGBA(x, y, c)
		}
	}
	return dst
}

func encodeJPEG(img image.Image, quality int) ([]byte, error) {
	var buf bytes.Buffer
	if err := jpeg.Encode(&buf, flattenForJPEG(img), &jpeg.Options{Quality: quality}); err != nil {
		return nil, err
	}
	return buf.Bytes(), nil
}

// normalizeInMemoryImage decodes and resizes JPEG/PNG images to JPEG in memory.
// If decoding fails (e.g. WebP/HEIC without a registered decoder), returns raw bytes and detected MIME type.
func normalizeInMemoryImage(raw []byte, maxDim, quality int) ([]byte, string) {
	src, _, err := image.Decode(bytes.NewReader(raw))
	if err == nil {
		if encoded, encErr := encodeJPEG(resizeImage(src, maxDim), quality); encErr == nil {
			return encoded, "image/jpeg"
		}
	}
	mime := http.DetectContentType(raw)
	if !strings.HasPrefix(mime, "image/") {
		mime = "image/jpeg"
	}
	return raw, mime
}

// saveCompressedAndThumb decodes JPEG/PNG, writes max 1200px JPEG and max 320px thumb_*.jpg.
// If decoding fails (e.g. WebP/HEIC), saves raw bytes untouched with original extension.
func saveCompressedAndThumb(uploadsDir, rawExt string, raw []byte) (string, error) {
	if rawExt == "" {
		rawExt = ".jpg"
	}
	src, _, err := image.Decode(bytes.NewReader(raw))
	if err != nil {
		filename := uuid.New().String() + rawExt
		if writeErr := os.WriteFile(filepath.Join(uploadsDir, filename), raw, 0o644); writeErr != nil {
			return "", writeErr
		}
		return filename, nil
	}

	filename := uuid.New().String() + ".jpg"
	fullImg := resizeImage(src, fullImageMaxDim)
	fullBytes, encErr := encodeJPEG(fullImg, fullImageQual)
	if encErr != nil {
		return "", encErr
	}
	if err := os.WriteFile(filepath.Join(uploadsDir, filename), fullBytes, 0o644); err != nil {
		return "", err
	}

	// Best-effort thumbnail
	if thumbBytes, tErr := encodeJPEG(resizeImage(src, thumbMaxDim), thumbQual); tErr == nil {
		_ = os.WriteFile(filepath.Join(uploadsDir, "thumb_"+filename), thumbBytes, 0o644)
	}
	return filename, nil
}

// EnsureThumbnail returns cached thumb_<cleanName> bytes, generating lazily if missing.
func EnsureThumbnail(uploadsDir, cleanName string) ([]byte, bool) {
	cleanName = filepath.Base(strings.TrimSpace(cleanName))
	if cleanName == "" || cleanName == "." || cleanName == ".." || strings.HasPrefix(cleanName, "thumb_") {
		return nil, false
	}
	thumbPath := filepath.Join(uploadsDir, "thumb_"+cleanName)
	if data, err := os.ReadFile(thumbPath); err == nil && len(data) > 0 {
		return data, true
	}

	origBytes, err := os.ReadFile(filepath.Join(uploadsDir, cleanName))
	if err != nil {
		return nil, false
	}
	src, _, decErr := image.Decode(bytes.NewReader(origBytes))
	if decErr != nil {
		return nil, false
	}
	thumbBytes, encErr := encodeJPEG(resizeImage(src, thumbMaxDim), thumbQual)
	if encErr != nil {
		return nil, false
	}
	_ = os.WriteFile(thumbPath, thumbBytes, 0o644)
	return thumbBytes, true
}

func (h *Handler) UploadImage(w http.ResponseWriter, r *http.Request) {
	// Max 50MB
	r.ParseMultipartForm(50 << 20)

	file, header, err := r.FormFile("image")
	if err != nil {
		http.Error(w, "No image file provided", http.StatusBadRequest)
		return
	}
	defer file.Close()

	raw, err := io.ReadAll(io.LimitReader(file, 30<<20))
	if err != nil {
		http.Error(w, fmt.Sprintf("Failed to read file: %v", err), http.StatusInternalServerError)
		return
	}

	ext := strings.ToLower(filepath.Ext(header.Filename))
	if ext == "" {
		ext = ".jpg"
	}
	imagePath := uuid.New().String() + ext
	if err := os.WriteFile(filepath.Join(h.uploadsDir, imagePath), raw, 0o644); err != nil {
		http.Error(w, fmt.Sprintf("Failed to save file: %v", err), http.StatusInternalServerError)
		return
	}

	w.Header().Set("Content-Type", "application/json")
	w.WriteHeader(http.StatusCreated)
	json.NewEncoder(w).Encode(map[string]string{
		"imagePath": imagePath,
		"url":       "/uploads/" + imagePath,
	})
}
