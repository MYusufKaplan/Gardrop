package handlers

import (
	"database/sql"
	"encoding/base64"
	"encoding/json"
	"fmt"
	"io"
	"net/http"
	"sort"
	"strconv"
	"strings"
	"time"

	"gardrop-server/internal/ai"
	"gardrop-server/internal/billing"
	authmw "gardrop-server/internal/middleware"
)

func simplifyColorString(colors string) string {
	trimmed := strings.TrimSpace(colors)
	if trimmed == "" {
		return ""
	}
	if !strings.Contains(trimmed, "|") && !strings.Contains(trimmed, ":") {
		parts := strings.Split(trimmed, ",")
		out := make([]string, 0, len(parts))
		for _, p := range parts {
			if n := strings.TrimSpace(p); n != "" {
				out = append(out, n)
			}
		}
		return strings.Join(out, ", ")
	}
	entries := strings.Split(trimmed, "|")
	out := make([]string, 0, len(entries))
	for _, entry := range entries {
		fields := strings.Split(strings.TrimSpace(entry), ":")
		name := strings.TrimSpace(fields[0])
		if name == "" {
			continue
		}
		if len(fields) >= 3 {
			if pct, err := strconv.Atoi(strings.TrimSpace(fields[2])); err == nil && pct > 0 {
				out = append(out, fmt.Sprintf("%s(%%%d)", name, pct))
				continue
			}
		}
		out = append(out, name)
	}
	return strings.Join(out, ", ")
}

func buildCompactWardrobeCatalog(owned []ClothingItem) ([]string, map[int]string, map[string]int, map[string]ClothingItem) {
	lines := make([]string, 0, len(owned))
	idToUID := make(map[int]string, len(owned))
	uidToID := make(map[string]int, len(owned))
	ownedMap := make(map[string]ClothingItem, len(owned))

	for i, item := range owned {
		id := i + 1
		idToUID[id] = item.UID
		uidToID[item.UID] = id
		ownedMap[item.UID] = item

		catSub := item.Category
		if item.SubCategory != nil && strings.TrimSpace(*item.SubCategory) != "" {
			catSub += "/" + strings.TrimSpace(*item.SubCategory)
		}
		fit := ""
		if item.Fit != nil {
			fit = strings.TrimSpace(*item.Fit)
		}
		fab := ""
		if item.Fabric != nil {
			fab = strings.TrimSpace(*item.Fabric)
		}
		simpleColors := simplifyColorString(item.Colors)
		lines = append(lines, fmt.Sprintf(
			"%d|%s|%s|%s|%s|%s|%s|%s|%s|fav:%d|worn:%d",
			id, item.Name, catSub, simpleColors, item.Pattern, fit, fab, item.Season, item.Occasion, item.IsFavorite, item.TimesWorn,
		))
	}
	return lines, idToUID, uidToID, ownedMap
}

