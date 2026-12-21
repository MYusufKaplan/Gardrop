# Kombin Öneri Sistemi — Nasıl Çalışır?

## Genel Bakış

Sistem bir kombin oluştururken 2 aşamadan geçer:

1. **Filtreleme** — Hangi parçalar uygun?
2. **Puanlama** — Seçilen parçalar birlikte ne kadar iyi?

---

## 1. Filtreleme (Ön Eleme)

Kombine girebilecek parçalar şu kurallara göre elenir:

| Filtre | Açıklama |
|--------|----------|
| Arşiv | Arşivlenmiş parçalar dahil edilmez |
| Mevsim | Seçilen mevsimi destekleyen parçalar (veya "Tüm Mevsimler") |
| Kullanım | Seçilen kullanıma uygun parçalar (veya tanımsız olanlar) |
| Tesettür Modu | Açıksa her kombinde 1 eşarp zorunlu |

### Yapı Kuralları

Bir kombin şunlardan oluşur:

```
(Üst Giyim + Alt Giyim) VEYA (Elbise)
+ Ayakkabı (varsa)
+ Eşarp (tesettür modunda zorunlu)
```

> Not: Dış giyim, çanta ve aksesuar şu an brute-force modunda dahil edilmiyor (kombinasyon sayısını makul tutmak için).

---

## 2. Puanlama — Sadece Renk Uyumu

**Şu anki sistem sadece renk uyumuna bakar.** Mevsim ve kullanım filtreleme aşamasında kullanılır ama puan hesaplamasını etkilemez.

### Puan Hesaplama Süreci

```
Her parça çifti için:
  → pairScore hesapla (0.0 – 1.2 arası)
  → Ağırlıkla (dominant renk: 2x, ikincil renkler: 1x)

Tüm çiftlerin ağırlıklı ortalaması → rawScore
En kötü çiftte clash varsa → ceza uygula
rawScore / 1.4 × 100 → displayScore (0–100)
```

### Renk Çifti Puanlama (pairScore)

Bir çift renk şu sırayla değerlendirilir:

| Durum | Puan |
|-------|------|
| En az biri **nötr** (siyah, beyaz, gri, bej, lacivert, denim) | 0.85 sabit |
| İkisi de **toprak tonu** (kahverengi, hardal, haki vb.) | 0.80 sabit |
| Diğer tüm renkler → HSL renk çarkı analizi | Hesaplanır ↓ |

### HSL Renk Çarkı Analizi

İki renk arasındaki hue (ton) farkına göre temel puan:

| Hue Farkı | Uyum Tipi | Temel Puan |
|-----------|-----------|------------|
| 0°–15° | Monokromatik (aynı renk tonları) | 1.0 |
| 16°–45° | Analog (yan yana renkler) | 0.9 |
| 46°–104° | **Clash zone** (çatışan renkler) | 0.0 |
| 105°–135° | Triadik | 0.6 |
| 136°–165° | Split-complementary | 0.7 |
| 166°–180° | Complementary (zıt renkler) | 0.8 |

Ardından bonuslar eklenir:

- **Doygunluk benzerliği**: Benzer doygunluktaki renkler +0.0–0.2
- **Açıklık kontrastı**: Farklı açıklıktaki renkler (koyu+açık) +0.0–0.2

### Clash Cezası

Kombindeki en kötü renk çifti 0.4'ün altında puan aldıysa:

```
ceza = (0.4 - enKötüPuan) × 0.5
finalScore = ortalama - ceza
```

---

## 3. Mevcut Eksiklikler

Sistem şu faktörlere **bakmıyor**:

| Faktör | Durum | Etki |
|--------|-------|------|
| Desen uyumu | ❌ Yok | Çizgili + kareli kombini yakalayamaz |
| Stil tutarlılığı | ❌ Yok | Spor ayakkabı + gece elbisesi mümkün |
| Formality match | ❌ Yok | Blazer + şort sorgulanmaz |
| Silüet dengesi | ❌ Yok | Oversize üst + geniş alt yakalayamaz |
| Mevsim-renk ilişkisi | ❌ Yok | Kış için pastel, yaz için koyu renk öneriyebilir |
| Tekrar önleme | Kısmen | Kaydedilmiş kombinler hariç, ama benzer kombinler hariç değil |

---

## 4. Neden Max 71/100?

20 item × 20 color ile "clash zone" (46°–104°) çok geniş bir aralık kaplıyor. Gerçek bir gardıropta:

- Çoğu parça **nötr renklerde** olur (siyah, beyaz, gri, lacivert) → 0.85 sabit
- Renkli parçalar genelde 2-3 ton etrafında döner (kişisel palet)
- Test verisi 20 farklı renk kullanıyor → kaçınılmaz çatışmalar

Gerçek kullanımda (yusra'nın kendi gardırobu) puanlar doğal olarak daha yüksek çıkacak çünkü kişisel renk paleti daha dar olur.

---

## 5. Öneri Modları

| Mod | Çalışma Şekli | Hız | Kalite |
|-----|---------------|-----|--------|
| **Tam Arama** | Tüm olası kombinleri dener, en iyi 5'i döner | ~1-3 sn | En iyi garantili |
| **Ankraj** | Rastgele parça seç, her slot için en iyi 3 eşleşmeden birini seç | Anlık | Çok iyi, çeşitli |
| **Renk Önce** | Her parça için mutlak en iyi renk eşleşmesini seç | Anlık | İyi ama monoton |
