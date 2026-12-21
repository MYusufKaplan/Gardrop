package handlers

import (
	"database/sql"
	"encoding/json"
	"fmt"
	"net/http"
	"os"
	"path/filepath"
	"sort"
	"strings"
	"time"

	"gardrop-server/internal/ai"
	authmw "gardrop-server/internal/middleware"

	"github.com/google/uuid"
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

	sysPrompt := `Sen bir moda editörüsün. Verilen kombin parçalarına bakarak 2-4 kelimelik akılda kalıcı, şık bir Türkçe kombin adı üret.
Örnekler: "Krem Monokrom Ofis", "Rahat Hafta Sonu Denim", "Toprak Tonlu Şıklık", "Siyah Beyaz Sokak".
Sadece JSON döndür: {"name":"..."}`

	userPrompt := fmt.Sprintf("Ortam: %s\nMevsim: %s\nParçalar:\n%s", req.Occasion, req.Season, strings.Join(lines, "\n"))
	raw, err := h.gemini.GenerateJSON(r.Context(), sysPrompt, userPrompt, 0.4)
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

	sysPrompt := `Sen Türkçe konuşan, gardırop kataloğunu kullanıcının sesli komutlarıyla anlık olarak şekillendiren ve daraltan akıllı bir stilist motorusun.
Görevin sohbet balonu yazmak değil, kullanıcının söylediği her cümleye göre ekrandaki kombin veya kıyafet kataloğunu canlı olarak güncellemektir:
1. Kullanıcı konuşmayı bitiriyorsa ("teşekkürler", "tamam", "bitti", "sağ ol", "yeterli", "kapat" gibi): shouldEnd=true dön, mevcut listeyi koru ve kısa veda yaz.
2. Kullanıcı belirli kıyafetleri arıyorsa ("mavi üstlerimi göster", "kışlık botlarım neler", "sadece keten pantolonlar"): mode="items", itemUids=[eşleşen gerçek uid'ler], suggestedOutfits=[].
3. Kullanıcı kombin istiyorsa veya mevcut ekrandaki kombinleri değiştiriyorsa:
   - "ilkini beğendim ama ayakkabıyı siyah mary jane yap" -> 1. kombini koruyup sadece ayakkabı uid'sini siyah mary jane uid'si ile değiştir, diğer alternatifleri de buna göre güncelle.
   - "aslında mavi bir şeyler düşünmüştüm" -> aktif filtreleri güncelleyip mavi parçalar içeren yeni kombinler üret.
   - "siyah jean ve mary jane giyeceğim üstüne ne giysem?" -> o 2 parçayı sabitleyip (pieceUids içinde tut) üstüne en uyumlu farklı üst/dış giyim/eşarp kombinleri üret!
4. Yalnızca gardıropta gerçekten var olan uid'leri kullan. Asla uydurma uid yazma.
5. ZORUNLU KOMBİN KURALLARI (asla ihlal etme):
   - Her kombin tam ve giyilebilir olmalı: YA 1 adet Elbise YA DA (1 adet Üst Giyim/Spor Giyim + 1 adet Alt Giyim) içermeli. Elbise ile Alt Giyim/Üst Giyim'i aynı kombinde birleştirme.
   - Her kategoriden EN FAZLA 1 parça koy: en fazla 1 Eşarp, 1 Ayakkabı, 1 Alt Giyim, 1 Üst Giyim/Spor Giyim, 1 Elbise, 1 Dış Giyim, 1 Çanta. Asla 2 eşarp, 2 ayakkabı, 2 pantolon veya 2 dış giyim koyma.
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

	raw, err := h.gemini.GenerateJSON(r.Context(), sysPrompt, userPrompt, 0.25)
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
	var kept []ClothingItem

	for _, u := range pieceUids {
		it, ok := ownedMap[u]
		if !ok || seenUID[u] {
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
	owner := authmw.UserFromContext(r)

	owned, err := h.loadOwnedWardrobe(owner)
	if err != nil {
		http.Error(w, err.Error(), http.StatusInternalServerError)
		return
	}
	if len(owned) < 3 {
		w.Header().Set("Content-Type", "application/json")
		json.NewEncoder(w).Encode(styleDNAResponse{
			Archetype: "Yeni Gardırop",
			Summary:   "Stil DNA'nı çıkarabilmek için en az 3 parça eklemelisin.",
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
JSON şeması:
{"archetype":"2-4 kelimelik stil arketipi (ör. Modern Minimalist Zarafet)","summary":"3 cümlelik Türkçe kişisel stil özeti","signatureColors":[{"name":"Türkçe renk adı","hex":"1C2833"}],"favoriteFits":["..."],"favoriteFabrics":["..."],"styleTips":["stilini daha da güçlendirecek 2-3 pratik Türkçe öneri"]}`

	userPrompt := fmt.Sprintf(
		"Favori / Yüksek Puanlı Kombinler:\n%s\n\nGardırop Parçaları:\n%s",
		strings.Join(topOutfits, "\n"), strings.Join(wardrobeLines, "\n"),
	)

	raw, err := h.gemini.GenerateJSON(r.Context(), sysPrompt, userPrompt, 0.3)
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

func (h *Handler) AIAuditWardrobe(w http.ResponseWriter, r *http.Request) {
	if !h.requireGemini(w) {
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

	ownedSet := make(map[string]bool, len(owned))
	var lines []string
	for _, it := range owned {
		ownedSet[it.UID] = true
		lines = append(lines, formatItemSummary(it))
	}

	sysPrompt := `Sen titiz bir gardırop veri denetçisisin. Verilen kıyafetlerin ad, kategori, alt kategori, kumaş, kesim, mevsim ve kullanım etiketleri arasındaki bariz tutarsızlıkları tespit et.
Örnek: Adı "Yün Palto" olan parçada mevsim "Yaz" yazıyorsa veya kumaşı "Keten" ise uyar; adı "Spor Tayt" olan parçada kullanım "Resmi" ise uyar.
Yalnızca KESİN ve belirgin tutarsızlıkları bildir (en fazla 12 sorun). Sorun yoksa boş liste döndür.
` + gardropTaxonomyPrompt + `
Geçerli field değerleri sadece: "subCategory", "fit", "fabric", "season", "occasion", "pattern".
Sadece JSON döndür:
{"issues":[{"itemUid":"...","field":"season","currentValue":"Yaz","suggestedValue":"Sonbahar,Kış","reason":"kısa Türkçe açıklama"}]}`

	raw, err := h.gemini.GenerateJSON(r.Context(), sysPrompt, strings.Join(lines, "\n"), 0.15)
	if err != nil {
		http.Error(w, "Denetim başarısız: "+err.Error(), http.StatusBadGateway)
		return
	}

	var out auditResponse
	if err := json.Unmarshal([]byte(raw), &out); err != nil {
		http.Error(w, "AI yanıtı ayrıştırılamadı", http.StatusBadGateway)
		return
	}

	allowedFields := map[string]bool{
		"subCategory": true,
		"fit":         true,
		"fabric":      true,
		"season":      true,
		"occasion":    true,
		"pattern":     true,
	}
	valid := make([]auditIssue, 0, len(out.Issues))
	for _, iss := range out.Issues {
		if ownedSet[iss.ItemUid] && allowedFields[iss.Field] && strings.TrimSpace(iss.SuggestedValue) != "" {
			valid = append(valid, iss)
		}
	}
	out.Issues = valid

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

	sysPrompt := `Sen bir kombin düzenleyicisisin. Verilen kayıtlı kombinleri 3 ile 6 arasında anlaşılır Türkçe klasöre grupla.
Örnek klasör adları: "Günlük Rahat", "İş & Ofis", "Şık & Özel", "Hafta Sonu", "Kış Favorileri".
Her kombin uid'si için mutlaka bir klasör ata. Sadece JSON döndür:
{"assignments":[{"outfitUid":"...","folder":"..."}]}`

	raw, err := h.gemini.GenerateJSON(r.Context(), sysPrompt, strings.Join(lines, "\n"), 0.2)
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

const studioTouchUpPrompt = `Create a clean, high-end e-commerce flat-lay studio product photograph of ONLY the garment shown in the input photo (Zara / Massimo Dutti / COS catalog aesthetic).

Strict requirements:
- NO human model, NO mannequin, NO hanger, NO hands, NO body parts.
- Isolate ONLY the single main garment. Completely remove all background clutter including beds, sheets, blankets, pillows, floors, loose care tags, cords, and harsh sunlight/window shadows.
- Neatly arrange and smooth out wrinkles so the garment lies flat and symmetrical (hood or collar neatly centered and shaped, sleeves neatly aligned down both sides, pants legs straight, shoes or bags cleanly centered) while keeping natural, realistic fabric drape and volume.
- Preserve 100% of authentic garment details faithfully: exact fabric colors and tones, inner hood/lining colors, EVERY printed or embroidered word, letter, number, logo, and graphic with exact spelling and placement, kangaroo pockets, zippers, buttons, eyelets, ribbed cuffs, hem, and real fabric texture. Do NOT invent, alter, remove, or simplify any graphic or text.
- Background: seamless, uniform warm off-white / soft light studio gray backdrop (#EDEBE8).
- Lighting: soft, even, diffused overhead studio lighting with a very subtle natural contact shadow directly beneath the garment.
- Composition: centered upright in frame with generous balanced margins on all four sides, crisp sharp focus.`

type touchUpRequest struct {
	ImagePath string `json:"imagePath"`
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

	outBytes, outMime, err := h.gemini.GenerateImageEdit(r.Context(), studioTouchUpPrompt, imgBytes, mimeType)
	if err != nil {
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

	filename := uuid.New().String() + ext
	dstPath := filepath.Join(h.uploadsDir, filename)
	if err := os.WriteFile(dstPath, outBytes, 0o644); err != nil {
		http.Error(w, "Görsel kaydedilemedi: "+err.Error(), http.StatusInternalServerError)
		return
	}

	w.Header().Set("Content-Type", "application/json")
	json.NewEncoder(w).Encode(map[string]string{
		"imagePath": filename,
	})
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

	owned, err := h.loadOwnedWardrobe(owner)
	if err != nil {
		http.Error(w, err.Error(), http.StatusInternalServerError)
		return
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
	var pieces []ClothingItem
	for _, u := range req.PieceUids {
		if it, ok := ownedMap[u]; ok && !seen[u] {
			seen[u] = true
			pieces = append(pieces, it)
		}
	}
	if len(pieces) == 0 {
		http.Error(w, "Geçerli parça bulunamadı", http.StatusBadRequest)
		return
	}

	sort.SliceStable(pieces, func(i, j int) bool {
		return mannequinSlotOrder(pieces[i].Category) < mannequinSlotOrder(pieces[j].Category)
	})

	var images []ai.ImageInput
	hasScarf := false
	hasOuterwear := false
	hasTop := false
	hasBag := false
	hasShoes := false
	var itemDesc []string

	for _, it := range pieces {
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

		images = append(images, ai.ImageInput{
			Bytes:    imgBytes,
			MimeType: mimeType,
			Label:    label,
		})
		itemDesc = append(itemDesc, "- "+label)

		switch it.Category {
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
		}
	}

	if len(images) == 0 {
		http.Error(w, "Parça görselleri okunamadı", http.StatusNotFound)
		return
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

	mannequinDesc := "a SINGLE minimalist featureless matte off-white/soft plaster female boutique mannequin"
	mannequinRule := "Smooth, featureless, matte light off-white/porcelain abstract female fashion mannequin with NO human face, NO eyes/lips/nose, NO human skin, NO real hair, NO wig."
	if isMen {
		mannequinDesc = "a SINGLE minimalist featureless matte off-white/soft plaster athletic male boutique mannequin (broad shoulders, masculine proportions, men's lookbook styling)"
		mannequinRule = "Smooth, featureless, matte light off-white/porcelain abstract MALE fashion mannequin with broad shoulders and masculine proportions, NO human face, NO eyes/lips/nose, NO human skin, NO real hair, NO beard, NO wig."
	}

	prompt := fmt.Sprintf(`Create a full-body, high-end luxury fashion e-commerce lookbook photograph (vertical 2:3 portrait framing) of %s wearing ALL of the provided reference garments together as one complete styled outfit.

Items to wear (include EVERY single item faithfully):
%s

Strict rules:
- MANNEQUIN ONLY: %s
- FIDELITY: Preserve 100%% of every reference garment's exact color, shade, texture, knit/weave, pattern, print, logo, buttons, zippers, lapels, pockets, cuffs, sole shape, and silhouette. Ignore any human models, extra jackets, or mismatched shoes that may appear in the reference photos — take ONLY the specified garment from each reference photo (for example, ONLY the pants from the pants photo).
- %s
- BACKGROUND & LIGHTING: Seamless uniform warm off-white studio backdrop (#EDEBE8) and matching smooth studio floor, soft diffused fashion-studio lighting, subtle natural floor shadow beneath the mannequin's feet.
- FRAMING: Centered full-body head-to-toe shot with generous balanced margin above the head and below the shoes. Nothing cropped. Sharp crisp focus.`, mannequinDesc, strings.Join(itemDesc, "\n"), mannequinRule, strings.TrimSpace(extraRules.String()))

	outBytes, outMime, err := h.gemini.GenerateMannequinImage(r.Context(), prompt, images)
	if err != nil {
		http.Error(w, "Manken fotoğrafı oluşturulamadı: "+err.Error(), http.StatusBadGateway)
		return
	}

	ext := ".jpg"
	switch {
	case strings.Contains(outMime, "png"):
		ext = ".png"
	case strings.Contains(outMime, "webp"):
		ext = ".webp"
	}

	filename := uuid.New().String() + ext
	dstPath := filepath.Join(h.uploadsDir, filename)
	if err := os.WriteFile(dstPath, outBytes, 0o644); err != nil {
		http.Error(w, "Görsel kaydedilemedi: "+err.Error(), http.StatusInternalServerError)
		return
	}

	w.Header().Set("Content-Type", "application/json")
	json.NewEncoder(w).Encode(map[string]string{
		"imagePath": filename,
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

	sysPrompt := `Sen bir moda renk analiz uzmanısın. Verilen fotoğrafta SADECE hedef kıyafetin kendisine ait renkleri çıkar.
Kurallar:
- Arka plan, zemin, yatak, askı, manken, insan teni, saç veya kombine ait diğer kıyafetlerin renklerini KESİNLİKLE YOK SAY.
- Kıyafetin kendi renklerinden en fazla 3 renk döndür:
  * "primary": baskın ana renk
  * "secondary": varsa önemli ikinci renk
  * "accent": varsa küçük vurgu/baskı/dikiş/astar/aksesuar rengi
- Tek renk düz kıyafetlerde sadece 1 renk (percentage: 100, role: "primary") döndür.
- Her renk için gözlenen GERÇEK tonun # olmadan 6 haneli büyük harf hex kodunu (ör. "4A5D7A", "C8B9A6"), kısa Türkçe adını (ör. "Dumanlı Mavi", "Bej") ve toplamı TAM 100 olacak tamsayı yüzde oranını ver.
- Sadece geçerli JSON döndür:
{"colors":[{"name":"...","hex":"4A5D7A","percentage":80,"role":"primary"},{"name":"...","hex":"E5E0D8","percentage":20,"role":"secondary"}]}`

	userPrompt := "Bu kıyafetin renklerini yüzde oranları ve gerçek hex kodlarıyla çıkar."
	if strings.TrimSpace(req.Name) != "" || strings.TrimSpace(req.Category) != "" {
		userPrompt = fmt.Sprintf("Hedef kıyafet: %q (Kategori: %q). Sadece bu parçanın renklerini yüzde oranları ve gerçek hex kodlarıyla çıkar.", req.Name, req.Category)
	}

	raw, err := h.gemini.GenerateJSONWithImage(r.Context(), sysPrompt, userPrompt, imgBytes, mimeType, 0.1)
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