func enforceAdditionOutfitConstraints(
	candidateCategory string,
	candidateSubCategory string,
	ownedPieceUids []string,
	owned []ClothingItem,
	ownedMap map[string]ClothingItem,
	hijabiMode bool,
	targetSeason string,
) ([]string, bool) {
	seenUID := make(map[string]bool, len(ownedPieceUids))
	seenSlot := make(map[string]bool)
	seenAccSub := make(map[string]bool)
	accCount := 0
	var kept []ClothingItem

	if candidateCategory == "Aksesuar" {
		accCount = 1
		if sub := strings.ToLower(strings.TrimSpace(candidateSubCategory)); sub != "" {
			seenAccSub[sub] = true
		}
	} else if candidateSlot := voiceOutfitSlot(candidateCategory); candidateSlot != "" {
		seenSlot[candidateSlot] = true
	}

	for _, u := range ownedPieceUids {
		it, ok := ownedMap[u]
		if !ok || seenUID[u] {
			continue
		}
		if it.Category == "Aksesuar" {
			if accCount >= 2 {
				continue
			}
			sub := normalizeAccessorySub(it.SubCategory)
			if sub != "" && seenAccSub[sub] {
				continue
			}
			seenUID[u] = true
			accCount++
			if sub != "" {
				seenAccSub[sub] = true
			}
			kept = append(kept, it)
			continue
		}
		slot := voiceOutfitSlot(it.Category)
		if slot != "" && seenSlot[slot] {
			continue
		}
		seenUID[u] = true
		if slot != "" {
			seenSlot[slot] = true
		}
		kept = append(kept, it)
	}

	if seenSlot["dress"] {
		filtered := kept[:0]
		for _, it := range kept {
			slot := voiceOutfitSlot(it.Category)
			if slot == "top" || slot == "bottom" {
				continue
			}
			filtered = append(filtered, it)
		}
		kept = filtered
		seenSlot["top"] = false
		seenSlot["bottom"] = false
	}

	hasBodyBase := seenSlot["dress"] || (seenSlot["top"] && seenSlot["bottom"])
	if !hasBodyBase {
		return nil, false
	}

	appendSlot := func(category, slot string) {
		if seenSlot[slot] {
			return
		}
		if picked, ok := pickBestItem(owned, category, map[string]bool{}, targetSeason); ok && !seenUID[picked.UID] {
			seenUID[picked.UID] = true
			seenSlot[slot] = true
			kept = append(kept, picked)
		}
	}

	appendSlot("Ayakkabı", "shoes")
	if hijabiMode {
		appendSlot("Eşarp", "scarf")
	}

	if len(kept) < 1 {
		return nil, false
	}

	finalUids := make([]string, len(kept))
	for i, it := range kept {
		finalUids[i] = it.UID
	}
	return finalUids, true
}

func dedupeOutfitKey(uids []string) string {
	sorted := make([]string, len(uids))
	copy(sorted, uids)
	sort.Strings(sorted)
	return strings.Join(sorted, ",")
}

func parsePieceUidsField(raw string) []string {
	trimmed := strings.TrimSpace(raw)
	if trimmed == "" {
		return nil
	}
	if strings.HasPrefix(trimmed, "[") {
		var list []string
		if err := json.Unmarshal([]byte(trimmed), &list); err == nil {
			out := make([]string, 0, len(list))
			for _, u := range list {
				if v := strings.TrimSpace(u); v != "" {
					out = append(out, v)
				}
			}
			return out
		}
	}
	parts := strings.Split(trimmed, ",")
	out := make([]string, 0, len(parts))
	for _, p := range parts {
		if v := strings.TrimSpace(p); v != "" {
			out = append(out, v)
		}
	}
	return out
}

func truncateRunes(s string, maxRunes int) string {
	s = strings.TrimSpace(s)
	runes := []rune(s)
	if len(runes) <= maxRunes {
		return s
	}
	return string(runes[:maxRunes])
}

type evaluateAdditionAIOutfit struct {
	Title    string `json:"title"`
	Reason   string `json:"reason"`
	PieceIDs []int  `json:"pieceIds"`
	Occasion string `json:"occasion"`
	Season   string `json:"season"`
}

type evaluateAdditionAIResponse struct {
	IsClothingItem   bool                       `json:"isClothingItem"`
	Warning          string                     `json:"warning"`
	DetectedItem     autoTagResponse            `json:"detectedItem"`
	Verdict          string                     `json:"verdict"`
	FitScore         int                        `json:"fitScore"`
	Summary          string                     `json:"summary"`
	Pros             []string                   `json:"pros"`
	Cons             []string                   `json:"cons"`
	SimilarOwnedIDs  []int                      `json:"similarOwnedIds"`
	DuplicateWarning string                     `json:"duplicateWarning"`
	SuggestedOutfits []evaluateAdditionAIOutfit `json:"suggestedOutfits"`
}

type evaluatedOutfitDTO struct {
	Title     string   `json:"title"`
	Reason    string   `json:"reason"`
	PieceUids []string `json:"pieceUids"`
	Occasion  string   `json:"occasion"`
	Season    string   `json:"season"`
}

