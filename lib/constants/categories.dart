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
    'İç Giyim',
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
      'Kemer',
      'Şapka',
      'Gözlük',
      'Saat',
    ],
    'Eşarp': ['Şal', 'İpek Eşarp', 'Pamuk Eşarp', 'Şifon', 'Bone'],
    'İç Giyim': ['Pijama', 'Gecelik'],
    'Spor Giyim': ['Spor Sütyeni', 'Spor Tayt', 'Spor Tişört'],
  };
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
