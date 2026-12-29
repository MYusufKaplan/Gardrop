package handlers

import (
	"context"
	"database/sql"
	"encoding/json"
	"fmt"
	"html"
	"io"
	"net/http"
	"net/url"
	"os"
	"regexp"
	"sort"
	"strings"
	"sync"
	"time"

	"gardrop-server/internal/ai"
	"gardrop-server/internal/billing"
	authmw "gardrop-server/internal/middleware"
)

const gardropVoicePrompt = `Ruella üslup ve ses tonu ("samimi, şık ve dürüst en yakın arkadaş"):
- Doğal Türkçe kullan ve kullanıcıya "sen" diye hitap et.
- Sıcak, gözlemci ve açık sözlü ol; soğuk/robotik bir sistem ya da aşırı resmi bir danışman gibi konuşma.
- Abartılı ünlem, ergen argosu, yapay iltifat veya emoji spamı kullanma.
- Sıfır suçluluk duygusu: giyilmeyen parçalar veya eksikler için asla yargılayıcı olma, teşvik edici ve hafif bir dil kullan.
- Alışveriş kontrollerinde dürüst ol: iyi parçayı destekle ama benzeri dolapta varsa veya kullanım alanı darsa çekinmeden söyle.
- Varsayılan dil cinsiyet açısından doğal olsun; erkek gardırobu veya farklı tarzlarda da tamamen doğal duyulsun.`

const gardropVoicePromptEn = `Ruella voice and tone ("stylish, warm, honest best friend"):
- Write in crisp, natural English and speak warmly to the user ("you").
- Be warm, observant, and genuinely candid — never robotic, stiff, or overly formal.
- Avoid excessive exclamation marks, teenage slang, fake flattery, or emoji spam.
- Zero guilt: never judge unworn pieces or wardrobe gaps; stay encouraging and light.
- Be honest on shopping checks: celebrate great additions, and candidly flag duplicates or narrow versatility.
- Keep default phrasing gender-natural so it feels effortless for men's wardrobes and broader styles too.`

func requestLang(r *http.Request) string {
	if q := strings.ToLower(strings.TrimSpace(r.URL.Query().Get("lang"))); q != "" {
		if strings.HasPrefix(q, "en") {
			return "en"
		}
		if strings.HasPrefix(q, "tr") {
			return "tr"
		}
	}
	header := strings.ToLower(strings.TrimSpace(r.Header.Get("Accept-Language")))
	if header != "" {
		first := strings.TrimSpace(strings.Split(header, ",")[0])
		first = strings.TrimSpace(strings.Split(first, ";")[0])
		if strings.HasPrefix(first, "en") {
			return "en"
		}
		if strings.HasPrefix(first, "tr") {
			return "tr"
		}
	}
	return "tr"
}

func gardropVoiceFor(lang string) string {
	if lang == "en" {
		return gardropVoicePromptEn
	}
	return gardropVoicePrompt
}

func aiOutputLangRule(lang string) string {
	if lang == "en" {
		return "\nOUTPUT LANGUAGE REQUIREMENT: Write ALL user-facing prose fields (name, notes, verdict, summary, strengths, suggestion, reason, reply, title, followUpChips, pros, cons, duplicateWarning, warning, archetype, styleTips, folder, activeChips, colors[].name, signatureColors[].name) in crisp, natural ENGLISH. IMPORTANT: Keep canonical taxonomy enum fields (category, subCategory, patterns, fit, fabric, seasons, occasions, occasion, season, suggestedValue) STRICTLY as the exact Turkish taxonomy strings listed above so the app's database and filters remain consistent."
	}
	return ""
}

func aiMsg(lang, tr, en string) string {
	if lang == "en" {
		return en
	}
	return tr
}

const gardropTaxonomyPrompt = `Ruella uygulaması sabit Türkçe taksonomisi:
- category: ["Üst Giyim", "Alt Giyim", "Elbise", "Dış Giyim", "Ayakkabı", "Çanta", "Aksesuar", "Eşarp", "Spor Giyim", "Diğer"]
- subCategory örnekleri:
  Üst Giyim: ["Tişört", "Gömlek", "Bluz", "Kazak", "Hırka", "Sweatshirt", "Crop Top", "Atlet", "Polo"]
  Alt Giyim: ["Pantolon", "Jean", "Etek", "Şort", "Tayt", "Eşofman Altı", "Chino"]
  Elbise: ["Mini Elbise", "Midi Elbise", "Maxi Elbise", "Tulum"]
  Dış Giyim: ["Mont", "Kaban", "Ceket", "Trençkot", "Yelek", "Yağmurluk"]
  Ayakkabı: ["Topuklu", "Düz Ayakkabı", "Spor Ayakkabı", "Bot", "Sandalet", "Terlik", "Loafer", "Klasik Ayakkabı"]
  Çanta: ["El Çantası", "Sırt Çantası", "Clutch", "Omuz Çantası"]
  Aksesuar: ["Kolye", "Küpe", "Bileklik", "Yüzük", "Broş", "Halhal", "Kemer", "Saat", "Gözlük", "Atkı", "Fular", "Boyunluk", "Şapka", "Bere", "Eldiven", "Saç Aksesuarı", "Kravat", "Papyon"]
  Eşarp: ["Şal", "İpek Eşarp", "Pamuk Eşarp", "Şifon", "Bone"]
  Spor Giyim: ["Spor Sütyeni", "Spor Tayt", "Spor Tişört", "Eşofman Üstü"]
  Not: "Eşarp" yalnızca başörtüsü/tesettür (başa bağlanan eşarp/şal/bone) içindir; boyuna sarılan kışlık atkı, fular veya boyunluk mutlaka category="Aksesuar" (subCategory: "Atkı", "Fular" veya "Boyunluk") olarak etiketlenmelidir.
- patterns: ["Düz", "Çizgili", "Kareli", "Çiçekli", "Puantiyeli", "Hayvan Deseni", "Geometrik", "Soyut", "Diğer"]
- fit: ["Dar", "Normal", "Bol / Oversize"]
- fabric: ["Pamuk", "Keten", "Yün / Triko", "Saten / İpek", "Denim", "Deri", "Şifon", "Kadife", "Sentetik"]
- seasons: ["İlkbahar", "Yaz", "Sonbahar", "Kış", "Tüm Mevsimler"]
- occasions: ["Günlük", "İş", "Resmi", "Parti", "Randevu", "Spor", "Tatil", "Ev", "Diğer"]`

type aiColor struct {
	Name       string `json:"name"`
	Hex        string `json:"hex"`
	Percentage int    `json:"percentage"`
	Role       string `json:"role"`
}

func isValidHex6(h string) bool {
	if len(h) != 6 {
		return false
	}
	for i := 0; i < 6; i++ {
		c := h[i]
		if !((c >= '0' && c <= '9') || (c >= 'A' && c <= 'F')) {
			return false
		}
	}
	return true
}

