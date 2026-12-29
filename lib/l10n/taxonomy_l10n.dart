/// Display-only localization for Ruella's canonical Turkish taxonomy keys.
///
/// IMPORTANT: All values saved in SQLite/API and used in equality checks MUST
/// remain the canonical Turkish strings defined in `Categories`, `Seasons`,
/// `Occasions`, `Patterns`, `Fits`, `Fabrics`, and `ClothingColors`.
/// Only call these helpers at display time.
class TaxonomyL10n {
  TaxonomyL10n._();

  static const Map<String, String> _labelsEn = {
    // Categories
    'Üst Giyim': 'Tops',
    'Alt Giyim': 'Bottoms',
    'Elbise': 'Dresses',
    'Dış Giyim': 'Outerwear',
    'Ayakkabı': 'Shoes',
    'Çanta': 'Bags',
    'Aksesuar': 'Accessories',
    'Eşarp': 'Headscarf',
    'Spor Giyim': 'Activewear',
    'Diğer': 'Other',

    // Subcategories — Tops
    'Tişört': 'T-Shirt',
    'Gömlek': 'Shirt',
    'Bluz': 'Blouse',
    'Kazak': 'Knitwear',
    'Hırka': 'Cardigan',
    'Sweatshirt': 'Sweatshirt',
    'Crop Top': 'Crop Top',
    'Atlet': 'Tank Top',
    'Polo': 'Polo',

    // Subcategories — Bottoms
    'Pantolon': 'Trousers',
    'Jean': 'Jeans',
    'Etek': 'Skirt',
    'Şort': 'Shorts',
    'Tayt': 'Leggings',
    'Eşofman Altı': 'Joggers',
    'Chino': 'Chinos',

    // Subcategories — Dresses
    'Mini Elbise': 'Mini Dress',
    'Midi Elbise': 'Midi Dress',
    'Maxi Elbise': 'Maxi Dress',
    'Tulum': 'Jumpsuit',

    // Subcategories — Outerwear
    'Mont': 'Puffer / Coat',
    'Kaban': 'Overcoat',
    'Ceket': 'Jacket',
    'Trençkot': 'Trench Coat',
    'Yelek': 'Vest',
    'Yağmurluk': 'Raincoat',

    // Subcategories — Shoes
    'Topuklu': 'Heels',
    'Düz Ayakkabı': 'Flats',
    'Spor Ayakkabı': 'Sneakers',
    'Bot': 'Boots',
    'Sandalet': 'Sandals',
    'Terlik': 'Slides / Slippers',
    'Loafer': 'Loafers',
    'Klasik Ayakkabı': 'Dress Shoes',

    // Subcategories — Bags
    'El Çantası': 'Handbag',
    'Sırt Çantası': 'Backpack',
    'Clutch': 'Clutch',
    'Omuz Çantası': 'Shoulder Bag',

    // Subcategories — Accessories
    'Kolye': 'Necklace',
    'Küpe': 'Earrings',
    'Bileklik': 'Bracelet',
    'Yüzük': 'Ring',
    'Broş': 'Brooch',
    'Halhal': 'Anklet',
    'Kemer': 'Belt',
    'Saat': 'Watch',
    'Gözlük': 'Sunglasses',
    'Atkı': 'Scarf',
    'Fular': 'Neck Scarf',
    'Boyunluk': 'Snood',
    'Şapka': 'Hat',
    'Bere': 'Beanie',
    'Eldiven': 'Gloves',
    'Saç Aksesuarı': 'Hair Accessory',
    'Kravat': 'Tie',
    'Papyon': 'Bow Tie',

    // Subcategories — Headscarf
    'Şal': 'Shawl',
    'İpek Eşarp': 'Silk Scarf',
    'Pamuk Eşarp': 'Cotton Scarf',
    'Şifon': 'Chiffon',
    'Bone': 'Under-cap',

    // Subcategories — Activewear
    'Spor Sütyeni': 'Sports Bra',
    'Spor Tayt': 'Athletic Leggings',
    'Spor Tişört': 'Athletic Tee',
    'Eşofman Üstü': 'Track Jacket',

    // Seasons
    'İlkbahar': 'Spring',
    'Yaz': 'Summer',
    'Sonbahar': 'Autumn',
    'Kış': 'Winter',
    'Tüm Mevsimler': 'All Seasons',

    // Occasions
    'Günlük': 'Casual',
    'İş': 'Work',
    'Resmi': 'Formal',
    'Parti': 'Party',
    'Randevu': 'Date Night',
    'Spor': 'Sport',
    'Tatil': 'Vacation',
    'Ev': 'Lounge',

    // Patterns
    'Düz': 'Solid',
    'Çizgili': 'Striped',
    'Kareli': 'Plaid',
    'Çiçekli': 'Floral',
    'Puantiyeli': 'Polka Dot',
    'Hayvan Deseni': 'Animal Print',
    'Geometrik': 'Geometric',
    'Soyut': 'Abstract',

    // Fits
    'Dar': 'Slim',
    'Normal': 'Regular',
    'Bol / Oversize': 'Relaxed / Oversized',

    // Fabrics
    'Pamuk': 'Cotton',
    'Keten': 'Linen',
    'Yün / Triko': 'Wool / Knit',
    'Saten / İpek': 'Satin / Silk',
    'Denim': 'Denim',
    'Deri': 'Leather',
    'Kadife': 'Velvet',
    'Sentetik': 'Synthetic',

    // Common UI pseudo-values / folders
    'Tümü': 'All',
    'Ofis': 'Office',
    'Akşam': 'Evening',
    'Hafta Sonu': 'Weekend',
    'Kapsül': 'Capsule',
    'Özel Gün': 'Occasion',
    'Favoriler': 'Favorites',
    'Arşiv': 'Archive',
  };