type evaluateAdditionResponse struct {
	IsClothingItem   bool                 `json:"isClothingItem"`
	Warning          string               `json:"warning"`
	DetectedItem     autoTagResponse      `json:"detectedItem"`
	Verdict          string               `json:"verdict"`
	FitScore         int                  `json:"fitScore"`
	Summary          string               `json:"summary"`
	Pros             []string             `json:"pros"`
	Cons             []string             `json:"cons"`
	SimilarOwnedUids []string             `json:"similarOwnedUids"`
	DuplicateWarning string               `json:"duplicateWarning"`
	SuggestedOutfits []evaluatedOutfitDTO `json:"suggestedOutfits"`
}

// AIEvaluateAddition evaluates an ephemeral photo of a potential new purchase
// against the user's wardrobe without writing anything to SQLite or disk/GCS.
func (h *Handler) AIEvaluateAddition(w http.ResponseWriter, r *http.Request) {
	if !h.requireGemini(w) {
		return
	}
	owner := authmw.UserFromContext(r)

	if err := r.ParseMultipartForm(25 << 20); err != nil {
		http.Error(w, "Geçersiz multipart istek", http.StatusBadRequest)
		return
	}

	file, _, err := r.FormFile("image")
	if err != nil {
		http.Error(w, "Görsel dosyası gerekli", http.StatusBadRequest)
		return
	}
	defer file.Close()

	raw, err := io.ReadAll(io.LimitReader(file, 20<<20))
	if err != nil || len(raw) == 0 {
		http.Error(w, "Görsel okunamadı", http.StatusBadRequest)
		return
	}
	imgBytes, mimeType := normalizeInMemoryImage(raw, 1024, 82)

	hijabiRaw := strings.ToLower(strings.TrimSpace(r.FormValue("hijabiMode")))
	hijabiMode := hijabiRaw == "true" || hijabiRaw == "1"
	priceStr := strings.TrimSpace(r.FormValue("price"))
	var priceVal *float64
	if priceStr != "" {
		if p, parseErr := strconv.ParseFloat(strings.ReplaceAll(priceStr, ",", "."), 64); parseErr == nil && p > 0 {
			priceVal = &p
		}
	}
	note := truncateRunes(r.FormValue("note"), 300)
	seasonHint := truncateRunes(r.FormValue("season"), 40)

	owned, err := h.loadOwnedWardrobe(owner)
	if err != nil {
		http.Error(w, err.Error(), http.StatusInternalServerError)
		return
	}
	lang := requestLang(r)
	if len(owned) < 2 {
		w.Header().Set("Content-Type", "application/json")
		json.NewEncoder(w).Encode(evaluateAdditionResponse{
			IsClothingItem: true,
			Verdict:        aiMsg(lang, "Yetersiz Gardırop", "Need More Pieces"),
			FitScore:       0,
			Summary: aiMsg(
				lang,
				"Gardırobunda henüz yeterli parça yok. Değerlendirme için en az 2 kıyafet eklemelisin.",
				"Your wardrobe doesn't have enough pieces yet. Add at least 2 items to run a fit check.",
			),
			Pros:             make([]string, 0),
			Cons:             make([]string, 0),
			SimilarOwnedUids: make([]string, 0),
			SuggestedOutfits: make([]evaluatedOutfitDTO, 0),
		})
		return
	}
	if !h.requireQuota(w, r, billing.QuotaFitCheck, 1, false) {
		return
	}

	isMen := h.getUserGender(owner) == "men"
	if isMen {
		hijabiMode = false
	}

	wardrobeLines, idToUID, uidToID, ownedMap := buildCompactWardrobeCatalog(owned)

	// Load up to 8 top-rated / favorite outfits using short IDs for taste context.
	var tasteLines []string
	outRows, outErr := h.db.Query(`SELECT name, rating, occasion, season, clothingItemUids FROM outfits
		WHERE owner = ? AND (rating >= 4 OR isFavorite = 1) ORDER BY rating DESC, timesWorn DESC LIMIT 8`, owner)
	if outErr == nil {
		defer outRows.Close()
		for outRows.Next() {
			var name, uidsCSV string
			var rating int
			var occ, seas sql.NullString
			if outRows.Scan(&name, &rating, &occ, &seas, &uidsCSV) == nil {
				var shortIDs []string
				for _, u := range strings.Split(uidsCSV, ",") {
					if id, ok := uidToID[strings.TrimSpace(u)]; ok {
						shortIDs = append(shortIDs, strconv.Itoa(id))
					}
				}
				if len(shortIDs) > 0 {
					tasteLines = append(tasteLines, fmt.Sprintf("- %s (%d★, %s/%s): [%s]", name, rating, occ.String, seas.String, strings.Join(shortIDs, ",")))
				}
			}
		}
	}

	genderNote := ""
	hijabiRule := "Tesettür Modu KAPALI."
	if isMen {
		genderNote = "\nBu bir ERKEK gardırobudur: Elbise, Eşarp, Bluz, Etek, Crop Top, Topuklu, Küpe, Halhal, Saç Aksesuarı gibi kadınlara özel kategori veya alt kategorileri ASLA seçme ve önerme."
		hijabiRule = "ERKEK GARDIROBU: Tesettür/Eşarp/Elbise KULLANMA."
	} else if hijabiMode {
		hijabiRule = "Tesettür Modu AÇIK: Her kombin mutlaka gardıroptan (veya aday parça Eşarp ise adayın kendisinden) TAM 1 Eşarp içermeli."
	}

	priceNote := "Fiyat belirtilmedi."
	if priceVal != nil {
		priceNote = fmt.Sprintf("Tahmini fiyat: %.0f TL (fiyat/kombin çeşitliliği değerini yorumlarında dürüstçe değerlendir).", *priceVal)
	}
	userNote := "Ek soru/not yok."
	if note != "" {
		userNote = note
	}
	seasonNote := "Belirtilmedi."
	if seasonHint != "" {
		seasonNote = seasonHint
	}

	verdictOptions := `"Kesinlikle Al | İyi Eklenir | Düşünülebilir | Gereksiz / Tekrar"`
	if lang == "en" {
		verdictOptions = `"Definitely Buy | Good Addition | Worth Considering | Skip / Duplicate"`
	}
	sysPrompt := `Sen dürüst, keskin gözlü ve yapıcı bir kişisel moda stilisti ve kapsül gardırop danışmanısın. SADECE geçerli JSON döndür.
` + gardropVoiceFor(lang) + `
Kullanıcı satın almayı düşündüğü bir parçanın fotoğrafını gönderdi. Görevin:
1. Fotoğraftaki parçayı analiz edip gardırop taksonomisine uygun etiketlerini çıkar (isClothingItem=false ise uyarı yaz, kıyafet/aksesuar değilse uydurma kombin üretme).
   - Eğer fotoğraf tam bir kombin içeriyorsa ana hedef parçayı değerlendir ve hangisini seçtiğini warning alanında belirt.
2. Mevcut gardıropla uyumunu DÜRÜSTÇE değerlendir: tekrar/benzer parça varsa çekinmeden söyle, dar mevsim/ortam kullanımını veya kumaş/renk/stil uyumsuzluğunu belirt, fiyat verildiyse kombin başına maliyet değerini yorumla.
3. Benzer/alternatif mevcut parçaları similarOwnedIds içine (en fazla 4 adet tamsayı id; yoksa []) yaz.
4. Aday parçayla birlikte giyilebilecek 4 ile 6 adet birbirinden farklı, tam ve giyilebilir kombin kur.
   - pieceIds SADECE mevcut gardırop listesindeki tamsayı ID'lerini içermeli (aday parçayı yazma, çünkü uygulama adayı otomatik ekler).
   - Aday parçanın ana kategori slotunu pieceIds içinde TEKRARLAMA (ör. aday Üst Giyim ise pieceIds'e başka Üst Giyim koyma; aday Elbise ise pieceIds'e Üst/Alt Giyim koyma; aday Ayakkabı ise pieceIds'e başka Ayakkabı koyma; aday Aksesuar ise aynı alt kategoriden başka aksesuar koyma).
   - Kombin gövdesi tam olmalı: aday+pieceIds birlikte (1 Üst + 1 Alt) veya (1 Elbise) + mümkünse 1 Ayakkabı (+ gerekirse Dış Giyim/Çanta/Eşarp) oluşturmalı. Uyumluysa 1-2 Aksesuar da ekle (zorunlu değil ama önerilir; aday Aksesuar ise toplamda en fazla 2 aksesuar ve farklı alt kategorilerden olsun).
5. Sandviç kuralını (üst/eşarp ile ayakkabıyı aynı renk yapma) ÖNERME; dikey renk geçişi, 60-30-10 alan oranı, kumaş/doku ve silüet dengesini gözet.
6. Renk analizi kuralları (detectedItem.colors):
   - Sadece hedef parçanın kendisine ait 1-3 rengi (primary, secondary, accent) gerçek gözlenen 6 haneli büyük harf hex (# olmadan), renk adı ve toplamı 100 olan tamsayı yüzde oranlarıyla döndür. Arka plan, manken, ten rengi veya diğer kıyafetleri YOK SAY.
` + gardropTaxonomyPrompt + genderNote + aiOutputLangRule(lang) + `
` + hijabiRule + `

JSON şeması (birebir uy):
{
  "isClothingItem": true,
  "warning": "",
  "detectedItem": {
    "name": "kısa ad",
    "category": "...",
    "subCategory": "...",
    "colors": [{"name":"Lacivert","hex":"26324A","percentage":85,"role":"primary"}],
    "patterns": ["..."],
    "fit": "...",
    "fabric": "...",
    "seasons": ["..."],
    "occasions": ["..."],
    "notes": "kısa 1 cümlelik görsel detay notu"
  },
  "verdict": ` + verdictOptions + `,
  "fitScore": 80,
  "summary": "2-3 cümlelik net ve dürüst değerlendirme",
  "pros": ["artı 1", "artı 2"],
  "cons": ["dikkat/eksi 1"],
  "similarOwnedIds": [1, 5],
  "duplicateWarning": "benzer parça varsa kısa uyarı, yoksa boş string",
  "suggestedOutfits": [
    {
      "title": "2-4 kelimelik kombin adı",
      "reason": "1 cümlelik neden uyumlu olduğu",
      "pieceIds": [2, 8, 12],
      "occasion": "Günlük",
      "season": "Sonbahar"
    }
  ]
}`

	tasteSection := "Favori kombin kaydı yok."
	if len(tasteLines) > 0 {
		tasteSection = strings.Join(tasteLines, "\n")
	}

	userPrompt := fmt.Sprintf(
		"Fiyat: %s\nMevsim İpucu: %s\nKullanıcı Notu/Sorusu: %s\n\nFavori Kombinler (kısa ID'lerle):\n%s\n\nMevcut Gardırop (id|ad|kategori|renkler|desen|kesim|kumaş|mevsim|kullanım|fav|worn):\n%s\n\nBu fotoğrafı gardırobum için değerlendir.",
		priceNote,
		seasonNote,
		userNote,
		tasteSection,
		strings.Join(wardrobeLines, "\n"),
	)

	rawJSON, err := h.gemini.GenerateJSONWithImageWithOptions(
		r.Context(),
		sysPrompt,
		userPrompt,
		imgBytes,
		mimeType,
		ai.CallOptions{
			Temperature:   0.25,
			ThinkingLevel: "LOW",
			FeatureLabel:  "wardrobe_fit_check",
			Timeout:       45 * time.Second,
		},
	)
	if err != nil {
		http.Error(w, "Değerlendirme başarısız: "+err.Error(), http.StatusBadGateway)
		return
	}

	var parsed evaluateAdditionAIResponse
	if err := json.Unmarshal([]byte(rawJSON), &parsed); err != nil {
		http.Error(w, "AI yanıtı ayrıştırılamadı", http.StatusBadGateway)
		return
	}

	parsed.DetectedItem.Colors = normalizeAIColors(parsed.DetectedItem.Colors)
	fitScore := parsed.FitScore
	if fitScore < 0 {
		fitScore = 0
	}
	if fitScore > 100 {
		fitScore = 100
	}

	pros := make([]string, 0, len(parsed.Pros))
	for _, p := range parsed.Pros {
		if t := strings.TrimSpace(p); t != "" {
			pros = append(pros, t)
		}
	}
	cons := make([]string, 0, len(parsed.Cons))
	for _, c := range parsed.Cons {
		if t := strings.TrimSpace(c); t != "" {
			cons = append(cons, t)
		}
	}

	similarUids := make([]string, 0, 4)
	seenSim := map[string]bool{}
	for _, id := range parsed.SimilarOwnedIDs {
		uid, ok := idToUID[id]
		if !ok || seenSim[uid] {
			continue
		}
		seenSim[uid] = true
		similarUids = append(similarUids, uid)
		if len(similarUids) >= 4 {
			break
		}
	}

	validOutfits := make([]evaluatedOutfitDTO, 0, len(parsed.SuggestedOutfits))
	seenComboKeys := map[string]bool{}
	if parsed.IsClothingItem {
		candidateCat := strings.TrimSpace(parsed.DetectedItem.Category)
		candidateSub := strings.TrimSpace(parsed.DetectedItem.SubCategory)
		for _, o := range parsed.SuggestedOutfits {
			ownedUids := make([]string, 0, len(o.PieceIDs))
			for _, id := range o.PieceIDs {
				if uid, ok := idToUID[id]; ok {
					ownedUids = append(ownedUids, uid)
				}
			}
			fixedUids, ok := enforceAdditionOutfitConstraints(
				candidateCat,
				candidateSub,
				ownedUids,
				owned,
				ownedMap,
				hijabiMode,
				o.Season,
			)
			if !ok {
				continue
			}
			key := dedupeOutfitKey(fixedUids)
			if seenComboKeys[key] {
				continue
			}
			seenComboKeys[key] = true
			validOutfits = append(validOutfits, evaluatedOutfitDTO{
				Title:     strings.TrimSpace(o.Title),
				Reason:    strings.TrimSpace(o.Reason),
				PieceUids: fixedUids,
				Occasion:  strings.TrimSpace(o.Occasion),
				Season:    strings.TrimSpace(o.Season),
			})
		}
	}

	w.Header().Set("Content-Type", "application/json")
	json.NewEncoder(w).Encode(evaluateAdditionResponse{
		IsClothingItem:   parsed.IsClothingItem,
		Warning:          strings.TrimSpace(parsed.Warning),
		DetectedItem:     parsed.DetectedItem,
		Verdict:          strings.TrimSpace(parsed.Verdict),
		FitScore:         fitScore,
		Summary:          strings.TrimSpace(parsed.Summary),
		Pros:             pros,
		Cons:             cons,
		SimilarOwnedUids: similarUids,
		DuplicateWarning: strings.TrimSpace(parsed.DuplicateWarning),
		SuggestedOutfits: validOutfits,
	})
}