func normalizeAIColors(raw []aiColor) []aiColor {
	var valid []aiColor
	seenHex := map[string]bool{}
	for _, c := range raw {
		name := strings.ReplaceAll(strings.ReplaceAll(strings.TrimSpace(c.Name), ":", " "), "|", " ")
		hex := strings.ToUpper(strings.TrimPrefix(strings.TrimSpace(c.Hex), "#"))
		if name == "" || !isValidHex6(hex) || seenHex[hex] {
			continue
		}
		seenHex[hex] = true
		pct := c.Percentage
		if pct < 0 {
			pct = 0
		}
		valid = append(valid, aiColor{
			Name:       name,
			Hex:        hex,
			Percentage: pct,
			Role:       strings.ToLower(strings.TrimSpace(c.Role)),
		})
	}
	if len(valid) == 0 {
		return nil
	}

	sort.SliceStable(valid, func(i, j int) bool {
		return valid[i].Percentage > valid[j].Percentage
	})
	if len(valid) > 3 {
		valid = valid[:3]
	}

	sum := 0
	for _, c := range valid {
		sum += c.Percentage
	}
	if sum <= 0 {
		switch len(valid) {
		case 1:
			valid[0].Percentage = 100
		case 2:
			valid[0].Percentage = 70
			valid[1].Percentage = 30
		default:
			valid[0].Percentage = 65
			valid[1].Percentage = 25
			valid[2].Percentage = 10
		}
	} else {
		newSum := 0
		for i := range valid {
			p := (valid[i].Percentage * 100) / sum
			if p < 1 {
				p = 1
			}
			valid[i].Percentage = p
			newSum += p
		}
		valid[0].Percentage += 100 - newSum
		if valid[0].Percentage < 1 {
			valid[0].Percentage = 1
		}
	}

	roles := []string{"primary", "secondary", "accent"}
	for i := range valid {
		valid[i].Role = roles[i]
	}
	return valid
}

func serializeAIColors(colors []aiColor) string {
	if len(colors) == 0 {
		return ""
	}
	parts := make([]string, 0, len(colors))
	for _, c := range colors {
		parts = append(parts, fmt.Sprintf("%s:%s:%d:%s", c.Name, c.Hex, c.Percentage, c.Role))
	}
	return strings.Join(parts, "|")
}

func (h *Handler) requireGemini(w http.ResponseWriter) bool {
	if h.gemini == nil || !h.gemini.Available() {
		http.Error(w, "AI servisi yapılandırılmamış (GEMINI_API_KEY eksik)", http.StatusServiceUnavailable)
		return false
	}
	return true
}

func (h *Handler) loadOwnedWardrobe(owner string) ([]ClothingItem, error) {
	rows, err := h.db.Query(`SELECT id, uid, name, imagePath, category, subCategory, fit, fabric,
		colors, pattern, brand, season, occasion, price, purchaseDate, notes,
		isFavorite, isArchived, isWishlist, timesWorn, createdAt, updatedAt
		FROM clothing_items WHERE owner = ? AND isArchived = 0 AND isWishlist = 0`, owner)
	if err != nil {
		return nil, err
	}
	defer rows.Close()

	var items []ClothingItem
	for rows.Next() {
		var item ClothingItem
		if err := rows.Scan(&item.ID, &item.UID, &item.Name, &item.ImagePath, &item.Category,
			&item.SubCategory, &item.Fit, &item.Fabric, &item.Colors, &item.Pattern, &item.Brand, &item.Season,
			&item.Occasion, &item.Price, &item.PurchaseDate, &item.Notes,
			&item.IsFavorite, &item.IsArchived, &item.IsWishlist, &item.TimesWorn, &item.CreatedAt, &item.UpdatedAt); err != nil {
			return nil, err
		}
		items = append(items, item)
	}
	return items, nil
}

func (h *Handler) readUploadedImage(imagePath string) ([]byte, string, error) {
	fullPath, _, ok := ResolveUploadPath(h.uploadsDir, imagePath)
	if !ok {
		return nil, "", fmt.Errorf("invalid image path")
	}
	data, err := os.ReadFile(fullPath)
	if err != nil {
		return nil, "", err
	}
	mime := http.DetectContentType(data)
	if !strings.HasPrefix(mime, "image/") {
		mime = "image/jpeg"
	}
	return data, mime, nil
}

func formatItemSummary(item ClothingItem) string {
	sub := ""
	if item.SubCategory != nil && *item.SubCategory != "" {
		sub = "/" + *item.SubCategory
	}
	fit := ""
	if item.Fit != nil && *item.Fit != "" {
		fit = *item.Fit
	}
	fab := ""
	if item.Fabric != nil && *item.Fabric != "" {
		fab = *item.Fabric
	}
	return fmt.Sprintf(
		`{"uid":%q,"name":%q,"cat":%q,"colors":%q,"pattern":%q,"fit":%q,"fabric":%q,"seasons":%q,"occasions":%q,"fav":%d,"worn":%d}`,
		item.UID, item.Name, item.Category+sub, item.Colors, item.Pattern, fit, fab, item.Season, item.Occasion, item.IsFavorite, item.TimesWorn,
	)
}

// ─── #1 & #9: Auto-Tag Image ───

type autoTagRequest struct {
	ImagePath    string `json:"imagePath"`
	TouchUpToken string `json:"touchUpToken,omitempty"`
}

type autoTagResponse struct {
	Name        string    `json:"name"`
	Category    string    `json:"category"`
	SubCategory string    `json:"subCategory"`
	Colors      []aiColor `json:"colors"`
	Patterns    []string  `json:"patterns"`
	Fit         string    `json:"fit"`
	Fabric      string    `json:"fabric"`
	Seasons     []string  `json:"seasons"`
	Occasions   []string  `json:"occasions"`
	Notes       string    `json:"notes"`
}

