class Outfit {
  int? id;
  late String uid;
  late String name;

  /// Kombin içindeki kıyafet ID'leri (ClothingItem uid'leri)
  late List<String> clothingItemUids;

  String? occasion;
  String? season;
  String? notes;
  String? folder;
  String? mannequinImagePath;
  int rating;
  bool isFavorite;
  int timesWorn;
  late DateTime createdAt;
  late DateTime updatedAt;

  Outfit({
    this.id,
    required this.uid,
    required this.name,
    required this.clothingItemUids,
    this.occasion,
    this.season,
    this.notes,
    this.folder,
    this.mannequinImagePath,
    this.rating = 0,
    this.isFavorite = false,
    this.timesWorn = 0,
    required this.createdAt,
    required this.updatedAt,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'uid': uid,
      'name': name,
      'clothingItemUids': clothingItemUids.join(','),
      'occasion': occasion,
      'season': season,
      'notes': notes,
      'folder': folder,
      'mannequinImagePath': mannequinImagePath,
      'rating': rating,
      'isFavorite': isFavorite ? 1 : 0,
      'timesWorn': timesWorn,
      'createdAt': createdAt.toIso8601String(),
      'updatedAt': updatedAt.toIso8601String(),
    };
  }

  factory Outfit.fromMap(Map<String, dynamic> map) {
    return Outfit(
      id: map['id'] as int?,
      uid: map['uid'] as String,
      name: map['name'] as String,
      clothingItemUids: (map['clothingItemUids'] as String?)?.isNotEmpty == true
          ? (map['clothingItemUids'] as String).split(',')
          : [],
      occasion: map['occasion'] as String?,
      season: map['season'] as String?,
      notes: map['notes'] as String?,
      folder: map['folder'] as String?,
      mannequinImagePath: map['mannequinImagePath'] as String?,
      rating: (map['rating'] as int?) ?? 0,
      isFavorite: (map['isFavorite'] as int?) == 1,
      timesWorn: (map['timesWorn'] as int?) ?? 0,
      createdAt: DateTime.parse(map['createdAt'] as String),
      updatedAt: DateTime.parse(map['updatedAt'] as String),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'uid': uid,
      'name': name,
      'clothingItemUids': clothingItemUids,
      'occasion': occasion,
      'season': season,
      'notes': notes,
      'folder': folder,
      'mannequinImagePath': mannequinImagePath,
      'rating': rating,
      'isFavorite': isFavorite,
      'timesWorn': timesWorn,
      'createdAt': createdAt.toIso8601String(),
      'updatedAt': updatedAt.toIso8601String(),
    };
  }
}
