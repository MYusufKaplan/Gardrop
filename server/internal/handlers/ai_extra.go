package handlers

import (
	"context"
	"database/sql"
	"encoding/json"
	"fmt"
	"net/http"
	"regexp"
	"sort"
	"strings"
	"time"

	"gardrop-server/internal/ai"
	"gardrop-server/internal/billing"
	authmw "gardrop-server/internal/middleware"
)

// ─── #2: Auto-Naming Saved Kombins ───

type nameOutfitRequest struct {
	PieceUids []string `json:"pieceUids"`
	Occasion  string   `json:"occasion"`
	Season    string   `json:"season"`
}

type nameOutfitResponse struct {
	Name string `json:"name"`
}

func (h *Handler) AINameOutfit(w http.ResponseWriter, r *http.Request) {
	if !h.requireGemini(w) {
		return
	}
	owner := authmw.UserFromContext(r)

	var req nameOutfitRequest
	if err := json.NewDecoder(r.Body).Decode(&req); err != nil || len(req.PieceUids) == 0 {
		http.Error(w, "pieceUids gerekli", http.StatusBadRequest)
		return
	}

	owned, err := h.loadOwnedWardrobe(owner)
	if err != nil {
		http.Error(w, err.Error(), http.StatusInternalServerError)
		return
	}
	byUid := make(map[string]ClothingItem, len(owned))
	for _, it := range owned {
		byUid[it.UID] = it
	}

	var lines []string
	for _, u := range req.PieceUids {
		if it, ok := byUid[u]; ok {
			lines = append(lines, formatItemSummary(it))
		}
	}
	if len(lines) == 0 {
		http.Error(w, "Geçerli parça bulunamadı", http.StatusBadRequest)
		return
	}
	if !h.requireQuota(w, r, billing.QuotaStylistChat, 1, false) {
		return
	}

	lang := requestLang(r)
	sysPrompt := `Sen bir moda editörüsün. Verilen kombin parçalarına bakarak 2-4 kelimelik akılda kalıcı, şık bir kombin adı üret.` + aiOutputLangRule(lang) + `
Örnekler: "Krem Monokrom Ofis" / "Cream Monochrome Office", "Rahat Hafta Sonu Denim" / "Easy Weekend Denim".
Sadece JSON döndür: {"name":"..."}`

	userPrompt := fmt.Sprintf("Ortam: %s\nMevsim: %s\nParçalar:\n%s", req.Occasion, req.Season, strings.Join(lines, "\n"))
	raw, err := h.gemini.GenerateJSON(ai.WithFeature(r.Context(), "name_outfit"), sysPrompt, userPrompt, 0.4)
	if err != nil {
		http.Error(w, "İsim üretilemedi: "+err.Error(), http.StatusBadGateway)
		return
	}

	var out nameOutfitResponse
	if err := json.Unmarshal([]byte(raw), &out); err != nil || strings.TrimSpace(out.Name) == "" {
		http.Error(w, "AI yanıtı ayrıştırılamadı", http.StatusBadGateway)
		return
	}

	w.Header().Set("Content-Type", "application/json")
	json.NewEncoder(w).Encode(out)
}

// ─── Voice-Driven Live Warping Closet Assistant ───

type voiceSessionState struct {
	Mode             string                `json:"mode"` // "outfits" | "items"
	ActiveChips      []string              `json:"activeChips"`
	DisplayedOutfits []chatSuggestedOutfit `json:"displayedOutfits"`
	DisplayedUids    []string              `json:"displayedItemUids"`
}

type voiceSessionRequest struct {
	Utterance    string            `json:"utterance"`
	History      []chatMessage     `json:"history"`
	CurrentState voiceSessionState `json:"currentState"`
	HijabiMode   bool              `json:"hijabiMode"`
	Weather      *chatWeather      `json:"weather"`
}

type voiceSessionResponse struct {
	ShouldEnd        bool                  `json:"shouldEnd"`
	Summary          string                `json:"summary"`
	Mode             string                `json:"mode"` // "outfits" | "items"
	ActiveChips      []string              `json:"activeChips"`
	ItemUids         []string              `json:"itemUids"`
	SuggestedOutfits []chatSuggestedOutfit `json:"suggestedOutfits"`
}

func (h *Handler) AIVoiceSession(w http.ResponseWriter, r *http.Request) {
	if !h.requireGemini(w) {
		return
	}
	owner := authmw.UserFromContext(r)

	var req voiceSessionRequest
	if err := json.NewDecoder(r.Body).Decode(&req); err != nil || strings.TrimSpace(req.Utterance) == "" {
		http.Error(w, "utterance gerekli", http.StatusBadRequest)
		return
	}
	if !h.requireQuota(w, r, billing.QuotaStylistChat, 1, false) {
		return
	}

	owned, err := h.loadOwnedWardrobe(owner)
	if err != nil {
		http.Error(w, err.Error(), http.StatusInternalServerError)
		return
	}

	ownedMap := make(map[string]ClothingItem, len(owned))
	for _, it := range owned {
		ownedMap[it.UID] = it
	}

	// Recent 7 days wear history
	cutoff := time.Now().AddDate(0, 0, -7).Format("2006-01-02")
	recentUids := map[string]bool{}
	calRows, calErr := h.db.Query(`SELECT o.clothingItemUids FROM calendar_entries c
		JOIN outfits o ON o.uid = c.outfitUid AND o.owner = c.owner
		WHERE c.owner = ? AND substr(c.date, 1, 10) >= ?`, owner, cutoff)
	if calErr == nil {
		defer calRows.Close()
		for calRows.Next() {
			var uidsCSV string
			if calRows.Scan(&uidsCSV) == nil {
				for _, u := range strings.Split(uidsCSV, ",") {
					if u = strings.TrimSpace(u); u != "" {
						recentUids[u] = true
					}
				}
			}
		}
	}

	var wardrobeLines []string
	for _, it := range owned {
		tag := ""
		if recentUids[it.UID] {
			tag = " [SON_7_GÜNDE_GİYİLDİ]"
		}
		wardrobeLines = append(wardrobeLines, formatItemSummary(it)+tag)
	}

	stateBytes, _ := json.Marshal(req.CurrentState)
	var histLines []string
	start := 0
	if len(req.History) > 8 {
		start = len(req.History) - 8
	}
	for _, m := range req.History[start:] {
		histLines = append(histLines, fmt.Sprintf("%s: %s", m.Role, m.Text))
	}

	weatherStr := "Bilinmiyor"
	weatherIsColdOrRainy := false
	weatherRule := "Hava durumuna ve seçilen mevsime uygun dış giyim tercihi yap."
	if req.Weather != nil {
		weatherStr = fmt.Sprintf("%s %.1f°C %s (Yağış=%v)", req.Weather.City, req.Weather.TempC, req.Weather.Condition, req.Weather.IsRainy)
		if req.Weather.TempC <= 16.0 || req.Weather.IsRainy {
			weatherIsColdOrRainy = true
			weatherRule = "Hava soğuk veya yağışlı: Önerilen HER kombinde mutlaka gardıroptan 1 adet Dış Giyim (category=Dış Giyim: kaban/mont/trençkot/ceket) yer almalı."
		} else if req.Weather.TempC >= 25.0 && !req.Weather.IsRainy {
			weatherRule = "Hava sıcak (25°C üstü): Ağır kışlık Dış Giyim önerme."
		}
	}

	gender := h.getUserGender(owner)
	isMen := gender == "men"
	if isMen {
		req.HijabiMode = false
	}

	hijabiRule := "Tesettür Modu KAPALI: Eşarp zorunlu değil, eklense bile en fazla 1 Eşarp olabilir."
	if isMen {
		hijabiRule = "ERKEK GARDIROBU: Tesettür/Eşarp/Elbise KULLANMA. Sadece erkek giyimine uygun parçalar ve kombinler öner."
	} else if req.HijabiMode {
		hijabiRule = "Tesettür Modu AÇIK: Önerilen HER kombinde mutlaka gardıroptan TAM OLARAK 1 adet Eşarp (category=Eşarp) yer almalı."
	}

	lang := requestLang(r)
	sysPrompt := `Sen gardırop kataloğunu kullanıcının sesli komutlarıyla anlık olarak şekillendiren ve daraltan akıllı bir stilist motorusun.
` + gardropVoiceFor(lang) + aiOutputLangRule(lang) + `
Görevin sohbet balonu yazmak değil, kullanıcının söylediği her cümleye göre ekrandaki kombin veya kıyafet kataloğunu canlı olarak güncellemektir:
1. Kullanıcı konuşmayı bitiriyorsa ("teşekkürler", "tamam", "bitti", "thank you", "done", "that's all", "close" gibi): shouldEnd=true dön, mevcut listeyi koru ve kısa veda yaz.
2. Kullanıcı belirli kıyafetleri arıyorsa ("mavi üstlerimi göster", "kışlık botlarım neler", "sadece keten pantolonlar"): mode="items", itemUids=[eşleşen gerçek uid'ler], suggestedOutfits=[].
3. Kullanıcı kombin istiyorsa veya mevcut ekrandaki kombinleri değiştiriyorsa:
   - "ilkini beğendim ama ayakkabıyı siyah mary jane yap" -> 1. kombini koruyup sadece ayakkabı uid'sini siyah mary jane uid'si ile değiştir, diğer alternatifleri de buna göre güncelle.
   - "aslında mavi bir şeyler düşünmüştüm" -> aktif filtreleri güncelleyip mavi parçalar içeren yeni kombinler üret.
   - "siyah jean ve mary jane giyeceğim üstüne ne giysem?" -> o 2 parçayı sabitleyip (pieceUids içinde tut) üstüne en uyumlu farklı üst/dış giyim/eşarp kombinleri üret!
4. Yalnızca gardıropta gerçekten var olan uid'leri kullan. Asla uydurma uid yazma.
5. ZORUNLU KOMBİN KURALLARI (asla ihlal etme):
   - Her kombin tam ve giyilebilir olmalı: YA 1 adet Elbise YA DA (1 adet Üst Giyim/Spor Giyim + 1 adet Alt Giyim) içermeli. Elbise ile Alt Giyim/Üst Giyim'i aynı kombinde birleştirme.
   - Her kategoriden EN FAZLA 1 parça koy: en fazla 1 Eşarp, 1 Ayakkabı, 1 Alt Giyim, 1 Üst Giyim/Spor Giyim, 1 Elbise, 1 Dış Giyim, 1 Çanta. Asla 2 eşarp, 2 ayakkabı, 2 pantolon veya 2 dış giyim koyma.
   - Gardıropta uyumlu Aksesuar (category=Aksesuar) varsa 1-2 adet ekle (zorunlu değil ama önerilir; en fazla 2 adet ve aynı alt kategoriden en fazla 1 adet, ör. 2 kolye veya 2 saat koyma).
   - Gardıropta Ayakkabı varsa HER kombinde mutlaka 1 adet Ayakkabı (category=Ayakkabı) yer almalı.
   - ` + weatherRule + `
   - ` + hijabiRule + `
6. Sandviç kuralını (üst/eşarp ile ayakkabıyı aynı renk yapma) UYGULAMA; boyu uzun gösteren dikey renk uyumu ve kesim/kumaş dengesi gözet.
7. activeChips: ekranda gösterilecek 2-5 kısa aktif filtre etiketi (ör. ["Mavi", "Siyah Jean Sabit", "İş", "Yağmura Uygun"]).
8. summary: ekranın üstünde görünecek 1 kısa Türkçe cümle (maksimum 12 kelime).
9. Sadece geçerli JSON döndür:
{"shouldEnd":false,"summary":"...","mode":"outfits","activeChips":["..."],"itemUids":[],"suggestedOutfits":[{"title":"2-4 kelimelik ad","reason":"kısa sebep","pieceUids":["uid1","uid2"],"occasion":"Günlük","season":"Kış"}]}`

	userPrompt := fmt.Sprintf(
		"Hava: %s\nMevcut Ekran Durumu: %s\nGeçmiş:\n%s\n\nSon Sesli Komut: %s\n\nGardırop:\n%s",
		weatherStr, string(stateBytes), strings.Join(histLines, "\n"), req.Utterance, strings.Join(wardrobeLines, "\n"),
	)

	raw, err := h.gemini.GenerateJSON(ai.WithFeature(r.Context(), "voice_session"), sysPrompt, userPrompt, 0.25)
	if err != nil {
		http.Error(w, "Sesli stilist yanıt veremedi: "+err.Error(), http.StatusBadGateway)
		return
	}

	var out voiceSessionResponse
	if err := json.Unmarshal([]byte(raw), &out); err != nil {
		http.Error(w, "AI yanıtı ayrıştırılamadı", http.StatusBadGateway)
		return
	}

	if out.Mode != "items" {
		out.Mode = "outfits"
	}

	// Validate itemUids strictly
	validItems := make([]string, 0, len(out.ItemUids))
	seenItem := map[string]bool{}
	for _, u := range out.ItemUids {
		if _, ok := ownedMap[u]; ok && !seenItem[u] {
			seenItem[u] = true
			validItems = append(validItems, u)
		}
	}
	out.ItemUids = validItems

	// Validate suggestedOutfits strictly with composition constraints
	validOutfits := make([]chatSuggestedOutfit, 0, len(out.SuggestedOutfits))
	for _, sug := range out.SuggestedOutfits {
		reqOuterwear := weatherIsColdOrRainy || strings.EqualFold(strings.TrimSpace(sug.Season), "Kış")
		fixedUids, ok := enforceVoiceOutfitConstraints(
			sug.PieceUids,
			owned,
			ownedMap,
			recentUids,
			req.HijabiMode,
			reqOuterwear,
			sug.Season,
		)
		if !ok {
			continue
		}
		sug.PieceUids = fixedUids
		validOutfits = append(validOutfits, sug)
	}
	out.SuggestedOutfits = validOutfits

	w.Header().Set("Content-Type", "application/json")
	json.NewEncoder(w).Encode(out)
}

