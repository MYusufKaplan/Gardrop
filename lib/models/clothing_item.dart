import 'dart:typed_data';

/// Bir kıyafetteki renk: kullanıcının gördüğü ad + hex + opsiyonel yüzde/rol
class ClothingColor {
  final String name;
  final String hex; // 6 karakter, ör. "E53935"
  final int? percentage; // 1–100 (opsiyonel; toplamı ~100)
  final String? role; // "primary" | "secondary" | "accent"

  const ClothingColor({
    required this.name,
    required this.hex,
    this.percentage,
    this.role,
  });

  String? get roleLabelTr {
    switch (role) {
      case 'primary':
        return 'Ana';
      case 'secondary':
        return 'İkincil';
      case 'accent':
        return 'Vurgu';
      default:
        return null;
    }
  }

  String? get roleLabelEn {
    switch (role) {
      case 'primary':
        return 'Primary';
      case 'secondary':
        return 'Secondary';
      case 'accent':
        return 'Accent';
      default:
        return null;
    }
  }

  /// Serileştirme: "ad:hex" veya "ad:hex:pct:role" formatı
  String serialize() {
    if (percentage != null || (role != null && role!.isNotEmpty)) {
      return '$name:$hex:${percentage ?? ''}:${role ?? ''}';
    }
    return '$name:$hex';
  }

  /// Deserileştirme (1, 2, 3 veya 4 parçalı geriye uyumlu)
  factory ClothingColor.deserialize(String s) {
    final parts = s.split(':');
    if (parts.length >= 4) {
      final pct = int.tryParse(parts[2].trim());
      final role = parts[3].trim().isEmpty ? null : parts[3].trim();
      return ClothingColor(
        name: parts[0],
        hex: parts[1].replaceAll('#', '').toUpperCase(),
        percentage: pct,
        role: role,
      );
    }
    if (parts.length == 3) {
      final pct = int.tryParse(parts[2].trim());
      return ClothingColor(
        name: parts[0],
        hex: parts[1].replaceAll('#', '').toUpperCase(),
        percentage: pct,
      );
    }
    if (parts.length == 2) {
      return ClothingColor(
        name: parts[0],
        hex: parts[1].replaceAll('#', '').toUpperCase(),
      );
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
  String? fit;
  String? fabric;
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
  bool isWishlist;
  int timesWorn;
  late DateTime createdAt;
  late DateTime updatedAt;
  final Uint8List? localImageBytes;

  bool get isEphemeral => uid.startsWith('__ephemeral__');

  ClothingItem({
    this.id,
    required this.uid,
    required this.name,
    required this.imagePath,
    required this.category,
    this.subCategory,
    this.fit,
    this.fabric,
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
    this.isWishlist = false,
    this.timesWorn = 0,
    required this.createdAt,
    required this.updatedAt,
    this.localImageBytes,
  });

  /// Renklerin hex listesi (harmony engine için)
  List<String> get colorHexValues => colors.map((c) => c.hex).toList();

  /// Renklerin ad listesi (UI için)
  List<String> get colorNames => colors.map((c) => c.name).toList();

  /// Her rengin normalize edilmiş ağırlığı (toplamı 1.0)
  List<double> get colorFractions {
    if (colors.isEmpty) return const [];
    final raw = colors.map((c) => c.percentage ?? 0).toList();
    final total = raw.fold<int>(0, (a, b) => a + b);
    if (total > 0) {
      return raw.map((v) => v / total).toList();
    }
    switch (colors.length) {
      case 1:
        return const [1.0];
      case 2:
        return const [0.70, 0.30];
      case 3:
        return const [0.65, 0.25, 0.10];
      default:
        return List<double>.filled(colors.length, 1.0 / colors.length);
    }
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'uid': uid,
      'name': name,
      'imagePath': imagePath,
      'category': category,
      'subCategory': subCategory,
      'fit': fit,
      'fabric': fabric,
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
      'isWishlist': isWishlist ? 1 : 0,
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
      fit: map['fit'] as String?,
      fabric: map['fabric'] as String?,
      colors: _parseColors(map['colors'] as String?),
      patterns: _splitList(map['pattern'] as String?),
      brand: map['brand'] as String?,
      seasons: _splitList(map['season'] as String?),
      occasions: _splitList(map['occasion'] as String?),
      price: (map['price'] as num?)?.toDouble(),
      purchaseDate: map['purchaseDate'] != null
          ? DateTime.parse(map['purchaseDate'] as String)
          : null,
      notes: map['notes'] as String?,
      isFavorite: (map['isFavorite'] as int?) == 1,
      isArchived: (map['isArchived'] as int?) == 1,
      isWishlist: (map['isWishlist'] as int?) == 1,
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
      'fit': fit,
      'fabric': fabric,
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
      'isWishlist': isWishlist,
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