// AIEvaluateAdditionTouchUp cleans up a candidate garment photo in memory
// without writing to SQLite or GCS.
func (h *Handler) AIEvaluateAdditionTouchUp(w http.ResponseWriter, r *http.Request) {
	if !h.requireGemini(w) {
		return
	}
	if err := r.ParseMultipartForm(25 << 20); err != nil {
		http.Error(w, "Geçersiz multipart istek", http.StatusBadRequest)
		return
	}
	file, _, err := r.FormFile("image")
	if err != nil {
		http.Error(w, "Görsel dosyası gerekli", http.StatusBadRequest)
		return
	}
	defer file.Close()

	raw, err := io.ReadAll(io.LimitReader(file, 20<<20))
	if err != nil || len(raw) == 0 {
		http.Error(w, "Görsel okunamadı", http.StatusBadRequest)
		return
	}
	imgBytes, mimeType := normalizeInMemoryImage(raw, 1024, 85)

	res, ok := h.reserveCredits(w, r, 1, "wardrobe_fit_touch_up")
	if !ok {
		return
	}
	defer res.Release()

	prompt := buildStudioTouchUpPrompt(
		r.FormValue("category"),
		r.FormValue("subCategory"),
		r.FormValue("name"),
	)
	outBytes, _, err := h.gemini.GenerateImageEditWithLabel(r.Context(), prompt, imgBytes, mimeType, "wardrobe_fit_touch_up")
	if err != nil {
		if h.billing != nil {
			_ = h.billing.RefundReservation(r.Context(), res, err.Error())
		}
		http.Error(w, "Stüdyo fotoğrafı oluşturulamadı: "+err.Error(), http.StatusBadGateway)
		return
	}
	if h.billing != nil {
		_ = h.billing.CommitReservation(r.Context(), res)
	}

	finalBytes, finalMime := normalizeInMemoryImage(outBytes, 1200, 85)
	w.Header().Set("Content-Type", "application/json")
	json.NewEncoder(w).Encode(map[string]string{
		"imageBase64": base64.StdEncoding.EncodeToString(finalBytes),
		"mimeType":    finalMime,
	})
}