func voiceOutfitSlot(category string) string {
	switch category {
	case "Üst Giyim", "Spor Giyim":
		return "top"
	case "Alt Giyim":
		return "bottom"
	case "Elbise":
		return "dress"
	case "Dış Giyim":
		return "outerwear"
	case "Ayakkabı":
		return "shoes"
	case "Eşarp":
		return "scarf"
	case "Çanta":
		return "bag"
	default:
		return ""
	}
}

func normalizeAccessorySub(sub *string) string {
	if sub == nil {
		return ""
	}
	return strings.ToLower(strings.TrimSpace(*sub))
}

func enforceVoiceOutfitConstraints(
	pieceUids []string,
	owned []ClothingItem,
	ownedMap map[string]ClothingItem,
	recentUids map[string]bool,
	hijabiMode bool,
	requireOuterwear bool,
	targetSeason string,
) ([]string, bool) {
	seenUID := make(map[string]bool, len(pieceUids))
	seenSlot := make(map[string]bool)
	seenAccSub := make(map[string]bool)
	accCount := 0
	var kept []ClothingItem

	for _, u := range pieceUids {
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
		if picked, ok := pickBestItem(owned, category, recentUids, targetSeason); ok && !seenUID[picked.UID] {
			seenUID[picked.UID] = true
			seenSlot[slot] = true
			kept = append(kept, picked)
		}
	}

	appendSlot("Ayakkabı", "shoes")
	if requireOuterwear {
		appendSlot("Dış Giyim", "outerwear")
	}
	if hijabiMode {
		appendSlot("Eşarp", "scarf")
	}

	if len(kept) < 2 {
		return nil, false
	}

	finalUids := make([]string, len(kept))
	for i, it := range kept {
		finalUids[i] = it.UID
	}
	return finalUids, true
}

func pickBestItem(owned []ClothingItem, category string, recentUids map[string]bool, targetSeason string) (ClothingItem, bool) {
	neutrals := []string{"siyah", "beyaz", "bej", "krem", "gri", "lacivert", "kahverengi"}
	targetSeason = strings.TrimSpace(targetSeason)

	var best ClothingItem
	bestScore := -1
	found := false

	for _, it := range owned {
		if it.Category != category {
			continue
		}
		score := 0
		if targetSeason != "" {
			if strings.EqualFold(it.Season, targetSeason) {
				score += 12
			} else if strings.EqualFold(it.Season, "Tüm Mevsimler") {
				score += 8
			}
		} else if strings.EqualFold(it.Season, "Tüm Mevsimler") {
			score += 4
		}
		if !recentUids[it.UID] {
			score += 5
		}
		lowerColors := strings.ToLower(it.Colors)
		for _, n := range neutrals {
			if strings.Contains(lowerColors, n) {
				score += 3
				break
			}
		}
		if !found || score > bestScore {
			best = it
			bestScore = score
			found = true
		}
	}
	return best, found
}

// ─── #7: Personal Style DNA Card ───

type styleDNAResponse struct {
	Archetype       string    `json:"archetype"`
	Summary         string    `json:"summary"`
	SignatureColors []aiColor `json:"signatureColors"`
	FavoriteFits    []string  `json:"favoriteFits"`
	FavoriteFabrics []string  `json:"favoriteFabrics"`
	StyleTips       []string  `json:"styleTips"`
}