  static const Map<String, String> _colorsEn = {
    'Siyah': 'Black',
    'Beyaz': 'White',
    'Gri': 'Grey',
    'Kırmızı': 'Red',
    'Pembe': 'Pink',
    'Turuncu': 'Orange',
    'Sarı': 'Yellow',
    'Yeşil': 'Green',
    'Mavi': 'Blue',
    'Lacivert': 'Navy',
    'Mor': 'Purple',
    'Kahverengi': 'Brown',
    'Bej': 'Beige',
    'Bordo': 'Burgundy',
    'Haki': 'Khaki',
    'Altın': 'Gold',
    'Gümüş': 'Silver',
    'Çok Renkli': 'Multicolor',
    'Krem': 'Cream',
    'Antrasit': 'Charcoal',
    'Adaçayı': 'Sage',
    'Taba': 'Cognac',
    'Ekru': 'Ecru',
    'Vizon': 'Taupe',
    'Zümrüt': 'Emerald',
    'Hardal': 'Mustard',
    'Pudra': 'Blush',
    'Lila': 'Lilac',
    'Kamel': 'Camel',
    'Turkuaz': 'Turquoise',
    'Mercan': 'Coral',
    'Kiremit': 'Terracotta',
    'Fuşya': 'Fuchsia',
    'Buz Mavisi': 'Ice Blue',
    'Bebe Mavisi': 'Baby Blue',
    'Petrol': 'Teal',
    'Mürdüm': 'Plum',
    'Şampanya': 'Champagne',
    'Bronz': 'Bronze',
    'Bakır': 'Copper',
    'Taş': 'Stone',
    'Kum': 'Sand',
    'Zeytin': 'Olive',
    'Dumanlı Mavi': 'Slate Blue',
    'Koyu Gri': 'Dark Grey',
    'Açık Gri': 'Light Grey',
    'Koyu Mavi': 'Dark Blue',
    'Açık Mavi': 'Light Blue',
    'Koyu Yeşil': 'Dark Green',
    'Açık Yeşil': 'Light Green',
    'Kırık Beyaz': 'Off-White',
    'Fildişi': 'Ivory',
  };

  /// Translates a single canonical taxonomy key for display.
  /// Unknown/custom values pass through untouched.
  static String label(String key, {required bool isEnglish}) {
    if (!isEnglish) return key;
    final trimmed = key.trim();
    if (trimmed.isEmpty) return key;
    return _labelsEn[trimmed] ?? _colorsEn[trimmed] ?? key;
  }

  /// Translates a comma-separated taxonomy string (e.g. `"Günlük,İş"`).
  static String labelList(String raw, {required bool isEnglish, String sep = ', '}) {
    if (!isEnglish) {
      return raw.split(',').map((e) => e.trim()).where((e) => e.isNotEmpty).join(sep);
    }
    return raw
        .split(',')
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .map((e) => label(e, isEnglish: true))
        .join(sep);
  }

  /// Translates a color name for display. Unknown/custom color names pass through.
  static String color(String key, {required bool isEnglish}) {
    if (!isEnglish) return key;
    final trimmed = key.trim();
    if (trimmed.isEmpty) return key;
    return _colorsEn[trimmed] ?? _labelsEn[trimmed] ?? key;
  }

  /// Translates canonical color string encoded as `"Name:HEX:PCT,..."` or plain name.
  static String colorName(String key, {required bool isEnglish}) =>
      color(key, isEnglish: isEnglish);
}