func (h *Handler) AIAutoTag(w http.ResponseWriter, r *http.Request) {
	if !h.requireGemini(w) {
		return
	}

	var req autoTagRequest
	if err := json.NewDecoder(r.Body).Decode(&req); err != nil || strings.TrimSpace(req.ImagePath) == "" {
		http.Error(w, "imagePath gerekli", http.StatusBadRequest)
		return
	}

	imgBytes, mimeType, err := h.readUploadedImage(req.ImagePath)
	if err != nil {
		http.Error(w, "Görsel okunamadı", http.StatusNotFound)
		return
	}

	owner := authmw.UserFromContext(r)
	tokenWaived := h.billing != nil && req.TouchUpToken != "" && h.billing.VerifyTouchUpToken(req.TouchUpToken, owner, req.ImagePath)
	if !tokenWaived {
		if !h.requireQuota(w, r, billing.QuotaAutoFill, 1, false) {
			return
		}
	}

	genderNote := ""
	if h.getUserGender(owner) == "men" {
		genderNote = "\nBu bir ERKEK gardırobudur: Elbise, Eşarp, Bluz, Etek, Crop Top, Topuklu, Küpe, Halhal, Saç Aksesuarı gibi kadınlara özel kategori veya alt kategorileri ASLA seçme."
	}

	lang := requestLang(r)
	sysPrompt := `Sen bir moda ve gardırop katalog uzmanısın. Verilen kıyafet fotoğrafını analiz edip sadece JSON döndür.
` + gardropTaxonomyPrompt + genderNote + aiOutputLangRule(lang) + `
Renk analizi kuralları:
- Sadece kıyafetin kendisine ait renkleri çıkar (arka plan, zemin, yatak, manken, ten rengi veya diğer kıyafetleri YOK SAY).
- En fazla 3 renk ver: "primary" (ana renk), varsa "secondary" (ikincil renk), varsa "accent" (vurgu/baskı/dikiş/astar rengi).
- Gerçek gözlenen tonun # olmadan 6 haneli büyük harf hex kodunu (ör. "26324A"), renk adını (aktif çıktı dilinde) ve yüzde oranını (toplam 100 olacak şekilde tamsayı) döndür.
Marka, fiyat veya satın alma tarihini ASLA tahmin etme veya döndürme.
JSON şeması:
{"name":"kısa ad (ör. Bej Keten Blazer / Beige Linen Blazer)","category":"...","subCategory":"...","colors":[{"name":"Lacivert","hex":"26324A","percentage":82,"role":"primary"},{"name":"Kırmızı","hex":"C62828","percentage":12,"role":"secondary"},{"name":"Beyaz","hex":"F5F5F5","percentage":6,"role":"accent"}],"patterns":["..."],"fit":"...","fabric":"...","seasons":["..."],"occasions":["..."],"notes":"kısa 1 cümlelik görsel detay notu (yaka, baskı, astar, dikiş vb.)"}`

	raw, err := h.gemini.GenerateJSONWithImage(ai.WithFeature(r.Context(), "auto_tag"), sysPrompt, "Bu kıyafeti etiketle.", imgBytes, mimeType, 0.2)
	if err != nil {
		http.Error(w, "AI etiketleme başarısız: "+err.Error(), http.StatusBadGateway)
		return
	}

	var out autoTagResponse
	if err := json.Unmarshal([]byte(raw), &out); err != nil {
		http.Error(w, "AI yanıtı ayrıştırılamadı", http.StatusBadGateway)
		return
	}
	out.Colors = normalizeAIColors(out.Colors)

	w.Header().Set("Content-Type", "application/json")
	json.NewEncoder(w).Encode(out)
}

// ─── #4: AI Stylist Critique ───

type critiqueRequest struct {
	OutfitItemUids []string `json:"outfitItemUids"`
	Occasion       string   `json:"occasion"`
	Season         string   `json:"season"`
}

type swapRec struct {
	ReplaceUid string `json:"replaceUid"`
	WithUid    string `json:"withUid"`
	Reason     string `json:"reason"`
}

type critiqueResponse struct {
	Verdict            string   `json:"verdict"`
	Strengths          []string `json:"strengths"`
	Suggestion         string   `json:"suggestion"`
	SwapRecommendation *swapRec `json:"swapRecommendation"`
}