func (h *Handler) AIStyleDNA(w http.ResponseWriter, r *http.Request) {
	if !h.requireGemini(w) {
		return
	}
	if !h.requireQuota(w, r, billing.QuotaWardrobeAnalysis("style_dna"), 1, true) {
		return
	}
	owner := authmw.UserFromContext(r)

	owned, err := h.loadOwnedWardrobe(owner)
	if err != nil {
		http.Error(w, err.Error(), http.StatusInternalServerError)
		return
	}
	lang := requestLang(r)
	if len(owned) < 3 {
		w.Header().Set("Content-Type", "application/json")
		json.NewEncoder(w).Encode(styleDNAResponse{
			Archetype: aiMsg(lang, "Yeni Gardırop", "Emerging Wardrobe"),
			Summary: aiMsg(
				lang,
				"Stil DNA'nı çıkarabilmek için en az 3 parça eklemelisin.",
				"Add at least 3 pieces so I can read your Style DNA.",
			),
		})
		return
	}

	var topOutfits []string
	rows, qErr := h.db.Query(`SELECT name, rating, occasion, season, clothingItemUids FROM outfits
		WHERE owner = ? AND (rating >= 4 OR isFavorite = 1) ORDER BY rating DESC, timesWorn DESC LIMIT 12`, owner)
	if qErr == nil {
		defer rows.Close()
		for rows.Next() {
			var name, uids string
			var rating int
			var occ, seas sql.NullString
			if rows.Scan(&name, &rating, &occ, &seas, &uids) == nil {
				topOutfits = append(topOutfits, fmt.Sprintf("- %s (%d★, %s/%s): %s", name, rating, occ.String, seas.String, uids))
			}
		}
	}

	var wardrobeLines []string
	for _, it := range owned {
		wardrobeLines = append(wardrobeLines, formatItemSummary(it))
	}

	sysPrompt := `Sen kullanıcının gerçek gardırobundan ve yüksek puanlı kombinlerinden kişisel Stil DNA profilini çıkaran bir moda analistisin. Sadece JSON döndür.
` + gardropVoiceFor(lang) + aiOutputLangRule(lang) + `
JSON şeması:
{"archetype":"2-4 kelimelik stil arketipi (ör. Modern Minimalist Zarafet / Modern Minimalist Grace)","summary":"3 cümlelik kişisel stil özeti","signatureColors":[{"name":"renk adı","hex":"1C2833"}],"favoriteFits":["..."],"favoriteFabrics":["..."],"styleTips":["stilini daha da güçlendirecek 2-3 pratik öneri"]}`

	userPrompt := fmt.Sprintf(
		"Favori / Yüksek Puanlı Kombinler:\n%s\n\nGardırop Parçaları:\n%s",
		strings.Join(topOutfits, "\n"), strings.Join(wardrobeLines, "\n"),
	)

	raw, err := h.gemini.GenerateJSON(ai.WithFeature(r.Context(), "style_dna"), sysPrompt, userPrompt, 0.3)
	if err != nil {
		http.Error(w, "Stil DNA analizi başarısız: "+err.Error(), http.StatusBadGateway)
		return
	}

	var out styleDNAResponse
	if err := json.Unmarshal([]byte(raw), &out); err != nil {
		http.Error(w, "AI yanıtı ayrıştırılamadı", http.StatusBadGateway)
		return
	}

	w.Header().Set("Content-Type", "application/json")
	json.NewEncoder(w).Encode(out)
}

// ─── #9: Wardrobe Tag Consistency Auditor (with per-fix confirmation) ───

type auditIssue struct {
	ItemUid        string `json:"itemUid"`
	Field          string `json:"field"` // subCategory | fit | fabric | season | occasion | pattern
	CurrentValue   string `json:"currentValue"`
	SuggestedValue string `json:"suggestedValue"`
	Reason         string `json:"reason"`
}

type auditResponse struct {
	Issues []auditIssue `json:"issues"`
}

var auditReasonReplacements = []struct {
	re   *regexp.Regexp
	repl string
	cap  string
}{
	{regexp.MustCompile(`(?i)\bsub_?category\b`), "alt kategori", "Alt kategori"},
	{regexp.MustCompile(`(?i)\bfabric\b`), "kumaş", "Kumaş"},
	{regexp.MustCompile(`(?i)\bseasons?\b`), "mevsim", "Mevsim"},
	{regexp.MustCompile(`(?i)\boccasions?\b`), "kullanım alanı", "Kullanım alanı"},
	{regexp.MustCompile(`(?i)\bpatterns?\b`), "desen", "Desen"},
	{regexp.MustCompile(`(?i)\bcategory\b`), "kategori", "Kategori"},
}

func formatAuditItemSummary(item ClothingItem) string {
	sub := ""
	if item.SubCategory != nil {
		sub = strings.TrimSpace(*item.SubCategory)
	}
	fit := ""
	if item.Fit != nil {
		fit = strings.TrimSpace(*item.Fit)
	}
	fab := ""
	if item.Fabric != nil {
		fab = strings.TrimSpace(*item.Fabric)
	}
	return fmt.Sprintf(
		`{"uid":%q,"name":%q,"category":%q,"subCategory":%q,"colors":%q,"pattern":%q,"fit":%q,"fabric":%q,"season":%q,"occasion":%q}`,
		item.UID, item.Name, strings.TrimSpace(item.Category), sub, item.Colors, item.Pattern, fit, fab, item.Season, item.Occasion,
	)
}

func foldTurkishLower(s string) string {
	r := strings.NewReplacer("İ", "i", "I", "ı")
	return strings.ToLower(r.Replace(strings.TrimSpace(s)))
}

func isAuditMultiField(field string) bool {
	return field == "season" || field == "occasion" || field == "pattern"
}

func actualAuditFieldValue(item ClothingItem, field string) string {
	switch field {
	case "subCategory":
		if item.SubCategory == nil {
			return ""
		}
		return strings.TrimSpace(*item.SubCategory)
	case "fit":
		if item.Fit == nil {
			return ""
		}
		return strings.TrimSpace(*item.Fit)
	case "fabric":
		if item.Fabric == nil {
			return ""
		}
		return strings.TrimSpace(*item.Fabric)
	case "season":
		return normalizeAuditValue(field, item.Season)
	case "occasion":
		return normalizeAuditValue(field, item.Occasion)
	case "pattern":
		return normalizeAuditValue(field, item.Pattern)
	default:
		return ""
	}
}

func normalizeAuditValue(field, raw string) string {
	v := strings.TrimSpace(raw)
	if v == "" {
		return ""
	}
	if field == "subCategory" {
		if idx := strings.LastIndex(v, "/"); idx >= 0 {
			v = strings.TrimSpace(v[idx+1:])
		}
		return v
	}
	if isAuditMultiField(field) {
		parts := strings.Split(v, ",")
		seen := make(map[string]bool, len(parts))
		out := make([]string, 0, len(parts))
		for _, p := range parts {
			t := strings.TrimSpace(p)
			if t == "" {
				continue
			}
			key := foldTurkishLower(t)
			if seen[key] {
				continue
			}
			seen[key] = true
			out = append(out, t)
		}
		return strings.Join(out, ", ")
	}
	return v
}

func canonicalAuditMultiKey(val string) string {
	if strings.TrimSpace(val) == "" {
		return ""
	}
	parts := strings.Split(val, ",")
	seen := make(map[string]bool, len(parts))
	keys := make([]string, 0, len(parts))
	for _, p := range parts {
		k := foldTurkishLower(p)
		if k == "" || seen[k] {
			continue
		}
		seen[k] = true
		keys = append(keys, k)
	}
	sort.Strings(keys)
	return strings.Join(keys, ",")
}

func sanitizeAuditReason(raw string) string {
	s := strings.TrimSpace(raw)
	if s == "" {
		return ""
	}
	for _, entry := range auditReasonReplacements {
		locs := entry.re.FindAllStringIndex(s, -1)
		if len(locs) == 0 {
			continue
		}
		var b strings.Builder
		prev := 0
		for _, loc := range locs {
			b.WriteString(s[prev:loc[0]])
			if loc[0] == 0 {
				b.WriteString(entry.cap)
			} else {
				b.WriteString(entry.repl)
			}
			prev = loc[1]
		}
		b.WriteString(s[prev:])
		s = b.String()
	}
	return s
}

func validateAndNormalizeAuditIssues(issues []auditIssue, ownedByUID map[string]ClothingItem) []auditIssue {
	allowedFields := map[string]bool{
		"subCategory": true,
		"fit":         true,
		"fabric":      true,
		"season":      true,
		"occasion":    true,
		"pattern":     true,
	}
	seenKeys := make(map[string]bool, len(issues))
	valid := make([]auditIssue, 0, len(issues))
	for _, iss := range issues {
		item, ok := ownedByUID[iss.ItemUid]
		if !ok || !allowedFields[iss.Field] {
			continue
		}
		dedupeKey := iss.ItemUid + "|" + iss.Field
		if seenKeys[dedupeKey] {
			continue
		}
		suggested := normalizeAuditValue(iss.Field, iss.SuggestedValue)
		if suggested == "" {
			continue
		}
		actual := actualAuditFieldValue(item, iss.Field)
		if isAuditMultiField(iss.Field) {
			if canonicalAuditMultiKey(actual) == canonicalAuditMultiKey(suggested) {
				continue
			}
		} else if foldTurkishLower(actual) == foldTurkishLower(suggested) {
			continue
		}
		seenKeys[dedupeKey] = true
		valid = append(valid, auditIssue{
			ItemUid:        iss.ItemUid,
			Field:          iss.Field,
			CurrentValue:   actual,
			SuggestedValue: suggested,
			Reason:         sanitizeAuditReason(iss.Reason),
		})
		if len(valid) >= 12 {
			break
		}
	}
	return valid
}