// AIEvaluateAdditionMannequin renders an ephemeral mannequin lookbook combining
// owned wardrobe items with the in-memory candidate garment photo.
func (h *Handler) AIEvaluateAdditionMannequin(w http.ResponseWriter, r *http.Request) {
	if !h.requireGemini(w) {
		return
	}
	owner := authmw.UserFromContext(r)

	if err := r.ParseMultipartForm(25 << 20); err != nil {
		http.Error(w, "Geçersiz multipart istek", http.StatusBadRequest)
		return
	}
	file, _, err := r.FormFile("image")
	if err != nil {
		http.Error(w, "Görsel dosyası gerekli", http.StatusBadRequest)
		return
	}
	defer file.Close()

	raw, err := io.ReadAll(io.LimitReader(file, 20<<20))
	if err != nil || len(raw) == 0 {
		http.Error(w, "Görsel okunamadı", http.StatusBadRequest)
		return
	}
	imgBytes, mimeType := normalizeInMemoryImage(raw, 1024, 85)

	pieceUids := parsePieceUidsField(r.FormValue("pieceUids"))
	candidate := &ephemeralMannequinPiece{
		Name:     strings.TrimSpace(r.FormValue("candidateName")),
		Category: strings.TrimSpace(r.FormValue("candidateCategory")),
		Colors:   strings.TrimSpace(r.FormValue("candidateColors")),
		Fabric:   strings.TrimSpace(r.FormValue("candidateFabric")),
		Bytes:    imgBytes,
		MimeType: mimeType,
	}

	res, ok := h.reserveCredits(w, r, 2, "wardrobe_fit_mannequin")
	if !ok {
		return
	}
	defer res.Release()

	outBytes, _, err := h.generateMannequinBytes(r.Context(), owner, pieceUids, candidate, "wardrobe_fit_mannequin")
	if err != nil {
		if h.billing != nil {
			_ = h.billing.RefundReservation(r.Context(), res, err.Error())
		}
		http.Error(w, "Manken fotoğrafı oluşturulamadı: "+err.Error(), http.StatusBadGateway)
		return
	}
	if h.billing != nil {
		_ = h.billing.CommitReservation(r.Context(), res)
	}

	finalBytes, finalMime := normalizeInMemoryImage(outBytes, 1200, 85)
	w.Header().Set("Content-Type", "application/json")
	json.NewEncoder(w).Encode(map[string]string{
		"imageBase64": base64.StdEncoding.EncodeToString(finalBytes),
		"mimeType":    finalMime,
	})
}
