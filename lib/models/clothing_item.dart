/// Bir kıyafetteki renk: kullanıcının gördüğü ad + hex değeri
class ClothingColor {
  final String name;
  final String hex; // 6 karakter, ör. "E53935"

  const ClothingColor({required this.name, required this.hex});

  /// Serileştirme: "ad:hex" formatı
  String serialize() => '$name:$hex';

  /// Deserileştirme
  factory ClothingColor.deserialize(String s) {
    final parts = s.split(':');
    if (parts.length >= 2) {
      return ClothingColor(name: parts[0], hex: parts.sublist(1).join(':'));
    }
    // Eski format (sadece ad) — geriye uyumluluk
    return ClothingColor(name: s, hex: '808080');
  }

  @override
  String toString() => name;
}

class ClothingItem {
  int? id;
  late String uid;
  late String name;
  late String imagePath;
  late String category;
  String? subCategory;
  late List<ClothingColor> colors;
  late List<String> patterns;
  String? brand;
  late List<String> seasons;
  late List<String> occasions;
  double? price;
  DateTime? purchaseDate;
  String? notes;
  bool isFavorite;
  bool isArchived;
  int timesWorn;
  late DateTime createdAt;
  late DateTime updatedAt;

  ClothingItem({
    this.id,
    required this.uid,
    required this.name,
    required this.imagePath,
    required this.category,
    this.subCategory,
    this.colors = const [],
    this.patterns = const [],
    this.brand,
    this.seasons = const [],
    this.occasions = const [],
    this.price,
    this.purchaseDate,
    this.notes,
    this.isFavorite = false,
    this.isArchived = false,
    this.timesWorn = 0,
    required this.createdAt,
    required this.updatedAt,
  });

  /// Renklerin hex listesi (harmony engine için)
  List<String> get colorHexValues => colors.map((c) => c.hex).toList();

  /// Renklerin ad listesi (UI için)
  List<String> get colorNames => colors.map((c) => c.name).toList();

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'uid': uid,
      'name': name,
      'imagePath': imagePath,
      'category': category,
      'subCategory': subCategory,
      'colors': colors.map((c) => c.serialize()).join('|'),
      'pattern': patterns.join(','),
      'brand': brand,
      'season': seasons.join(','),
      'occasion': occasions.join(','),
      'price': price,
      'purchaseDate': purchaseDate?.toIso8601String(),
      'notes': notes,
      'isFavorite': isFavorite ? 1 : 0,
      'isArchived': isArchived ? 1 : 0,
      'timesWorn': timesWorn,
      'createdAt': createdAt.toIso8601String(),
      'updatedAt': updatedAt.toIso8601String(),
    };
  }

  factory ClothingItem.fromMap(Map<String, dynamic> map) {
    return ClothingItem(
      id: map['id'] as int?,
      uid: map['uid'] as String,
      name: map['name'] as String,
      imagePath: map['imagePath'] as String,
      category: map['category'] as String,
      subCategory: map['subCategory'] as String?,
      colors: _parseColors(map['colors'] as String?),
      patterns: _splitList(map['pattern'] as String?),
      brand: map['brand'] as String?,
      seasons: _splitList(map['season'] as String?),
      occasions: _splitList(map['occasion'] as String?),
      price: map['price'] as double?,
      purchaseDate: map['purchaseDate'] != null
          ? DateTime.parse(map['purchaseDate'] as String)
          : null,
      notes: map['notes'] as String?,
      isFavorite: (map['isFavorite'] as int?) == 1,
      isArchived: (map['isArchived'] as int?) == 1,
      timesWorn: (map['timesWorn'] as int?) ?? 0,
      createdAt: DateTime.parse(map['createdAt'] as String),
      updatedAt: DateTime.parse(map['updatedAt'] as String),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'uid': uid,
      'name': name,
      'imagePath': imagePath,
      'category': category,
      'subCategory': subCategory,
      'colors': colors.map((c) => {'name': c.name, 'hex': c.hex}).toList(),
      'patterns': patterns,
      'brand': brand,
      'seasons': seasons,
      'occasions': occasions,
      'price': price,
      'purchaseDate': purchaseDate?.toIso8601String(),
      'notes': notes,
      'isFavorite': isFavorite,
      'isArchived': isArchived,
      'timesWorn': timesWorn,
      'createdAt': createdAt.toIso8601String(),
      'updatedAt': updatedAt.toIso8601String(),
    };
  }

  static List<ClothingColor> _parseColors(String? value) {
    if (value == null || value.isEmpty) return [];
    // New format: "name:hex|name:hex"
    if (value.contains('|') || value.contains(':')) {
      return value.split('|').map((s) => ClothingColor.deserialize(s)).toList();
    }
    // Legacy format: "name,name" — fallback with gray hex
    return value
        .split(',')
        .map((name) => ClothingColor(name: name, hex: '808080'))
        .toList();
  }

  static List<String> _splitList(String? value) {
    if (value == null || value.isEmpty) return [];
    return value.split(',');
  }
}