func (h *Handler) AIAuditWardrobe(w http.ResponseWriter, r *http.Request) {
	if !h.requireGemini(w) {
		return
	}
	if !h.requireQuota(w, r, billing.QuotaWardrobeAnalysis("audit_wardrobe"), 1, true) {
		return
	}
	owner := authmw.UserFromContext(r)

	owned, err := h.loadOwnedWardrobe(owner)
	if err != nil {
		http.Error(w, err.Error(), http.StatusInternalServerError)
		return
	}
	if len(owned) == 0 {
		w.Header().Set("Content-Type", "application/json")
		json.NewEncoder(w).Encode(auditResponse{Issues: []auditIssue{}})
		return
	}

	ownedByUID := make(map[string]ClothingItem, len(owned))
	var lines []string
	for _, it := range owned {
		ownedByUID[it.UID] = it
		lines = append(lines, formatAuditItemSummary(it))
	}

	lang := requestLang(r)
	sysPrompt := `Sen titiz bir gardırop veri denetçisisin. Verilen kıyafetlerin ad, category, subCategory, kumaş, kesim, mevsim ve kullanım etiketleri arasındaki bariz tutarsızlıkları tespit et.
Örnek: Adı "Yün Palto" olan parçada mevsim "Yaz" yazıyorsa veya kumaşı "Keten" ise uyar; adı "Spor Tayt" olan parçada kullanım "Resmi" ise uyar.
Yalnızca KESİN ve belirgin tutarsızlıkları bildir (en fazla 12 sorun). Sorun yoksa boş liste döndür.
Önemli kurallar:
- Her kayıtta "category" ve "subCategory" ayrı alanlardır. subCategory için suggestedValue değerine asla "Kategori/AltKategori" şeklinde "/" işareti koyma; yalnızca alt kategori adını yaz.
- suggestedValue mevcut değerle aynıysa (veya sadece sıra/boşluk farkı varsa) kesinlikle bildirme.
- "reason" alanında asla teknik alan adlarını (subCategory, category, fit, fabric, season, occasion, pattern, itemUid) kullanma; kullanıcıya dönük, sıcak ve doğal tek cümle yaz.
` + gardropTaxonomyPrompt + `
` + gardropVoiceFor(lang) + aiOutputLangRule(lang) + `
Geçerli field değerleri sadece: "subCategory", "fit", "fabric", "season", "occasion", "pattern".
Sadece JSON döndür:
{"issues":[{"itemUid":"...","field":"season","currentValue":"Yaz","suggestedValue":"Sonbahar, Kış","reason":"kısa ve doğal açıklama"}]}`

	raw, err := h.gemini.GenerateJSON(ai.WithFeature(r.Context(), "audit_wardrobe"), sysPrompt, strings.Join(lines, "\n"), 0.15)
	if err != nil {
		http.Error(w, "Denetim başarısız: "+err.Error(), http.StatusBadGateway)
		return
	}

	var out auditResponse
	if err := json.Unmarshal([]byte(raw), &out); err != nil {
		http.Error(w, "AI yanıtı ayrıştırılamadı", http.StatusBadGateway)
		return
	}

	if lang == "tr" {
		out.Issues = validateAndNormalizeAuditIssues(out.Issues, ownedByUID)
	} else {
		// Re-run validation without overwriting English reason phrasing with Turkish replacements.
		validated := validateAndNormalizeAuditIssues(out.Issues, ownedByUID)
		rawReasons := map[string]string{}
		for _, iss := range out.Issues {
			rawReasons[iss.ItemUid+"|"+iss.Field] = strings.TrimSpace(iss.Reason)
		}
		for i := range validated {
			if orig := rawReasons[validated[i].ItemUid+"|"+validated[i].Field]; orig != "" {
				validated[i].Reason = orig
			}
		}
		out.Issues = validated
	}

	w.Header().Set("Content-Type", "application/json")
	json.NewEncoder(w).Encode(out)
}

// ─── #13: One-Time AI Auto-Foldering for Outfits ───

type folderAssignment struct {
	OutfitUid string `json:"outfitUid"`
	Folder    string `json:"folder"`
}

type organizeFoldersAIResponse struct {
	Assignments []folderAssignment `json:"assignments"`
}

type organizeFoldersResult struct {
	Updated int            `json:"updated"`
	Folders map[string]int `json:"folders"`
}

func (h *Handler) AIOrganizeFolders(w http.ResponseWriter, r *http.Request) {
	if !h.requireGemini(w) {
		return
	}
	if !h.requireQuota(w, r, billing.QuotaWardrobeAnalysis("organize_folders"), 1, true) {
		return
	}
	owner := authmw.UserFromContext(r)

	// Load wishlist item UIDs so we skip wishlist trial outfits
	wishUids := map[string]bool{}
	wRows, _ := h.db.Query(`SELECT uid FROM clothing_items WHERE owner = ? AND isWishlist = 1`, owner)
	if wRows != nil {
		for wRows.Next() {
			var u string
			if wRows.Scan(&u) == nil {
				wishUids[u] = true
			}
		}
		wRows.Close()
	}

	owned, _ := h.loadOwnedWardrobe(owner)
	itemNames := map[string]string{}
	for _, it := range owned {
		itemNames[it.UID] = it.Name
	}

	rows, err := h.db.Query(`SELECT uid, name, clothingItemUids, occasion, season, rating FROM outfits
		WHERE owner = ? AND COALESCE(TRIM(folder), '') = ''`, owner)
	if err != nil {
		http.Error(w, err.Error(), http.StatusInternalServerError)
		return
	}

	type outfitSummary struct {
		uid    string
		line   string
	}
	var targets []outfitSummary
	validUids := map[string]bool{}

	for rows.Next() {
		var uid, name, uidsCSV string
		var occ, seas sql.NullString
		var rating int
		if rows.Scan(&uid, &name, &uidsCSV, &occ, &seas, &rating) != nil {
			continue
		}
		isWish := false
		var pieceNames []string
		for _, u := range strings.Split(uidsCSV, ",") {
			u = strings.TrimSpace(u)
			if wishUids[u] {
				isWish = true
				break
			}
			if n, ok := itemNames[u]; ok {
				pieceNames = append(pieceNames, n)
			}
		}
		if isWish {
			continue
		}
		validUids[uid] = true
		targets = append(targets, outfitSummary{
			uid:  uid,
			line: fmt.Sprintf(`{"uid":%q,"name":%q,"occasion":%q,"season":%q,"rating":%d,"pieces":%q}`, uid, name, occ.String, seas.String, rating, strings.Join(pieceNames, ", ")),
		})
	}
	rows.Close()

	if len(targets) == 0 {
		w.Header().Set("Content-Type", "application/json")
		json.NewEncoder(w).Encode(organizeFoldersResult{Updated: 0, Folders: map[string]int{}})
		return
	}

	var lines []string
	for _, t := range targets {
		lines = append(lines, t.line)
	}

	lang := requestLang(r)
	sysPrompt := `Sen bir kombin düzenleyicisisin. Verilen kayıtlı kombinleri 3 ile 6 arasında anlaşılır klasöre grupla.` + aiOutputLangRule(lang) + `
Örnek klasör adları: "Günlük Rahat" / "Everyday Casual", "İş & Ofis" / "Work & Office", "Şık & Özel" / "Dressy & Special".
Her kombin uid'si için mutlaka bir klasör ata. Sadece JSON döndür:
{"assignments":[{"outfitUid":"...","folder":"..."}]}`

	raw, err := h.gemini.GenerateJSON(ai.WithFeature(r.Context(), "organize_folders"), sysPrompt, strings.Join(lines, "\n"), 0.2)
	if err != nil {
		http.Error(w, "Klasörleme başarısız: "+err.Error(), http.StatusBadGateway)
		return
	}

	var aiOut organizeFoldersAIResponse
	if err := json.Unmarshal([]byte(raw), &aiOut); err != nil {
		http.Error(w, "AI yanıtı ayrıştırılamadı", http.StatusBadGateway)
		return
	}

	nowStr := time.Now().UTC().Format(time.RFC3339)
	updated := 0
	counts := map[string]int{}

	for _, a := range aiOut.Assignments {
		folder := strings.TrimSpace(a.Folder)
		if !validUids[a.OutfitUid] || folder == "" {
			continue
		}
		if _, execErr := h.db.Exec(
			`UPDATE outfits SET folder = ?, updatedAt = ? WHERE uid = ? AND owner = ? AND COALESCE(TRIM(folder), '') = ''`,
			folder, nowStr, a.OutfitUid, owner,
		); execErr == nil {
			updated++
			counts[folder]++
		}
	}

	w.Header().Set("Content-Type", "application/json")
	json.NewEncoder(w).Encode(organizeFoldersResult{
		Updated: updated,
		Folders: counts,
	})
}

// ─── AI Studio Showcase Photo Touch-Up ───

