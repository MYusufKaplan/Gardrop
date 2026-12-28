/// Kıyafet kategorileri (Türkçe)
class Categories {
  static const List<String> all = [
    'Üst Giyim',
    'Alt Giyim',
    'Elbise',
    'Dış Giyim',
    'Ayakkabı',
    'Çanta',
    'Aksesuar',
    'Eşarp',
    'Spor Giyim',
    'Diğer',
  ];

  static const Map<String, List<String>> subCategories = {
    'Üst Giyim': [
      'Tişört',
      'Gömlek',
      'Bluz',
      'Kazak',
      'Hırka',
      'Sweatshirt',
      'Crop Top',
      'Atlet',
    ],
    'Alt Giyim': ['Pantolon', 'Jean', 'Etek', 'Şort', 'Tayt', 'Eşofman Altı'],
    'Elbise': ['Mini Elbise', 'Midi Elbise', 'Maxi Elbise', 'Tulum'],
    'Dış Giyim': ['Mont', 'Kaban', 'Ceket', 'Trençkot', 'Yelek', 'Yağmurluk'],
    'Ayakkabı': [
      'Topuklu',
      'Düz Ayakkabı',
      'Spor Ayakkabı',
      'Bot',
      'Sandalet',
      'Terlik',
    ],
    'Çanta': ['El Çantası', 'Sırt Çantası', 'Clutch', 'Omuz Çantası'],
    'Aksesuar': [
      'Kolye',
      'Küpe',
      'Bileklik',
      'Yüzük',
      'Broş',
      'Halhal',
      'Kemer',
      'Saat',
      'Gözlük',
      'Atkı',
      'Fular',
      'Boyunluk',
      'Şapka',
      'Bere',
      'Eldiven',
      'Saç Aksesuarı',
      'Kravat',
      'Papyon',
    ],
    'Eşarp': ['Şal', 'İpek Eşarp', 'Pamuk Eşarp', 'Şifon', 'Bone'],
    'Spor Giyim': ['Spor Sütyeni', 'Spor Tayt', 'Spor Tişört'],
  };

  static const Set<String> womenOnlyCategories = {'Elbise', 'Eşarp'};

  static const Set<String> _womenOnlySubCategories = {
    'Bluz',
    'Crop Top',
    'Etek',
    'Tayt',
    'Topuklu',
    'Clutch',
    'Küpe',
    'Halhal',
    'Saç Aksesuarı',
    'Spor Sütyeni',
    'Spor Tayt',
  };

  static const Map<String, List<String>> _menExtraSubCategories = {
    'Üst Giyim': ['Polo'],
    'Alt Giyim': ['Chino'],
    'Ayakkabı': ['Loafer', 'Klasik Ayakkabı'],
    'Spor Giyim': ['Eşofman Üstü'],
  };

  static List<String> forGender({required bool isMen}) {
    if (!isMen) return all;
    return all.where((c) => !womenOnlyCategories.contains(c)).toList();
  }

  static List<String>? subCategoriesFor(
    String category, {
    required bool isMen,
  }) {
    final base = subCategories[category];
    if (base == null) return null;
    if (!isMen) return base;
    final filtered = base
        .where((s) => !_womenOnlySubCategories.contains(s))
        .toList();
    final extras = _menExtraSubCategories[category];
    if (extras != null) {
      for (final e in extras) {
        if (!filtered.contains(e)) filtered.add(e);
      }
    }
    return filtered;
  }
}

/// Mevsimler
class Seasons {
  static const List<String> all = [
    'İlkbahar',
    'Yaz',
    'Sonbahar',
    'Kış',
    'Tüm Mevsimler',
  ];
}

/// Durumlar / Ortamlar
class Occasions {
  static const List<String> all = [
    'Günlük',
    'İş',
    'Resmi',
    'Parti',
    'Randevu',
    'Spor',
    'Tatil',
    'Ev',
    'Diğer',
  ];
}

/// Desenler
class Patterns {
  static const List<String> all = [
    'Düz',
    'Çizgili',
    'Kareli',
    'Çiçekli',
    'Puantiyeli',
    'Hayvan Deseni',
    'Geometrik',
    'Soyut',
    'Diğer',
  ];
}

/// Kesim / Kalıp seçenekleri
class Fits {
  static const List<String> all = ['Dar', 'Normal', 'Bol / Oversize'];
}

/// Kumaş / Doku seçenekleri
class Fabrics {
  static const List<String> all = [
    'Pamuk',
    'Keten',
    'Yün / Triko',
    'Saten / İpek',
    'Denim',
    'Deri',
    'Şifon',
    'Kadife',
    'Sentetik',
  ];
}
