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
	"path"
	"path/filepath"
	"regexp"
	"strings"

	authmw "gardrop-server/internal/middleware"

	"github.com/google/uuid"
)

var validOwnerSegRe = regexp.MustCompile(`^[A-Za-z0-9_-]{1,128}$`)

func isValidOwnerSegment(owner string) bool {
	return validOwnerSegRe.MatchString(owner)
}

// SafeRelUploadPath validates an upload path relative to uploadsDir.
// It accepts either a legacy flat "<filename>" or a user-scoped "users/<uid>/<filename>",
// rejecting traversal (".."), absolute paths, backslashes, or deeper nesting.
func SafeRelUploadPath(raw string) (string, bool) {
	p := strings.TrimSpace(raw)
	if p == "" || strings.Contains(p, "\\") || strings.ContainsRune(p, 0) {
		return "", false
	}
	p = strings.TrimPrefix(p, "/")
	if p == "" {
		return "", false
	}
	segs := strings.Split(p, "/")
	switch len(segs) {
	case 1:
		name := segs[0]
		if name == "" || name == "." || name == ".." {
			return "", false
		}
		return name, true
	case 3:
		if segs[0] != "users" || !isValidOwnerSegment(segs[1]) {
			return "", false
		}
		name := segs[2]
		if name == "" || name == "." || name == ".." {
			return "", false
		}
		return "users/" + segs[1] + "/" + name, true
	default:
		return "", false
	}
}

// ResolveUploadPath resolves a validated relative upload path inside uploadsDir.
func ResolveUploadPath(uploadsDir, raw string) (fullPath string, relPath string, ok bool) {
	rel, valid := SafeRelUploadPath(raw)
	if !valid {
		return "", "", false
	}
	root := filepath.Clean(uploadsDir)
	full := filepath.Join(root, filepath.FromSlash(rel))
	if !strings.HasPrefix(full, root+string(filepath.Separator)) {
		return "", "", false
	}
	return full, rel, true
}

// ThumbRelPath returns the thumbnail relative path in the same directory as relPath.
func ThumbRelPath(relPath string) string {
	dir := path.Dir(relPath)
	base := path.Base(relPath)
	if dir == "." || dir == "/" || dir == "" {
		return "thumb_" + base
	}
	return dir + "/thumb_" + base
}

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

			// Flatten transparent PNGs onto warm Studio Stone (#EDEBE8) so cutouts match Gardrop wells
			a := interp(c00.A, c10.A, c01.A, c11.A)
			r := interp(c00.R, c10.R, c01.R, c11.R)
			g := interp(c00.G, c10.G, c01.G, c11.G)
			bl := interp(c00.B, c10.B, c01.B, c11.B)
			if a < 255 {
				af := float64(a) / 255.0
				r = uint8(math.Round(float64(r)*af + 237*(1-af)))
				g = uint8(math.Round(float64(g)*af + 235*(1-af)))
				bl = uint8(math.Round(float64(bl)*af + 232*(1-af)))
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
				c.R = uint8(math.Round(float64(c.R)*af + 237*(1-af)))
				c.G = uint8(math.Round(float64(c.G)*af + 235*(1-af)))
				c.B = uint8(math.Round(float64(c.B)*af + 232*(1-af)))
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

// saveCompressedAndThumb decodes JPEG/PNG, writes max 1200px JPEG and max 320px thumb_*.jpg
// into uploadsDir root (legacy flat layout).
func saveCompressedAndThumb(uploadsDir, rawExt string, raw []byte) (string, error) {
	return saveCompressedAndThumbForOwner(uploadsDir, "", rawExt, raw)
}

// saveCompressedAndThumbForOwner writes compressed image + thumbnail into
// users/<owner>/<uuid>.jpg when owner is a valid identifier, or flat when owner is empty.
func saveCompressedAndThumbForOwner(uploadsDir, owner, rawExt string, raw []byte) (string, error) {
	if rawExt == "" {
		rawExt = ".jpg"
	}
	owner = strings.TrimSpace(owner)
	targetDir := uploadsDir
	relPrefix := ""
	if owner != "" {
		if !isValidOwnerSegment(owner) {
			return "", fmt.Errorf("invalid owner segment")
		}
		targetDir = filepath.Join(uploadsDir, "users", owner)
		if err := os.MkdirAll(targetDir, 0o755); err != nil {
			return "", err
		}
		relPrefix = "users/" + owner + "/"
	}

	src, _, err := image.Decode(bytes.NewReader(raw))
	if err != nil {
		filename := uuid.New().String() + rawExt
		if writeErr := os.WriteFile(filepath.Join(targetDir, filename), raw, 0o644); writeErr != nil {
			return "", writeErr
		}
		return relPrefix + filename, nil
	}

	filename := uuid.New().String() + ".jpg"
	fullImg := resizeImage(src, fullImageMaxDim)
	fullBytes, encErr := encodeJPEG(fullImg, fullImageQual)
	if encErr != nil {
		return "", encErr
	}
	if err := os.WriteFile(filepath.Join(targetDir, filename), fullBytes, 0o644); err != nil {
		return "", err
	}

	// Best-effort thumbnail
	if thumbBytes, tErr := encodeJPEG(resizeImage(src, thumbMaxDim), thumbQual); tErr == nil {
		_ = os.WriteFile(filepath.Join(targetDir, "thumb_"+filename), thumbBytes, 0o644)
	}
	return relPrefix + filename, nil
}

// saveRawUploadForOwner writes raw bytes (e.g. AI touch-up or mannequin outputs)
// under users/<owner>/<uuid><ext> when owner is valid, or flat when owner is empty.
func saveRawUploadForOwner(uploadsDir, owner, ext string, raw []byte) (string, error) {
	if ext == "" {
		ext = ".jpg"
	}
	owner = strings.TrimSpace(owner)
	targetDir := uploadsDir
	relPrefix := ""
	if owner != "" {
		if !isValidOwnerSegment(owner) {
			return "", fmt.Errorf("invalid owner segment")
		}
		targetDir = filepath.Join(uploadsDir, "users", owner)
		if err := os.MkdirAll(targetDir, 0o755); err != nil {
			return "", err
		}
		relPrefix = "users/" + owner + "/"
	}
	filename := uuid.New().String() + ext
	if err := os.WriteFile(filepath.Join(targetDir, filename), raw, 0o644); err != nil {
		return "", err
	}
	return relPrefix + filename, nil
}

// EnsureThumbnail returns cached thumb_* bytes for a legacy flat or users/<uid>/<file> path,
// generating lazily if missing.
func EnsureThumbnail(uploadsDir, rawPath string) ([]byte, bool) {
	origPath, relPath, ok := ResolveUploadPath(uploadsDir, rawPath)
	if !ok || strings.HasPrefix(path.Base(relPath), "thumb_") {
		return nil, false
	}
	thumbPath := filepath.Join(filepath.Clean(uploadsDir), filepath.FromSlash(ThumbRelPath(relPath)))
	if data, err := os.ReadFile(thumbPath); err == nil && len(data) > 0 {
		return data, true
	}

	origBytes, err := os.ReadFile(origPath)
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
	imagePath, err := saveCompressedAndThumbForOwner(h.uploadsDir, authmw.UserFromContext(r), ext, raw)
	if err != nil {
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