func buildStudioTouchUpPrompt(category, subCategory, name string) string {
	cat := strings.TrimSpace(category)
	sub := strings.TrimSpace(subCategory)
	itemName := strings.TrimSpace(name)

	var targetLine string
	if itemName != "" || cat != "" || sub != "" {
		parts := []string{}
		if cat != "" {
			parts = append(parts, "Category: "+cat)
		}
		if sub != "" {
			parts = append(parts, "Subcategory: "+sub)
		}
		meta := strings.Join(parts, ", ")
		if itemName != "" && meta != "" {
			targetLine = fmt.Sprintf("\nTarget item: %q (%s).\n", itemName, meta)
		} else if itemName != "" {
			targetLine = fmt.Sprintf("\nTarget item: %q.\n", itemName)
		} else {
			targetLine = fmt.Sprintf("\nTarget item (%s).\n", meta)
		}
	}

	switch cat {
	case "Ayakkabı":
		return fmt.Sprintf(`Create a clean, high-end Zara-style e-commerce studio product photograph of ONLY the pair of shoes shown in the input photo.%s
Strict requirements:
- Pose & Angle: Zara-style diagonal three-quarter front-angle studio pair photograph. Show BOTH the left and right shoes arranged neatly side-by-side (slightly staggered for depth), angled diagonally toward the front-left or front-right from a gentle elevated 3/4 camera angle. Do NOT use a pure sideways profile view and do NOT use a top-down flat-lay view.
- Strict exclusions: NO feet, NO legs, NO ankles, NO socks, NO human model, NO hands, NO shoebox, NO floor/carpet/tile/bed/room/outdoor clutter.
- Preserve 100%% of authentic shoe details faithfully: exact colors and tones, material finish (leather, suede, mesh, canvas, satin, patent), embroidery/prints/patterns, straps, buckles, laces, eyelets, toe shape, sole thickness and color, heel height/shape, stitching, and logos. Do NOT invent, alter, remove, or simplify any detail.
- Background: seamless, uniform light neutral gray / warm off-white studio backdrop (#EDEBE8).
- Lighting: soft, even, diffused studio lighting with subtle natural contact shadows directly beneath the soles.
- Composition: centered with generous balanced margins on all four sides, crisp sharp focus.`, targetLine)

	case "Çanta":
		return fmt.Sprintf(`Create a clean, high-end Zara / Massimo Dutti / COS e-commerce studio product photograph of ONLY the bag shown in the input photo.%s
Strict requirements:
- Pose & Angle: upright front-three-quarter studio product photograph with the bag standing naturally on its base, straps and handles neatly shaped and positioned.
- Strict exclusions: NO human model, NO hands, NO arms, NO clothing, NO mannequin, NO hanger, NO bed/chair/table/floor/room/outdoor clutter, and NO other unrelated accessories.
- Preserve 100%% of authentic bag details faithfully: exact color and tone, leather/fabric/woven/straw texture, hardware (clasps, zippers, rings, chains), logo, stitching, handles, and proportions. Do NOT invent, alter, remove, or simplify any detail.
- Background: seamless, uniform light neutral gray / warm off-white studio backdrop (#EDEBE8).
- Lighting: soft, even, diffused studio lighting with a subtle natural contact shadow beneath the base.
- Composition: centered upright in frame with generous balanced margins on all four sides, crisp sharp focus.`, targetLine)

	case "Eşarp":
		return fmt.Sprintf(`Create a clean, high-end Zara / Massimo Dutti / COS e-commerce studio flat-lay photograph of ONLY the scarf or shawl shown in the input photo.%s
Strict requirements:
- Arrangement: clean overhead flat-lay studio product photograph showing ONLY the scarf/shawl neatly folded into a crisp symmetrical rectangle or square with gentle natural fabric edges.
- Strict exclusions: NO head, NO face, NO human model, NO mannequin, NO hands, NO pins, NO other clothing or accessories, NO background clutter.
- Preserve 100%% of authentic scarf details faithfully: exact colors, sheen, weave, texture, print/pattern/border, logos, and edge stitching/fringe. Do NOT invent, alter, remove, or simplify any pattern.
- Background: seamless, uniform light neutral gray / warm off-white studio backdrop (#EDEBE8).
- Lighting: soft, even, diffused overhead studio lighting with a very subtle natural contact shadow directly beneath the scarf.
- Composition: centered in frame with generous balanced margins on all four sides, crisp sharp focus.`, targetLine)

	case "Aksesuar":
		return fmt.Sprintf(`Create a clean, high-end luxury e-commerce studio product photograph of ONLY the single accessory shown in the input photo (Zara / Massimo Dutti / COS catalog aesthetic).%s
Strict requirements:
- Arrangement: crisp, centered studio product shot suited to the item (jewelry/brooch/anklet/hair accessory laid neatly and symmetrically flat-lay; neck scarf/fular/boyunluk neatly folded or softly draped flat-lay showing fringe/pattern; pair of gloves laid side-by-side cleanly; belt coiled or arranged cleanly; tie neatly laid vertical or loosely coiled, bow tie centered straight-on; sunglasses angled gently in 3/4 view; watch standing upright or neatly angled; hat/beanie centered upright).
- Strict exclusions: NO neck, NO ears, NO hands, NO wrists, NO ankles, NO face, NO head, NO hair, NO human model, NO mannequin, NO jewelry box/display stand clutter, and NO other unrelated clothing or accessories.
- Preserve 100%% of authentic accessory details faithfully: exact metal tone (gold, silver, rose gold, gunmetal), gemstones/pearls/beads, fabric knit/weave/fringe/print, leather grain and stitching, watch dial/hands/indices, eyewear frame shape and lens tint, buckles, clasps, engravings, logos, and proportions. Do NOT invent, alter, remove, or simplify any detail.
- Background: seamless, uniform warm off-white / soft light studio gray backdrop (#EDEBE8).
- Lighting: soft, even, diffused studio lighting with subtle natural reflections and a delicate contact shadow directly beneath the accessory.
- Composition: centered with generous balanced margins on all four sides, razor-sharp focus.`, targetLine)

	default:
		return fmt.Sprintf(`Create a clean, high-end e-commerce flat-lay / ghost-studio product photograph of ONLY the single target garment shown in the input photo (Zara / Massimo Dutti / COS catalog aesthetic).%s
Strict requirements:
- NO human model, NO mannequin, NO hanger, NO hands, NO head, NO body parts.
- If the input photo shows a person wearing the garment OR holding/wearing other items (such as bags, purses, shoes, coats, scarves, belts, or jewelry), COMPLETELY REMOVE the person, all body parts, and ALL other unrelated items and accessories. Keep ONLY the single target garment.
- Completely remove all background clutter including rooms, chairs, tables, mirrors, beds, sheets, blankets, pillows, floors, walls, doors, loose care tags, cords, and harsh sunlight/window shadows.
- Neatly arrange and smooth out wrinkles so the garment lies flat and symmetrical (collar, hood, neckline, sleeves, tiers, ruffles, pleats, waistband, and pants legs neatly aligned and naturally shaped) while keeping natural, realistic fabric drape and volume.
- Preserve 100%% of authentic garment details faithfully: exact fabric colors and tones, inner hood/lining colors, ruffles, tiers, lace, pleats, EVERY printed or embroidered word, letter, number, logo, and graphic with exact spelling and placement, pockets, zippers, buttons, eyelets, ribbed cuffs, hem, and real fabric texture. Do NOT invent, alter, remove, or simplify any graphic, tier, or detail.
- Background: seamless, uniform warm off-white / soft light studio gray backdrop (#EDEBE8).
- Lighting: soft, even, diffused overhead studio lighting with a very subtle natural contact shadow directly beneath the garment.
- Composition: centered upright in frame with generous balanced margins on all four sides, crisp sharp focus.`, targetLine)
	}
}

type touchUpRequest struct {
	ImagePath   string `json:"imagePath"`
	Category    string `json:"category"`
	SubCategory string `json:"subCategory"`
	Name        string `json:"name"`
}

func (h *Handler) AITouchUpImage(w http.ResponseWriter, r *http.Request) {
	if !h.requireGemini(w) {
		return
	}

	var req touchUpRequest
	if err := json.NewDecoder(r.Body).Decode(&req); err != nil || strings.TrimSpace(req.ImagePath) == "" {
		http.Error(w, "imagePath gerekli", http.StatusBadRequest)
		return
	}

	imgBytes, mimeType, err := h.readUploadedImage(req.ImagePath)
	if err != nil {
		http.Error(w, "Görsel okunamadı", http.StatusNotFound)
		return
	}

	res, ok := h.reserveCredits(w, r, 1, "touch_up")
	if !ok {
		return
	}
	defer res.Release()

	prompt := buildStudioTouchUpPrompt(req.Category, req.SubCategory, req.Name)
	outBytes, outMime, err := h.gemini.GenerateImageEditWithLabel(r.Context(), prompt, imgBytes, mimeType, "touch_up")
	if err != nil {
		if h.billing != nil {
			_ = h.billing.RefundReservation(r.Context(), res, err.Error())
		}
		http.Error(w, "Stüdyo fotoğrafı oluşturulamadı: "+err.Error(), http.StatusBadGateway)
		return
	}

	ext := ".jpg"
	switch {
	case strings.Contains(outMime, "png"):
		ext = ".png"
	case strings.Contains(outMime, "webp"):
		ext = ".webp"
	}

	owner := authmw.UserFromContext(r)
	filename, err := saveRawUploadForOwner(h.uploadsDir, owner, ext, outBytes)
	if err != nil {
		if h.billing != nil {
			_ = h.billing.RefundReservation(r.Context(), res, err.Error())
		}
		http.Error(w, "Görsel kaydedilemedi: "+err.Error(), http.StatusInternalServerError)
		return
	}
	if h.billing != nil {
		_ = h.billing.CommitReservation(r.Context(), res)
	}

	resp := map[string]string{
		"imagePath": filename,
	}
	if h.billing != nil {
		resp["touchUpToken"] = h.billing.IssueTouchUpToken(owner, filename)
	}

	w.Header().Set("Content-Type", "application/json")
	json.NewEncoder(w).Encode(resp)
}