func (h *Handler) AICritiqueOutfit(w http.ResponseWriter, r *http.Request) {
	if !h.requireGemini(w) {
		return
	}
	owner := authmw.UserFromContext(r)

	var req critiqueRequest
	if err := json.NewDecoder(r.Body).Decode(&req); err != nil || len(req.OutfitItemUids) < 2 {
		http.Error(w, "En az 2 kıyafet UID gerekli", http.StatusBadRequest)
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

	// Include any wishlist item in the outfit itself by querying if not in ownedMap
	outfitSet := make(map[string]bool, len(req.OutfitItemUids))
	var outfitLines []string
	for _, uid := range req.OutfitItemUids {
		outfitSet[uid] = true
		if it, ok := ownedMap[uid]; ok {
			outfitLines = append(outfitLines, formatItemSummary(it))
		} else {
			var it ClothingItem
			row := h.db.QueryRow(`SELECT id, uid, name, imagePath, category, subCategory, fit, fabric,
				colors, pattern, brand, season, occasion, price, purchaseDate, notes,
				isFavorite, isArchived, isWishlist, timesWorn, createdAt, updatedAt
				FROM clothing_items WHERE uid = ? AND owner = ?`, uid, owner)
			if scanErr := row.Scan(&it.ID, &it.UID, &it.Name, &it.ImagePath, &it.Category,
				&it.SubCategory, &it.Fit, &it.Fabric, &it.Colors, &it.Pattern, &it.Brand, &it.Season,
				&it.Occasion, &it.Price, &it.PurchaseDate, &it.Notes,
				&it.IsFavorite, &it.IsArchived, &it.IsWishlist, &it.TimesWorn, &it.CreatedAt, &it.UpdatedAt); scanErr == nil {
				outfitLines = append(outfitLines, formatItemSummary(it))
			}
		}
	}

	var candidateLines []string
	for _, it := range owned {
		if !outfitSet[it.UID] {
			candidateLines = append(candidateLines, formatItemSummary(it))
		}
	}

	lang := requestLang(r)
	sysPrompt := `Sen zarif, destekleyici ve detaycı bir kişisel moda stilistisin. Sadece JSON döndür.
` + gardropVoiceFor(lang) + aiOutputLangRule(lang) + `
ÖNEMLİ STİL KURALI: Sandviç kuralını (üst/eşarp ile ayakkabıyı aynı renk yapma) ÖNERME; bunun yerine boyu uzun gösteren dikey renk geçişlerini ve kumaş/silüet dengesini dikkate al.
Eğer kombin zaten çok iyiyse swapRecommendation alanını null yap. Değişim önerirsen replaceUid mutlaka mevcut kombinden, withUid ise mutlaka gardıroptaki mevcut parçalardan gerçek bir uid olmalı.`

	userPrompt := fmt.Sprintf(
		"Ortam: %s\nMevsim: %s\n\nMevcut Kombin Parçaları:\n%s\n\nGardıroptaki Diğer Alternatif Parçalar:\n%s\n\nJSON formatında değerlendir:\n{\"verdict\":\"2-3 cümlelik genel değerlendirme\",\"strengths\":[\"güçlü yön 1\",\"güçlü yön 2\"],\"suggestion\":\"kısa pratik stil önerisi\",\"swapRecommendation\":{\"replaceUid\":\"...\",\"withUid\":\"...\",\"reason\":\"neden daha iyi olur\"} | null}",
		req.Occasion, req.Season, strings.Join(outfitLines, "\n"), strings.Join(candidateLines, "\n"),
	)

	raw, err := h.gemini.GenerateJSON(ai.WithFeature(r.Context(), "critique_outfit"), sysPrompt, userPrompt, 0.3)
	if err != nil {
		http.Error(w, "AI yorumu alınamadı: "+err.Error(), http.StatusBadGateway)
		return
	}

	var out critiqueResponse
	if err := json.Unmarshal([]byte(raw), &out); err != nil {
		http.Error(w, "AI yanıtı ayrıştırılamadı", http.StatusBadGateway)
		return
	}

	// Validate swapRecommendation strictly against real UIDs
	if out.SwapRecommendation != nil {
		_, replaceValid := outfitSet[out.SwapRecommendation.ReplaceUid]
		_, withValid := ownedMap[out.SwapRecommendation.WithUid]
		if !replaceValid || !withValid || out.SwapRecommendation.ReplaceUid == out.SwapRecommendation.WithUid {
			out.SwapRecommendation = nil
		}
	}

	w.Header().Set("Content-Type", "application/json")
	json.NewEncoder(w).Encode(out)
}

// ─── #5: "Ne Giyeceğim?" Natural-Language AI Stylist Chat ───

type chatMessage struct {
	Role string `json:"role"`
	Text string `json:"text"`
}

type chatWeather struct {
	City      string  `json:"city"`
	TempC     float64 `json:"tempC"`
	Condition string  `json:"condition"`
	IsRainy   bool    `json:"isRainy"`
}

type outfitChatRequest struct {
	Messages   []chatMessage `json:"messages"`
	HijabiMode bool          `json:"hijabiMode"`
	Weather    *chatWeather  `json:"weather"`
}

type chatSuggestedOutfit struct {
	Title     string   `json:"title"`
	Reason    string   `json:"reason"`
	PieceUids []string `json:"pieceUids"`
	Occasion  string   `json:"occasion"`
	Season    string   `json:"season"`
}

type outfitChatResponse struct {
	Reply            string                `json:"reply"`
	SuggestedOutfits []chatSuggestedOutfit `json:"suggestedOutfits"`
	FollowUpChips    []string              `json:"followUpChips"`
}

func (h *Handler) AIOutfitChat(w http.ResponseWriter, r *http.Request) {
	if !h.requireGemini(w) {
		return
	}
	owner := authmw.UserFromContext(r)

	var req outfitChatRequest
	if err := json.NewDecoder(r.Body).Decode(&req); err != nil || len(req.Messages) == 0 {
		http.Error(w, "En az bir mesaj gerekli", http.StatusBadRequest)
		return
	}

	owned, err := h.loadOwnedWardrobe(owner)
	if err != nil {
		http.Error(w, err.Error(), http.StatusInternalServerError)
		return
	}
	lang := requestLang(r)
	if len(owned) < 2 {
		w.Header().Set("Content-Type", "application/json")
		json.NewEncoder(w).Encode(outfitChatResponse{
			Reply: aiMsg(
				lang,
				"Gardırobunda henüz yeterli parça yok. Önce birkaç üst, alt veya elbise eklediğinde sana özel kombinler hazırlayabilirim!",
				"Your wardrobe doesn't have enough pieces yet. Add a few tops, bottoms, or a dress and I'll put together outfits tailored to you.",
			),
			FollowUpChips: []string{},
		})
		return
	}
	if !h.requireQuota(w, r, billing.QuotaStylistChat, 1, false) {
		return
	}

	ownedMap := make(map[string]ClothingItem, len(owned))
	hasScarf := false
	for _, it := range owned {
		ownedMap[it.UID] = it
		if it.Category == "Eşarp" {
			hasScarf = true
		}
	}

	// Recent 7 days worn outfit UIDs from calendar
	cutoff := time.Now().AddDate(0, 0, -7).Format("2006-01-02")
	recentItemUids := map[string]bool{}
	calRows, err := h.db.Query(`SELECT o.clothingItemUids FROM calendar_entries c
		JOIN outfits o ON o.uid = c.outfitUid AND o.owner = c.owner
		WHERE c.owner = ? AND substr(c.date, 1, 10) >= ?`, owner, cutoff)
	if err == nil {
		defer calRows.Close()
		for calRows.Next() {
			var uidsCSV string
			if calRows.Scan(&uidsCSV) == nil {
				for _, u := range strings.Split(uidsCSV, ",") {
					if u = strings.TrimSpace(u); u != "" {
						recentItemUids[u] = true
					}
				}
			}
		}
	}

	// Top rated outfits for taste context
	var tasteLines []string
	outRows, err := h.db.Query(`SELECT name, rating, occasion, season, clothingItemUids FROM outfits
		WHERE owner = ? AND rating >= 4 ORDER BY rating DESC, updatedAt DESC LIMIT 8`, owner)
	if err == nil {
		defer outRows.Close()
		for outRows.Next() {
			var name, uids string
			var rating int
			var occ, seas sql.NullString
			if outRows.Scan(&name, &rating, &occ, &seas, &uids) == nil {
				tasteLines = append(tasteLines, fmt.Sprintf("- %s (%d★, %s/%s): %s", name, rating, occ.String, seas.String, uids))
			}
		}
	}

	var wardrobeLines []string
	for _, it := range owned {
		recentTag := ""
		if recentItemUids[it.UID] {
			recentTag = " [SON_7_GÜNDE_GİYİLDİ]"
		}
		wardrobeLines = append(wardrobeLines, formatItemSummary(it)+recentTag)
	}

	weatherStr := "Hava bilgisi paylaşılmadı."
	if req.Weather != nil {
		rainNote := "Yağış yok"
		if req.Weather.IsRainy {
			rainNote = "YAĞIŞLI (süet/sandalet/terlik önerme, yağmura uygun ayakkabı ve dış giyim seç)"
		}
		weatherStr = fmt.Sprintf("%s: %.1f°C, %s (%s)", req.Weather.City, req.Weather.TempC, req.Weather.Condition, rainNote)
	}

	var convLines []string
	startIdx := 0
	if len(req.Messages) > 8 {
		startIdx = len(req.Messages) - 8
	}
	for _, m := range req.Messages[startIdx:] {
		convLines = append(convLines, fmt.Sprintf("%s: %s", m.Role, m.Text))
	}

	hijabiRule := "Tesettür Modu KAPALI."
	if req.HijabiMode {
		hijabiRule = "Tesettür Modu AÇIK: Önerilen HER kombinde mutlaka gardıroptan bir Eşarp (category=Eşarp) parçası yer almalı; açık/mini parçalar yerine tesettüre uygun üst+alt/elbise+dış giyim seçilmeli."
	}

	sysPrompt := `Sen kullanıcının kişisel gardırobunu ezbere bilen üst düzey bir moda stilistisin.
` + gardropVoiceFor(lang) + aiOutputLangRule(lang) + `
Kurallar:
1. Yalnızca aşağıda verilen gardırop listesinde gerçek ` + "`uid`" + ` değeri olan parçaları kullan. Asla uydurma ` + "`uid`" + ` yazma.
2. Her kombinde mantıklı tam bir set kur: (Üst Giyim + Alt Giyim) veya (Elbise), mümkünse uygun Ayakkabı, serin/soğuk/yağışlı havada Dış Giyim, istenirse Çanta. Gardıropta uyumlu Aksesuar varsa 1-2 adet ekle (zorunlu değil ama önerilir; aynı alt kategoriden en fazla 1 adet, ör. 2 kolye veya 2 saat koyma).
3. ` + hijabiRule + `
4. Sandviç kuralını (üst/eşarp ile ayakkabıyı aynı renk yapma) UYGULAMA; boyu uzun gösteren dikey renk uyumu, 60-30-10 oran, kumaş uyumu ve kesim dengesi gözet.
5. [SON_7_GÜNDE_GİYİLDİ] işaretli parçaları mümkünse tekrar etme.
6. 2 veya 3 farklı, birbirinden çeşitli kombin öner.
7. Sadece geçerli JSON döndür:
{"reply":"sıcak, doğal ve net stilist yanıtı","suggestedOutfits":[{"title":"Kombin başlığı","reason":"neden bu havaya/ortama ve tarza çok yakıştığı (1-2 cümle)","pieceUids":["uid1","uid2","uid3"],"occasion":"Günlük|İş|Resmi|Parti|Randevu|Spor|Tatil|Ev","season":"İlkbahar|Yaz|Sonbahar|Kış|Tüm Mevsimler"}],"followUpChips":["kısa devam sorusu 1","kısa devam sorusu 2","kısa devam sorusu 3"]}`

	userPrompt := fmt.Sprintf(
		"Hava Durumu: %s\n\nBeğenilen Geçmiş Kombinler:\n%s\n\nGardırop Parçaları:\n%s\n\nSohbet Geçmişi:\n%s",
		weatherStr,
		strings.Join(tasteLines, "\n"),
		strings.Join(wardrobeLines, "\n"),
		strings.Join(convLines, "\n"),
	)

	raw, err := h.gemini.GenerateJSON(ai.WithFeature(r.Context(), "outfit_chat"), sysPrompt, userPrompt, 0.35)
	if err != nil {
		http.Error(w, "AI stilist yanıt veremedi: "+err.Error(), http.StatusBadGateway)
		return
	}

	var out outfitChatResponse
	if err := json.Unmarshal([]byte(raw), &out); err != nil {
		http.Error(w, "AI yanıtı ayrıştırılamadı", http.StatusBadGateway)
		return
	}

	// Validate all pieceUids against real owned wardrobe items
	validOutfits := make([]chatSuggestedOutfit, 0, len(out.SuggestedOutfits))
	for _, sug := range out.SuggestedOutfits {
		seen := map[string]bool{}
		var validUids []string
		hasScarfInSug := false
		for _, uid := range sug.PieceUids {
			if it, ok := ownedMap[uid]; ok && !seen[uid] {
				seen[uid] = true
				validUids = append(validUids, uid)
				if it.Category == "Eşarp" {
					hasScarfInSug = true
				}
			}
		}
		if len(validUids) < 2 {
			continue
		}
		if req.HijabiMode && hasScarf && !hasScarfInSug {
			continue
		}
		sug.PieceUids = validUids
		validOutfits = append(validOutfits, sug)
	}
	out.SuggestedOutfits = validOutfits

	w.Header().Set("Content-Type", "application/json")
	json.NewEncoder(w).Encode(out)
}

// ─── #7: URL / Screenshot Scraper for Wishlist ───

type scrapeWishlistRequest struct {
	URL       string `json:"url"`
	ImagePath string `json:"imagePath"`
}

type scrapeWishlistResponse struct {
	Name        string    `json:"name"`
	Brand       string    `json:"brand"`
	Price       *float64  `json:"price"`
	Category    string    `json:"category"`
	SubCategory string    `json:"subCategory"`
	Colors      []aiColor `json:"colors"`
	Patterns    []string  `json:"patterns"`
	Fit         string    `json:"fit"`
	Fabric      string    `json:"fabric"`
	Seasons     []string  `json:"seasons"`
	Occasions   []string  `json:"occasions"`
	ImagePath   string    `json:"imagePath"`
	Notes       string    `json:"notes"`
}

var (
	reMetaTag     = regexp.MustCompile(`(?is)<meta\b[^>]*>`)
	reMetaKeyAttr = regexp.MustCompile(`(?is)\b(?:property|name)\s*=\s*(?:"([^"]+)"|'([^']+)')`)
	reMetaContent = regexp.MustCompile(`(?is)\bcontent\s*=\s*(?:"([^"]*)"|'([^']*)')`)
	reJSONLDImg   = regexp.MustCompile(`(?is)"image"\s*:\s*(?:"(https?://[^"]+)"|\[\s*"(https?://[^"]+)")`)
	rePrice       = regexp.MustCompile(`(?is)(?:product:price:amount|price)["']?\s*(?:content=|:)\s*["']?([0-9]+(?:[.,][0-9]+)?)`)
	reTitle       = regexp.MustCompile(`(?is)<title[^>]*>(.*?)</title>`)
	reTags        = regexp.MustCompile(`(?is)<script[^>]*>.*?</script>|<style[^>]*>.*?</style>|<[^>]+>`)
)

func extractMetaContent(htmlStr string, keys ...string) string {
	if len(keys) == 0 {
		return ""
	}
	found := make(map[string]string, len(keys))
	wanted := make(map[string]struct{}, len(keys))
	for _, k := range keys {
		wanted[strings.ToLower(strings.TrimSpace(k))] = struct{}{}
	}
	for _, tag := range reMetaTag.FindAllString(htmlStr, -1) {
		km := reMetaKeyAttr.FindStringSubmatch(tag)
		if len(km) < 3 {
			continue
		}
		key := km[1]
		if key == "" {
			key = km[2]
		}
		normKey := strings.ToLower(strings.TrimSpace(key))
		if _, ok := wanted[normKey]; !ok {
			continue
		}
		if _, exists := found[normKey]; exists {
			continue
		}
		cm := reMetaContent.FindStringSubmatch(tag)
		if len(cm) < 3 {
			continue
		}
		val := cm[1]
		if val == "" {
			val = cm[2]
		}
		if trimmed := strings.TrimSpace(html.UnescapeString(val)); trimmed != "" {
			found[normKey] = trimmed
		}
	}
	for _, k := range keys {
		if val, ok := found[strings.ToLower(strings.TrimSpace(k))]; ok {
			return val
		}
	}
	return ""
}

func extractProductImageURL(htmlStr string) string {
	if u := extractMetaContent(htmlStr, "og:image", "og:image:secure_url", "twitter:image", "twitter:image:src"); u != "" {
		return u
	}
	if m := reJSONLDImg.FindStringSubmatch(htmlStr); len(m) > 2 {
		raw := m[1]
		if raw == "" {
			raw = m[2]
		}
		return strings.TrimSpace(html.UnescapeString(raw))
	}
	return ""
}

func (h *Handler) AIScrapeWishlist(w http.ResponseWriter, r *http.Request) {
	if !h.requireGemini(w) {
		return
	}

	var req scrapeWishlistRequest
	if err := json.NewDecoder(r.Body).Decode(&req); err != nil {
		http.Error(w, "Geçersiz istek", http.StatusBadRequest)
		return
	}
	if !h.requireQuota(w, r, billing.QuotaAutoFill, 1, false) {
		return
	}

	pageURL := strings.TrimSpace(req.URL)
	savedImagePath := strings.TrimSpace(req.ImagePath)
	var extractedContext strings.Builder

	httpClient := &http.Client{Timeout: 10 * time.Second}

	if pageURL != "" {
		parsedURL, err := url.Parse(pageURL)
		if err != nil || (parsedURL.Scheme != "http" && parsedURL.Scheme != "https") {
			http.Error(w, "Geçerli bir http/https linki gir", http.StatusBadRequest)
			return
		}

		fetchReq, err := http.NewRequestWithContext(r.Context(), http.MethodGet, pageURL, nil)
		if err == nil {
			fetchReq.Header.Set("User-Agent", "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 Chrome/125.0.0.0 Safari/537.36")
			fetchReq.Header.Set("Accept-Language", "tr-TR,tr;q=0.9,en-US;q=0.8")
			resp, fetchErr := httpClient.Do(fetchReq)
			if fetchErr == nil {
				bodyBytes, _ := io.ReadAll(io.LimitReader(resp.Body, 1500*1024))
				resp.Body.Close()
				htmlStr := string(bodyBytes)

				if title := extractMetaContent(htmlStr, "og:title", "twitter:title"); title != "" {
					extractedContext.WriteString("OG Title: " + title + "\n")
				} else if m := reTitle.FindStringSubmatch(htmlStr); len(m) > 1 {
					extractedContext.WriteString("Title: " + html.UnescapeString(m[1]) + "\n")
				}
				if desc := extractMetaContent(htmlStr, "og:description", "description"); desc != "" {
					extractedContext.WriteString("Description: " + desc + "\n")
				}
				if m := rePrice.FindStringSubmatch(htmlStr); len(m) > 1 {
					extractedContext.WriteString("Price candidate: " + m[1] + "\n")
				}

				if savedImagePath == "" {
					if imgURLStr := extractProductImageURL(htmlStr); imgURLStr != "" {
						if imgParsed, err := url.Parse(imgURLStr); err == nil {
							resolved := parsedURL.ResolveReference(imgParsed).String()
							if dlPath := h.downloadImageToUploads(r, httpClient, resolved); dlPath != "" {
								savedImagePath = dlPath
							}
						}
					}
				}

				plain := strings.Join(strings.Fields(html.UnescapeString(reTags.ReplaceAllString(htmlStr, " "))), " ")
				if len(plain) > 3500 {
					plain = plain[:3500]
				}
				extractedContext.WriteString("Page Text: " + plain + "\n")
			} else {
				extractedContext.WriteString("URL (fetch başarısız, sadece URL metninden çıkar): " + pageURL + "\n")
			}
		}
	}

	if extractedContext.Len() == 0 && savedImagePath == "" {
		http.Error(w, "Link veya görsel gerekli", http.StatusBadRequest)
		return
	}

	genderNote := ""
	if h.getUserGender(authmw.UserFromContext(r)) == "men" {
		genderNote = "\nBu bir ERKEK gardırobudur: Elbise, Eşarp, Bluz, Etek, Crop Top, Topuklu, Küpe, Halhal, Saç Aksesuarı gibi kadınlara özel kategori veya alt kategorileri ASLA seçme."
	}

	lang := requestLang(r)
	sysPrompt := `Sen bir e-ticaret ürün analiz ve moda katalog uzmanısın. Verilen ürün sayfası metnini ve varsa ürün görselini analiz edip sadece JSON döndür.
` + gardropTaxonomyPrompt + genderNote + aiOutputLangRule(lang) + `
JSON şeması:
{"name":"kısa ürün adı","brand":"marka veya boş string","price":1299.90 veya null,"category":"...","subCategory":"...","colors":[{"name":"Lacivert","hex":"26324A","percentage":80,"role":"primary"}],"patterns":["..."],"fit":"...","fabric":"...","seasons":["..."],"occasions":["..."],"notes":"kısa ürün notu"}`

	userPrompt := "Ürün URL: " + pageURL + "\n" + extractedContext.String()

	var raw string
	var err error
	if savedImagePath != "" {
		if imgBytes, mimeType, readErr := h.readUploadedImage(savedImagePath); readErr == nil {
			raw, err = h.gemini.GenerateJSONWithImage(ai.WithFeature(r.Context(), "scrape_wishlist"), sysPrompt, userPrompt, imgBytes, mimeType, 0.2)
		} else {
			raw, err = h.gemini.GenerateJSON(ai.WithFeature(r.Context(), "scrape_wishlist"), sysPrompt, userPrompt, 0.2)
		}
	} else {
		raw, err = h.gemini.GenerateJSON(ai.WithFeature(r.Context(), "scrape_wishlist"), sysPrompt, userPrompt, 0.2)
	}

	if err != nil {
		http.Error(w, "Ürün analiz edilemedi: "+err.Error(), http.StatusBadGateway)
		return
	}

	var out scrapeWishlistResponse
	if err := json.Unmarshal([]byte(raw), &out); err != nil {
		http.Error(w, "AI yanıtı ayrıştırılamadı", http.StatusBadGateway)
		return
	}
	out.Colors = normalizeAIColors(out.Colors)
	out.ImagePath = savedImagePath

	w.Header().Set("Content-Type", "application/json")
	json.NewEncoder(w).Encode(out)
}

func (h *Handler) downloadImageToUploads(r *http.Request, client *http.Client, imgURL string) string {
	req, err := http.NewRequestWithContext(r.Context(), http.MethodGet, imgURL, nil)
	if err != nil {
		return ""
	}
	req.Header.Set("User-Agent", "Mozilla/5.0")
	resp, err := client.Do(req)
	if err != nil || resp.StatusCode != 200 {
		if resp != nil {
			resp.Body.Close()
		}
		return ""
	}
	defer resp.Body.Close()

	data, err := io.ReadAll(io.LimitReader(resp.Body, 8<<20))
	if err != nil || len(data) < 256 {
		return ""
	}
	mime := http.DetectContentType(data)
	ext := ".jpg"
	switch {
	case strings.Contains(mime, "png"):
		ext = ".png"
	case strings.Contains(mime, "webp"):
		ext = ".webp"
	case !strings.HasPrefix(mime, "image/"):
		return ""
	}

	filename, err := saveCompressedAndThumbForOwner(h.uploadsDir, authmw.UserFromContext(r), ext, data)
	if err != nil {
		return ""
	}
	return filename
}

// ─── #8: AI Wardrobe Gap Detector ───

type wardrobeGap struct {
	Title               string `json:"title"`
	Category            string `json:"category"`
	SubCategory         string `json:"subCategory"`
	ColorName           string `json:"colorName"`
	ColorHex            string `json:"colorHex"`
	Fabric              string `json:"fabric"`
	Fit                 string `json:"fit"`
	Reason              string `json:"reason"`
	EstimatedNewOutfits int    `json:"estimatedNewOutfits"`
}

type wardrobeGapsResponse struct {
	Summary string        `json:"summary"`
	Gaps    []wardrobeGap `json:"gaps"`
}

func (h *Handler) AIWardrobeGaps(w http.ResponseWriter, r *http.Request) {
	if !h.requireGemini(w) {
		return
	}
	if !h.requireQuota(w, r, billing.QuotaWardrobeAnalysis("wardrobe_gaps"), 1, true) {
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
		json.NewEncoder(w).Encode(wardrobeGapsResponse{
			Summary: aiMsg(
				lang,
				"Gardırop eksiği analizi için en az 3 kıyafet eklemelisin.",
				"Add at least 3 garments so I can analyze your wardrobe gaps.",
			),
			Gaps: []wardrobeGap{},
		})
		return
	}

	var wardrobeLines []string
	for _, it := range owned {
		wardrobeLines = append(wardrobeLines, formatItemSummary(it))
	}

	sysPrompt := `Sen stratejik bir kapsül gardırop danışmanısın. Kullanıcının mevcut gardırobunu analiz edip en yüksek kombin çarpanını sağlayacak 3 veya 4 eksik parçayı öner. Sadece JSON döndür.
` + gardropVoiceFor(lang) + `
` + gardropTaxonomyPrompt + aiOutputLangRule(lang) + `
JSON şeması:
{"summary":"2 cümlelik gardırop genel özeti","gaps":[{"title":"Eksik parça adı (ör. Ekru Bol Paça Kumaş Pantolon / Ecru Wide-Leg Trousers)","category":"...","subCategory":"...","colorName":"...","colorHex":"F5F5DC","fabric":"...","fit":"...","reason":"neden mevcut parçalarla çok kombin açtığı (1-2 cümle)","estimatedNewOutfits":12}]}`

	userPrompt := "Mevcut Gardırop:\n" + strings.Join(wardrobeLines, "\n")

	raw, err := h.gemini.GenerateJSON(ai.WithFeature(r.Context(), "wardrobe_gaps"), sysPrompt, userPrompt, 0.3)
	if err != nil {
		http.Error(w, "Gardırop analizi başarısız: "+err.Error(), http.StatusBadGateway)
		return
	}

	var out wardrobeGapsResponse
	if err := json.Unmarshal([]byte(raw), &out); err != nil {
		http.Error(w, "AI yanıtı ayrıştırılamadı", http.StatusBadGateway)
		return
	}

	w.Header().Set("Content-Type", "application/json")
	json.NewEncoder(w).Encode(out)
}

// ─── One-Time AI Backfill for Empty Fields ───

type backfillRequest struct {
	Limit    int      `json:"limit"`
	SkipUids []string `json:"skipUids"`
}

type backfillResponse struct {
	Processed     int      `json:"processed"`
	Updated       int      `json:"updated"`
	Failed        int      `json:"failed"`
	Remaining     int      `json:"remaining"`
	ProcessedUids []string `json:"processedUids"`
}

func isBlankPtr(p *string) bool {
	return p == nil || strings.TrimSpace(*p) == ""
}

func itemNeedsBackfill(it ClothingItem) bool {
	needsSub := it.Category != "Diğer" && isBlankPtr(it.SubCategory)
	return isBlankPtr(it.Fit) ||
		isBlankPtr(it.Fabric) ||
		needsSub ||
		strings.TrimSpace(it.Colors) == "" ||
		strings.TrimSpace(it.Pattern) == "" ||
		strings.TrimSpace(it.Season) == "" ||
		strings.TrimSpace(it.Occasion) == ""
}

// enrichMissingFields fills ONLY blank clothing metadata fields using a single
// best-effort Gemini call (12s timeout). It never overwrites user-supplied values
// and returns false immediately when the item is already complete.
func (h *Handler) enrichMissingFields(ctx context.Context, owner string, item *ClothingItem) bool {
	if h.gemini == nil || !h.gemini.Available() {
		return false
	}
	if strings.TrimSpace(item.ImagePath) == "" || !itemNeedsBackfill(*item) {
		return false
	}
	// Prevent silent Gemini enrichment spend on Free manual item saves.
	if h.billing != nil && h.billing.Mode() == billing.ModeOn {
		if err := h.billing.ConsumeQuota(ctx, owner, "", billing.QuotaBackfillItems, 1, true); err != nil {
			return false
		}
	}

	imgBytes, mimeType, err := h.readUploadedImage(item.ImagePath)
	if err != nil {
		return false
	}

	genderNote := ""
	if h.getUserGender(owner) == "men" {
		genderNote = "\nBu bir ERKEK gardırobudur: Elbise, Eşarp, Bluz, Etek, Crop Top, Topuklu, Küpe, Halhal, Saç Aksesuarı gibi kadınlara özel kategori/alt kategorileri ASLA seçme."
	}

	sysPrompt := `Sen bir moda ve gardırop katalog uzmanısın. Verilen kıyafet fotoğrafını ve mevcut ad/kategori bilgisini inceleyip sadece JSON döndür.
` + gardropTaxonomyPrompt + genderNote + `
Renk analizi: Sadece kıyafetin kendisine ait 1-3 rengi (primary, secondary, accent) gerçek gözlenen 6 haneli hex (# olmadan büyük harf), Türkçe ad ve toplamı 100 olan yüzde oranlarıyla döndür. Arka plan, manken ve ten rengini YOK SAY.
JSON şeması:
{"subCategory":"...","colors":[{"name":"Lacivert","hex":"26324A","percentage":85,"role":"primary"},{"name":"Kırmızı","hex":"C62828","percentage":15,"role":"secondary"}],"patterns":["..."],"fit":"...","fabric":"...","seasons":["..."],"occasions":["..."]}`

	prompt := fmt.Sprintf("Mevcut ad: %q, kategori: %q. Bu kıyafetin eksik özelliklerini tahmin et.", item.Name, item.Category)
	subCtx, cancel := context.WithTimeout(ctx, 12*time.Second)
	defer cancel()

	raw, err := h.gemini.GenerateJSONWithImage(ai.WithFeature(subCtx, "backfill_missing"), sysPrompt, prompt, imgBytes, mimeType, 0.2)
	if err != nil {
		return false
	}

	var tag autoTagResponse
	if err := json.Unmarshal([]byte(raw), &tag); err != nil {
		return false
	}

	changed := false
	if item.Category != "Diğer" && isBlankPtr(item.SubCategory) && strings.TrimSpace(tag.SubCategory) != "" {
		v := strings.TrimSpace(tag.SubCategory)
		item.SubCategory = &v
		changed = true
	}
	if isBlankPtr(item.Fit) && strings.TrimSpace(tag.Fit) != "" {
		v := strings.TrimSpace(tag.Fit)
		item.Fit = &v
		changed = true
	}
	if isBlankPtr(item.Fabric) && strings.TrimSpace(tag.Fabric) != "" {
		v := strings.TrimSpace(tag.Fabric)
		item.Fabric = &v
		changed = true
	}
	if strings.TrimSpace(item.Colors) == "" && len(tag.Colors) > 0 {
		if norm := normalizeAIColors(tag.Colors); len(norm) > 0 {
			item.Colors = serializeAIColors(norm)
			changed = true
		}
	}
	if strings.TrimSpace(item.Pattern) == "" && len(tag.Patterns) > 0 {
		item.Pattern = strings.Join(tag.Patterns, ",")
		changed = true
	}
	if strings.TrimSpace(item.Season) == "" && len(tag.Seasons) > 0 {
		item.Season = strings.Join(tag.Seasons, ",")
		changed = true
	}
	if strings.TrimSpace(item.Occasion) == "" && len(tag.Occasions) > 0 {
		item.Occasion = strings.Join(tag.Occasions, ",")
		changed = true
	}
	return changed
}

func (h *Handler) AIBackfillMissing(w http.ResponseWriter, r *http.Request) {
	if !h.requireGemini(w) {
		return
	}
	owner := authmw.UserFromContext(r)

	remQuota := 20
	if h.billing != nil && h.billing.Mode() == billing.ModeOn {
		rem, isPlus, _ := h.billing.RemainingQuota(r.Context(), owner, h.ownerEmail(r), billing.QuotaBackfillItems)
		if !isPlus {
			h.writeBillingError(w, &billing.PlusRequiredError{Feature: "backfill_items"})
			return
		}
		remQuota = rem
	}

	var req backfillRequest
	if err := json.NewDecoder(r.Body).Decode(&req); err != nil {
		req = backfillRequest{Limit: 10}
	}
	if req.Limit <= 0 {
		req.Limit = 10
	}
	if req.Limit > 20 {
		req.Limit = 20
	}

	skipSet := make(map[string]bool, len(req.SkipUids))
	for _, u := range req.SkipUids {
		skipSet[u] = true
	}

	rows, err := h.db.Query(`SELECT id, uid, name, imagePath, category, subCategory, fit, fabric,
		colors, pattern, brand, season, occasion, price, purchaseDate, notes,
		isFavorite, isArchived, isWishlist, timesWorn, createdAt, updatedAt
		FROM clothing_items WHERE owner = ? AND isArchived = 0 ORDER BY createdAt DESC`, owner)
	if err != nil {
		http.Error(w, err.Error(), http.StatusInternalServerError)
		return
	}

	var candidates []ClothingItem
	for rows.Next() {
		var it ClothingItem
		if err := rows.Scan(&it.ID, &it.UID, &it.Name, &it.ImagePath, &it.Category,
			&it.SubCategory, &it.Fit, &it.Fabric, &it.Colors, &it.Pattern, &it.Brand, &it.Season,
			&it.Occasion, &it.Price, &it.PurchaseDate, &it.Notes,
			&it.IsFavorite, &it.IsArchived, &it.IsWishlist, &it.TimesWorn, &it.CreatedAt, &it.UpdatedAt); err != nil {
			rows.Close()
			http.Error(w, err.Error(), http.StatusInternalServerError)
			return
		}
		if !skipSet[it.UID] && itemNeedsBackfill(it) {
			candidates = append(candidates, it)
		}
	}
	rows.Close()

	totalCandidates := len(candidates)
	if totalCandidates == 0 {
		w.Header().Set("Content-Type", "application/json")
		json.NewEncoder(w).Encode(backfillResponse{ProcessedUids: []string{}})
		return
	}

	batchSize := req.Limit
	if batchSize > totalCandidates {
		batchSize = totalCandidates
	}
	if h.billing != nil && h.billing.Mode() == billing.ModeOn {
		if remQuota <= 0 {
			h.requireQuota(w, r, billing.QuotaBackfillItems, 1, true)
			return
		}
		if batchSize > remQuota {
			batchSize = remQuota
		}
	}
	if !h.requireQuota(w, r, billing.QuotaBackfillItems, batchSize, true) {
		return
	}
	batch := candidates[:batchSize]
	remaining := totalCandidates - batchSize

	lang := requestLang(r)
	sysPrompt := `Sen bir moda ve gardırop katalog uzmanısın. Verilen kıyafet fotoğrafını ve mevcut ad/kategori bilgisini inceleyip sadece JSON döndür.
` + gardropTaxonomyPrompt + aiOutputLangRule(lang) + `
Renk analizi: Sadece kıyafetin kendisine ait 1-3 rengi (primary, secondary, accent) gerçek gözlenen 6 haneli hex (# olmadan büyük harf), renk adı ve toplamı 100 olan yüzde oranlarıyla döndür. Arka plan, manken ve ten rengini YOK SAY.
JSON şeması:
{"subCategory":"...","colors":[{"name":"Lacivert","hex":"26324A","percentage":85,"role":"primary"},{"name":"Kırmızı","hex":"C62828","percentage":15,"role":"secondary"}],"patterns":["..."],"fit":"...","fabric":"...","seasons":["..."],"occasions":["..."]}`

	type backfillResult struct {
		uid     string
		updated bool
		failed  bool
		newSub  *string
		newFit  *string
		newFab  *string
		newCol  string
		newPat  string
		newSeas string
		newOcc  string
	}

	results := make([]backfillResult, len(batch))
	sem := make(chan struct{}, 3)
	var wg sync.WaitGroup

	for idx, it := range batch {
		wg.Add(1)
		go func(i int, item ClothingItem) {
			defer wg.Done()
			sem <- struct{}{}
			defer func() { <-sem }()

			res := backfillResult{
				uid:     item.UID,
				newSub:  item.SubCategory,
				newFit:  item.Fit,
				newFab:  item.Fabric,
				newCol:  item.Colors,
				newPat:  item.Pattern,
				newSeas: item.Season,
				newOcc:  item.Occasion,
			}

			imgBytes, mimeType, readErr := h.readUploadedImage(item.ImagePath)
			if readErr != nil {
				res.failed = true
				results[i] = res
				return
			}

			prompt := fmt.Sprintf("Mevcut ad: %q, kategori: %q. Bu kıyafetin eksik özelliklerini tahmin et.", item.Name, item.Category)
			raw, aiErr := h.gemini.GenerateJSONWithImage(ai.WithFeature(r.Context(), "backfill_missing"), sysPrompt, prompt, imgBytes, mimeType, 0.2)
			if aiErr != nil {
				res.failed = true
				results[i] = res
				return
			}

			var tag autoTagResponse
			if jsonErr := json.Unmarshal([]byte(raw), &tag); jsonErr != nil {
				res.failed = true
				results[i] = res
				return
			}

			changed := false
			if isBlankPtr(res.newSub) && strings.TrimSpace(tag.SubCategory) != "" {
				v := strings.TrimSpace(tag.SubCategory)
				res.newSub = &v
				changed = true
			}
			if isBlankPtr(res.newFit) && strings.TrimSpace(tag.Fit) != "" {
				v := strings.TrimSpace(tag.Fit)
				res.newFit = &v
				changed = true
			}
			if isBlankPtr(res.newFab) && strings.TrimSpace(tag.Fabric) != "" {
				v := strings.TrimSpace(tag.Fabric)
				res.newFab = &v
				changed = true
			}
			if strings.TrimSpace(res.newCol) == "" && len(tag.Colors) > 0 {
				if norm := normalizeAIColors(tag.Colors); len(norm) > 0 {
					res.newCol = serializeAIColors(norm)
					changed = true
				}
			}
			if strings.TrimSpace(res.newPat) == "" && len(tag.Patterns) > 0 {
				res.newPat = strings.Join(tag.Patterns, ",")
				changed = true
			}
			if strings.TrimSpace(res.newSeas) == "" && len(tag.Seasons) > 0 {
				res.newSeas = strings.Join(tag.Seasons, ",")
				changed = true
			}
			if strings.TrimSpace(res.newOcc) == "" && len(tag.Occasions) > 0 {
				res.newOcc = strings.Join(tag.Occasions, ",")
				changed = true
			}

			res.updated = changed
			results[i] = res
		}(idx, it)
	}
	wg.Wait()

	nowStr := time.Now().UTC().Format(time.RFC3339)
	updatedCount := 0
	failedCount := 0
	processedUids := make([]string, 0, len(results))

	for _, res := range results {
		processedUids = append(processedUids, res.uid)
		if res.failed {
			failedCount++
			continue
		}
		if res.updated {
			if _, execErr := h.db.Exec(
				`UPDATE clothing_items SET subCategory=?, fit=?, fabric=?, colors=?, pattern=?, season=?, occasion=?, updatedAt=? WHERE uid=? AND owner=?`,
				res.newSub, res.newFit, res.newFab, res.newCol, res.newPat, res.newSeas, res.newOcc, nowStr, res.uid, owner,
			); execErr == nil {
				updatedCount++
			} else {
				failedCount++
			}
		}
	}

	w.Header().Set("Content-Type", "application/json")
	json.NewEncoder(w).Encode(backfillResponse{
		Processed:     len(results),
		Updated:       updatedCount,
		Failed:        failedCount,
		Remaining:     remaining,
		ProcessedUids: processedUids,
	})
}