// ─── AI Studio Photo Classifier ───

type checkStudioRequest struct {
	ImagePath string `json:"imagePath"`
	Category  string `json:"category"`
	Name      string `json:"name"`
}

type checkStudioResponse struct {
	IsStudioPhoto bool   `json:"isStudioPhoto"`
	Reason        string `json:"reason"`
}

func (h *Handler) AICheckStudioPhoto(w http.ResponseWriter, r *http.Request) {
	if !h.requireGemini(w) {
		return
	}

	var req checkStudioRequest
	if err := json.NewDecoder(r.Body).Decode(&req); err != nil || strings.TrimSpace(req.ImagePath) == "" {
		http.Error(w, "imagePath gerekli", http.StatusBadRequest)
		return
	}

	imgBytes, mimeType, err := h.readUploadedImage(req.ImagePath)
	if err != nil {
		http.Error(w, "Görsel okunamadı", http.StatusNotFound)
		return
	}
	if !h.requireQuota(w, r, billing.QuotaCheckStudio, 1, false) {
		return
	}

	systemPrompt := `You are a strict e-commerce photo quality classifier. Respond ONLY with valid JSON: {"isStudioPhoto": boolean, "reason": "short explanation"}.

Rubric:
- isStudioPhoto = true ONLY when the image is already a clean, product-only e-commerce studio photo showing ONLY the item on a plain uniform white, off-white, light gray, or neutral studio background, with NO human model, NO hands, NO legs/feet, NO body parts, NO room/bed/chair/floor/carpet/wall/door/hanger clutter, and NO unrelated accessories.
- Special rule for shoes (Category: Ayakkabı): clean studio product photos of shoes on a plain uniform studio backdrop MUST be marked isStudioPhoto = true whether photographed from a pure sideways profile OR a diagonal 3/4 view. Mark shoes false ONLY if worn on feet/legs, placed on a floor/carpet/bed/shoebox/outdoor surface, held in hand, or with a cluttered background.
- isStudioPhoto = false if ANY human/model/body part is visible (INCLUDING cropped headless e-commerce model photos wearing the dress, pants, skirt, coat, or top!), OR if photographed in a room, on a bed, on a floor, on a hanger against a wall/door, outdoors, or with unrelated items/bags/props in frame.`

	userPrompt := fmt.Sprintf("Classify this image. Item name: %q, Category: %q. Return JSON only.", strings.TrimSpace(req.Name), strings.TrimSpace(req.Category))

	raw, err := h.gemini.GenerateJSONWithImage(ai.WithFeature(r.Context(), "check_studio"), systemPrompt, userPrompt, imgBytes, mimeType, 0.1)
	if err != nil {
		http.Error(w, "Görsel sınıflandırılamadı: "+err.Error(), http.StatusBadGateway)
		return
	}

	var parsed checkStudioResponse
	if err := json.Unmarshal([]byte(raw), &parsed); err != nil {
		http.Error(w, "Geçersiz AI yanıtı: "+err.Error(), http.StatusBadGateway)
		return
	}

	w.Header().Set("Content-Type", "application/json")
	json.NewEncoder(w).Encode(parsed)
}

// ─── AI Mannequin Lookbook Generation ───

type mannequinRequest struct {
	PieceUids []string `json:"pieceUids"`
	Occasion  string   `json:"occasion"`
	Season    string   `json:"season"`
}

func mannequinSlotOrder(category string) int {
	switch category {
	case "Eşarp":
		return 0
	case "Elbise":
		return 1
	case "Üst Giyim", "Spor Giyim":
		return 2
	case "Dış Giyim":
		return 3
	case "Alt Giyim":
		return 4
	case "Çanta":
		return 5
	case "Ayakkabı":
		return 6
	default:
		return 7
	}
}

type ephemeralMannequinPiece struct {
	Name     string
	Category string
	Colors   string
	Fabric   string
	Bytes    []byte
	MimeType string
}

type mannequinRefEntry struct {
	category string
	label    string
	bytes    []byte
	mimeType string
}

func (h *Handler) generateMannequinBytes(
	ctx context.Context,
	owner string,
	pieceUids []string,
	extra *ephemeralMannequinPiece,
	featureLabel string,
) ([]byte, string, error) {
	return h.generateMannequinBytesInternal(ctx, owner, pieceUids, extra, featureLabel, false)
}

func (h *Handler) generateMannequin2x2Bytes(
	ctx context.Context,
	owner string,
	pieceUids []string,
	featureLabel string,
) ([]byte, string, error) {
	return h.generateMannequinBytesInternal(ctx, owner, pieceUids, nil, featureLabel, true)
}

func (h *Handler) generateMannequinBytesInternal(
	ctx context.Context,
	owner string,
	pieceUids []string,
	extra *ephemeralMannequinPiece,
	featureLabel string,
	isGrid2x2 bool,
) ([]byte, string, error) {
	owned, err := h.loadOwnedWardrobe(owner)
	if err != nil {
		return nil, "", err
	}
	ownedMap := make(map[string]ClothingItem, len(owned))
	for _, it := range owned {
		ownedMap[it.UID] = it
	}

	// Include wishlist items too so SuggestionDetailScreen works in wishlist mode
	wishRows, wishErr := h.db.Query(`SELECT uid, name, imagePath, category, colors, pattern, fit, fabric
		FROM clothing_items WHERE owner = ? AND isWishlist = 1`, owner)
	if wishErr == nil {
		defer wishRows.Close()
		for wishRows.Next() {
			var it ClothingItem
			if wishRows.Scan(&it.UID, &it.Name, &it.ImagePath, &it.Category, &it.Colors, &it.Pattern, &it.Fit, &it.Fabric) == nil {
				ownedMap[it.UID] = it
			}
		}
	}

	seen := map[string]bool{}
	var entries []mannequinRefEntry
	for _, u := range pieceUids {
		if it, ok := ownedMap[u]; ok && !seen[u] {
			seen[u] = true
			imgBytes, mimeType, readErr := h.readUploadedImage(it.ImagePath)
			if readErr != nil {
				continue
			}
			label := fmt.Sprintf("%s (%s", it.Category, it.Name)
			if it.Colors != "" {
				label += ", " + it.Colors
			}
			if it.Fabric != nil && *it.Fabric != "" {
				label += ", " + *it.Fabric
			}
			label += ")"
			entries = append(entries, mannequinRefEntry{
				category: it.Category,
				label:    label,
				bytes:    imgBytes,
				mimeType: mimeType,
			})
		}
	}

	if extra != nil && len(extra.Bytes) > 0 {
		label := fmt.Sprintf("%s (%s", extra.Category, extra.Name)
		if strings.TrimSpace(extra.Colors) != "" {
			label += ", " + strings.TrimSpace(extra.Colors)
		}
		if strings.TrimSpace(extra.Fabric) != "" {
			label += ", " + strings.TrimSpace(extra.Fabric)
		}
		label += ")"
		mimeType := strings.TrimSpace(extra.MimeType)
		if mimeType == "" {
			mimeType = "image/jpeg"
		}
		entries = append(entries, mannequinRefEntry{
			category: extra.Category,
			label:    label,
			bytes:    extra.Bytes,
			mimeType: mimeType,
		})
	}

	if len(entries) == 0 {
		return nil, "", fmt.Errorf("no valid piece images available")
	}

	sort.SliceStable(entries, func(i, j int) bool {
		return mannequinSlotOrder(entries[i].category) < mannequinSlotOrder(entries[j].category)
	})

	var images []ai.ImageInput
	hasScarf := false
	hasOuterwear := false
	hasTop := false
	hasBag := false
	hasShoes := false
	hasAccessory := false
	var itemDesc []string

	for _, e := range entries {
		images = append(images, ai.ImageInput{
			Bytes:    e.bytes,
			MimeType: e.mimeType,
			Label:    e.label,
		})
		itemDesc = append(itemDesc, "- "+e.label)

		switch e.category {
		case "Eşarp":
			hasScarf = true
		case "Dış Giyim":
			hasOuterwear = true
		case "Üst Giyim", "Spor Giyim":
			hasTop = true
		case "Çanta":
			hasBag = true
		case "Ayakkabı":
			hasShoes = true
		case "Aksesuar":
			hasAccessory = true
		}
	}

	gender := h.getUserGender(owner)
	isMen := gender == "men"

	var extraRules strings.Builder
	if !isMen && hasScarf {
		extraRules.WriteString("- HEADSCARF / EŞARP: Neatly wrap and drape the provided headscarf/shawl onto the mannequin's head and neck in a modest, polished Turkish hijab style matching the exact fabric color and subtle pattern shown.\n")
	}
	if hasOuterwear && hasTop {
		extraRules.WriteString("- LAYERING: Wear the coat/jacket/outerwear unbuttoned or slightly open over the sweater/top so BOTH the outerwear and the inner top are clearly visible.\n")
	}
	if hasBag {
		extraRules.WriteString("- BAG: Place the provided bag naturally held in the mannequin's hand/wrist or resting neatly on its forearm/shoulder so its exact design, handle, hardware, and pattern are clearly visible.\n")
	}
	if hasShoes {
		extraRules.WriteString("- SHOES: Put the exact provided shoes/boots cleanly on the mannequin's feet, standing flat on the studio floor.\n")
	}
	if hasAccessory {
		extraRules.WriteString("- ACCESSORIES / AKSESUAR: Style every provided accessory naturally on the mannequin in its proper position — neck scarves (Atkı/Fular/Boyunluk) draped or wrapped naturally around the NECK AND SHOULDERS (NEVER on the head, even if a separate Eşarp headscarf is also worn); beanie/hat (Bere/Şapka) neatly on top of the head; gloves (Eldiven) worn on the mannequin's hands; tie/bow tie (Kravat/Papyon) neatly tied at the shirt collar; brooch (Broş) pinned on the lapel/chest; necklace draped cleanly around the neck/collar; belt threaded neatly at the waist; watch/bracelet on the wrist; ring on a finger; anklet at the ankle; hair accessory styled subtly without adding hair; sunglasses/earrings styled naturally without adding human features — preserving exact metallic finish, knit/weave texture, color, and proportions.\n")
	}

	mannequinDesc := "a SINGLE minimalist featureless matte off-white/soft plaster female boutique mannequin"
	mannequinRule := "Smooth, featureless, matte light off-white/porcelain abstract female fashion mannequin with NO human face, NO eyes/lips/nose, NO human skin, NO real hair, NO wig."
	if isMen {
		mannequinDesc = "a SINGLE minimalist featureless matte off-white/soft plaster athletic male boutique mannequin (broad shoulders, masculine proportions, men's lookbook styling)"
		mannequinRule = "Smooth, featureless, matte light off-white/porcelain abstract MALE fashion mannequin with broad shoulders and masculine proportions, NO human face, NO eyes/lips/nose, NO human skin, NO real hair, NO beard, NO wig."
	}

	var prompt string
	var imgCfg *ai.ImageConfig
	if isGrid2x2 {
		imgCfg = &ai.ImageConfig{
			AspectRatio: "3:4",
			ImageSize:   "1K",
		}
		prompt = fmt.Sprintf(`Create a high-end luxury fashion e-commerce TURNAROUND / ORTHOGRAPHIC MULTI-VIEW studio sheet showing the EXACT SAME %s wearing ALL of the provided reference garments together as one complete styled outfit.

LAYOUT (STRICT GRID):
A clean 2 columns x 2 rows grid (4 total full-body views, equal-sized invisible cells).

VIEWPOINTS (left-to-right, top-to-bottom):
Row 1, Col 1: Front view (0°), facing directly toward the camera.
Row 1, Col 2: Side profile view (90°), facing straight toward the RIGHT edge of the image.
Row 2, Col 1: Back view (180°), facing directly away from the camera.
Row 2, Col 2: Side profile view (270°), facing straight toward the LEFT edge of the image (OPPOSITE direction of Row 1 Col 2).

Items to wear (include EVERY single item faithfully and IDENTICALLY across all 4 viewpoints):
%s

Strict rules:
- MANNEQUIN ONLY: %s
- EXACT CONSISTENCY: Same exact height, head position, floor line, fabric color, pattern/stripes, garment length, headscarf drape (with tied tails visible in side and back views), bag, shoes, and accessories across ALL 4 angles.
- FIDELITY: Preserve 100%% of every reference garment's exact color, shade, texture, knit/weave, pattern, print, logo, buttons, zippers, lapels, pockets, cuffs, sole shape, and silhouette. Ignore any human models, extra jackets, or mismatched shoes that may appear in the reference photos — take ONLY the specified garment from each reference photo.
- %s
- CLEAN UNIFORM GRID: ONE continuous seamless warm off-white studio backdrop (#EDEBE8) and matching smooth studio floor with subtle natural floor shadow beneath each mannequin's feet. NO grid divider lines, NO borders, NO frames, NO text labels, NO numbers, NO watermarks, NO pedestals.
- ALIGNMENT: Keep every mannequin strictly centered inside its equal-sized invisible quadrant with identical scale and generous balanced top/bottom margin so the image can be sliced cleanly into 4 swipeable frames.`, mannequinDesc, strings.Join(itemDesc, "\n"), mannequinRule, strings.TrimSpace(extraRules.String()))
	} else {
		prompt = fmt.Sprintf(`Create a full-body, high-end luxury fashion e-commerce lookbook photograph (vertical 2:3 portrait framing) of %s wearing ALL of the provided reference garments together as one complete styled outfit.

Items to wear (include EVERY single item faithfully):
%s

Strict rules:
- MANNEQUIN ONLY: %s
- FIDELITY: Preserve 100%% of every reference garment's exact color, shade, texture, knit/weave, pattern, print, logo, buttons, zippers, lapels, pockets, cuffs, sole shape, and silhouette. Ignore any human models, extra jackets, or mismatched shoes that may appear in the reference photos — take ONLY the specified garment from each reference photo (for example, ONLY the pants from the pants photo).
- %s
- BACKGROUND & LIGHTING: Seamless uniform warm off-white studio backdrop (#EDEBE8) and matching smooth studio floor, soft diffused fashion-studio lighting, subtle natural floor shadow beneath the mannequin's feet.
- FRAMING: Centered full-body head-to-toe shot with generous balanced margin above the head and below the shoes. Nothing cropped. Sharp crisp focus.`, mannequinDesc, strings.Join(itemDesc, "\n"), mannequinRule, strings.TrimSpace(extraRules.String()))
	}

	return h.gemini.GenerateMannequinImageWithConfig(ctx, prompt, images, featureLabel, imgCfg)
}

func (h *Handler) AIGenerateMannequin(w http.ResponseWriter, r *http.Request) {
	if !h.requireGemini(w) {
		return
	}
	owner := authmw.UserFromContext(r)

	var req mannequinRequest
	if err := json.NewDecoder(r.Body).Decode(&req); err != nil || len(req.PieceUids) == 0 {
		http.Error(w, "pieceUids gerekli", http.StatusBadRequest)
		return
	}

	res, ok := h.reserveCredits(w, r, 2, "mannequin")
	if !ok {
		return
	}
	defer res.Release()

	outBytes, outMime, err := h.generateMannequin2x2Bytes(r.Context(), owner, req.PieceUids, "mannequin")
	if err != nil {
		if h.billing != nil {
			_ = h.billing.RefundReservation(r.Context(), res, err.Error())
		}
		if strings.Contains(err.Error(), "no valid piece images") {
			http.Error(w, "Parça görselleri okunamadı", http.StatusNotFound)
			return
		}
		http.Error(w, "Manken fotoğrafı oluşturulamadı: "+err.Error(), http.StatusBadGateway)
		return
	}

	// Slice 2x2 turnaround into 4 individual portrait frames (<uuid>_4v.jpg, _v1.._v3).
	if sliced, sliceErr := slice2x2GridToJPEG(outBytes); sliceErr == nil {
		primary, allViews, saveErr := saveMannequinViewsForOwner(h.uploadsDir, authmw.UserFromContext(r), sliced)
		if saveErr != nil {
			if h.billing != nil {
				_ = h.billing.RefundReservation(r.Context(), res, saveErr.Error())
			}
			http.Error(w, "Görsel kaydedilemedi: "+saveErr.Error(), http.StatusInternalServerError)
			return
		}
		if h.billing != nil {
			_ = h.billing.CommitReservation(r.Context(), res)
		}
		w.Header().Set("Content-Type", "application/json")
		json.NewEncoder(w).Encode(map[string]any{
			"imagePath": primary,
			"views":     allViews,
		})
		return
	}

	// Fallback if returned image format cannot be sliced (e.g. rare webp): save single image cleanly.
	ext := ".jpg"
	switch {
	case strings.Contains(outMime, "png"):
		ext = ".png"
	case strings.Contains(outMime, "webp"):
		ext = ".webp"
	}

	filename, err := saveRawUploadForOwner(h.uploadsDir, authmw.UserFromContext(r), ext, outBytes)
	if err != nil {
		if h.billing != nil {
			_ = h.billing.RefundReservation(r.Context(), res, err.Error())
		}
		http.Error(w, "Görsel kaydedilemedi: "+err.Error(), http.StatusInternalServerError)
		return
	}
	if h.billing != nil {
		_ = h.billing.CommitReservation(r.Context(), res)
	}

	w.Header().Set("Content-Type", "application/json")
	json.NewEncoder(w).Encode(map[string]any{
		"imagePath": filename,
		"views":     []string{filename},
	})
}

// ─── AI Weighted Color Extraction (Primary / Secondary / Accent + %) ───

type extractColorsRequest struct {
	ImagePath string `json:"imagePath"`
	Name      string `json:"name"`
	Category  string `json:"category"`
}

type extractColorsAIResponse struct {
	Colors []aiColor `json:"colors"`
}

func (h *Handler) AIExtractColors(w http.ResponseWriter, r *http.Request) {
	if !h.requireGemini(w) {
		return
	}

	var req extractColorsRequest
	if err := json.NewDecoder(r.Body).Decode(&req); err != nil || strings.TrimSpace(req.ImagePath) == "" {
		http.Error(w, "imagePath gerekli", http.StatusBadRequest)
		return
	}

	imgBytes, mimeType, err := h.readUploadedImage(req.ImagePath)
	if err != nil {
		http.Error(w, "Görsel okunamadı", http.StatusNotFound)
		return
	}
	if !h.requireQuota(w, r, billing.QuotaExtractColors, 1, false) {
		return
	}

	lang := requestLang(r)
	sysPrompt := `Sen bir moda renk analiz uzmanısın. Verilen fotoğrafta SADECE hedef kıyafetin kendisine ait renkleri çıkar.` + aiOutputLangRule(lang) + `
Kurallar:
- Arka plan, zemin, yatak, askı, manken, insan teni, saç veya kombine ait diğer kıyafetlerin renklerini KESİNLİKLE YOK SAY.
- Kıyafetin kendi renklerinden en fazla 3 renk döndür:
  * "primary": baskın ana renk
  * "secondary": varsa önemli ikinci renk
  * "accent": varsa küçük vurgu/baskı/dikiş/astar/aksesuar rengi
- Tek renk düz kıyafetlerde sadece 1 renk (percentage: 100, role: "primary") döndür.
- Her renk için gözlenen GERÇEK tonun # olmadan 6 haneli büyük harf hex kodunu (ör. "4A5D7A", "C8B9A6"), kısa renk adını (aktif çıktı dilinde) ve toplamı TAM 100 olacak tamsayı yüzde oranını ver.
- Sadece geçerli JSON döndür:
{"colors":[{"name":"...","hex":"4A5D7A","percentage":80,"role":"primary"},{"name":"...","hex":"E5E0D8","percentage":20,"role":"secondary"}]}`

	userPrompt := "Bu kıyafetin renklerini yüzde oranları ve gerçek hex kodlarıyla çıkar."
	if strings.TrimSpace(req.Name) != "" || strings.TrimSpace(req.Category) != "" {
		userPrompt = fmt.Sprintf("Hedef kıyafet: %q (Kategori: %q). Sadece bu parçanın renklerini yüzde oranları ve gerçek hex kodlarıyla çıkar.", req.Name, req.Category)
	}

	raw, err := h.gemini.GenerateJSONWithImage(ai.WithFeature(r.Context(), "extract_colors"), sysPrompt, userPrompt, imgBytes, mimeType, 0.1)
	if err != nil {
		http.Error(w, "Renk analizi başarısız: "+err.Error(), http.StatusBadGateway)
		return
	}

	var parsed extractColorsAIResponse
	if err := json.Unmarshal([]byte(raw), &parsed); err != nil {
		http.Error(w, "AI yanıtı ayrıştırılamadı", http.StatusBadGateway)
		return
	}

	norm := normalizeAIColors(parsed.Colors)
	if len(norm) == 0 {
		http.Error(w, "Geçerli renk bulunamadı", http.StatusBadGateway)
		return
	}

	w.Header().Set("Content-Type", "application/json")
	json.NewEncoder(w).Encode(map[string]any{
		"colors":     norm,
		"serialized": serializeAIColors(norm),
	})
}

// ─── #42: AI Outfit Recreation from Any Given Image ───

type recreateOutfitRequest struct {
	ImagePath  string `json:"imagePath"`
	HijabiMode bool   `json:"hijabiMode"`
}

type recreatedOutfit struct {
	Title        string   `json:"title"`
	Reason       string   `json:"reason"`
	MatchPercent int      `json:"matchPercent"`
	PieceUids    []string `json:"pieceUids"`
	Occasion     string   `json:"occasion"`
	Season       string   `json:"season"`
}

type recreateOutfitAIResponse struct {
	Summary string            `json:"summary"`
	Outfits []recreatedOutfit `json:"outfits"`
}

func (h *Handler) AIRecreateOutfit(w http.ResponseWriter, r *http.Request) {
	if !h.requireGemini(w) {
		return
	}
	owner := authmw.UserFromContext(r)

	var req recreateOutfitRequest
	if err := json.NewDecoder(r.Body).Decode(&req); err != nil || strings.TrimSpace(req.ImagePath) == "" {
		http.Error(w, "imagePath gerekli", http.StatusBadRequest)
		return
	}

	imgBytes, mimeType, err := h.readUploadedImage(req.ImagePath)
	if err != nil {
		http.Error(w, "Görsel okunamadı", http.StatusNotFound)
		return
	}

	owned, err := h.loadOwnedWardrobe(owner)
	if err != nil {
		http.Error(w, err.Error(), http.StatusInternalServerError)
		return
	}
	if len(owned) < 2 {
		http.Error(w, "Kombin kurmak için gardıropta yeterli parça yok", http.StatusBadRequest)
		return
	}
	if !h.requireQuota(w, r, billing.QuotaFitCheck, 1, false) {
		return
	}

	ownedMap := make(map[string]ClothingItem, len(owned))
	wardrobeLines := make([]string, 0, len(owned))
	for _, it := range owned {
		ownedMap[it.UID] = it
		wardrobeLines = append(wardrobeLines, formatItemSummary(it))
	}

	gender := h.getUserGender(owner)
	isMen := gender == "men"
	if isMen {
		req.HijabiMode = false
	}

	styleRule := "Tesettür Modu KAPALI."
	if isMen {
		styleRule = "ERKEK GARDIROBU: Elbise/Eşarp/Kadın parçaları önerme; sadece erkek giyimine uygun parçalar seç."
	} else if req.HijabiMode {
		styleRule = "Tesettür Modu AÇIK: Her öneride mutlaka tam 1 adet Eşarp (category=Eşarp) bulunmalı."
	}

	lang := requestLang(r)
	sysPrompt := `Sen bir moda stilisti eşleştirme motorusun. Verilen herhangi bir ilham/kombin fotoğrafını analiz et (silüet, renk paleti, katmanlama, kumaş, stil ve ortam) ve SADECE kullanıcının kendi gardırobundaki gerçek parçalarla bu görünüme EN YAKIN en fazla 3 alternatif kombin oluştur.
` + gardropVoiceFor(lang) + aiOutputLangRule(lang) + `
Kurallar:
- Yalnızca gardıropta gerçekten var olan uid'leri kullan. Asla uydurma uid yazma.
- Her kombin tam ve giyilebilir olmalı: YA 1 Elbise YA DA (1 Üst Giyim/Spor Giyim + 1 Alt Giyim) + mümkünse 1 Ayakkabı (+ gerekirse Dış Giyim/Çanta/Eşarp) + uyumluysa 1-2 Aksesuar (zorunlu değil ama önerilir; aynı alt kategoriden en fazla 1 adet).
- Her kategoriden EN FAZLA 1 parça seç (Aksesuar hariç: farklı alt kategorilerden en fazla 2 adet).
- ` + styleRule + `
- matchPercent: fotoğraf ile kurulan kombinin renk/silüet/stil benzerlik tahmini (0-100 arası tamsayı).
- summary: fotoğraftaki kombini özetleyen 1 kısa cümle.
- Sadece geçerli JSON döndür:
{"summary":"...","outfits":[{"title":"2-4 kelimelik ad","reason":"kısa açıklama","matchPercent":85,"pieceUids":["uid1","uid2"],"occasion":"Günlük","season":"Sonbahar"}]}`

	userPrompt := "Bu görseldeki kombini gardırobumdaki parçalarla yeniden oluştur.\n\nGardırop:\n" + strings.Join(wardrobeLines, "\n")
	raw, err := h.gemini.GenerateJSONWithImage(ai.WithFeature(r.Context(), "recreate_outfit"), sysPrompt, userPrompt, imgBytes, mimeType, 0.25)
	if err != nil {
		http.Error(w, "Kombin eşleştirme başarısız: "+err.Error(), http.StatusBadGateway)
		return
	}

	var parsed recreateOutfitAIResponse
	if err := json.Unmarshal([]byte(raw), &parsed); err != nil {
		http.Error(w, "AI yanıtı ayrıştırılamadı", http.StatusBadGateway)
		return
	}

	valid := make([]recreatedOutfit, 0, len(parsed.Outfits))
	for _, o := range parsed.Outfits {
		fixedUids, ok := enforceVoiceOutfitConstraints(
			o.PieceUids,
			owned,
			ownedMap,
			map[string]bool{},
			req.HijabiMode,
			false,
			o.Season,
		)
		if !ok {
			continue
		}
		o.PieceUids = fixedUids
		if o.MatchPercent < 0 {
			o.MatchPercent = 0
		}
		if o.MatchPercent > 100 {
			o.MatchPercent = 100
		}
		valid = append(valid, o)
	}

	w.Header().Set("Content-Type", "application/json")
	json.NewEncoder(w).Encode(recreateOutfitAIResponse{
		Summary: strings.TrimSpace(parsed.Summary),
		Outfits: valid,
	})
}
