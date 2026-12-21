import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

import '../models/outfit.dart';
import '../models/clothing_item.dart';
import '../services/api_service.dart';
import '../services/database_service.dart';

class OutfitProvider extends ChangeNotifier {
  final DatabaseService _db = DatabaseService();
  static const _uuid = Uuid();

  List<Outfit> _outfits = [];
  bool _showFavoritesOnly = false;
  String? _filterOccasion;
  String? _filterSeason;
  String? _filterFolder;

  List<Outfit> get outfits {
    var result = _outfits.where((o) {
      if (_showFavoritesOnly && !o.isFavorite) return false;
      if (_filterOccasion != null && o.occasion != _filterOccasion) {
        return false;
      }
      if (_filterSeason != null && o.season != _filterSeason) return false;
      if (_filterFolder != null && o.folder != _filterFolder) return false;
      return true;
    }).toList();
    return result;
  }

  List<Outfit> get allOutfits => _outfits;

  List<Outfit> regularOutfits(Set<String> wishlistUids) {
    if (wishlistUids.isEmpty) return outfits;
    return outfits
        .where(
          (o) => !o.clothingItemUids.any((uid) => wishlistUids.contains(uid)),
        )
        .toList();
  }

  List<Outfit> allRegularOutfits(Set<String> wishlistUids) {
    if (wishlistUids.isEmpty) return _outfits;
    return _outfits
        .where(
          (o) => !o.clothingItemUids.any((uid) => wishlistUids.contains(uid)),
        )
        .toList();
  }

  List<Outfit> outfitsForItem(String itemUid, Set<String> wishlistUids) {
    return allRegularOutfits(
      wishlistUids,
    ).where((o) => o.clothingItemUids.contains(itemUid)).toList();
  }

  List<String> foldersFor(Set<String> wishlistUids) {
    final set = <String>{};
    for (final o in allRegularOutfits(wishlistUids)) {
      if (o.folder != null && o.folder!.trim().isNotEmpty) {
        set.add(o.folder!.trim());
      }
    }
    final list = set.toList()..sort();
    return list;
  }

  List<Outfit> wishlistOutfitsFor(String wishlistItemUid) {
    return _outfits
        .where((o) => o.clothingItemUids.contains(wishlistItemUid))
        .toList();
  }

  bool get showFavoritesOnly => _showFavoritesOnly;
  String? get filterOccasion => _filterOccasion;
  String? get filterSeason => _filterSeason;
  String? get filterFolder => _filterFolder;
  bool get hasActiveFilters =>
      _showFavoritesOnly ||
      _filterOccasion != null ||
      _filterSeason != null ||
      _filterFolder != null;

  Future<void> loadOutfits() async {
    _outfits = await _db.getAllOutfits();
    _outfits.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    notifyListeners();
  }

  Future<Outfit> createOutfit({
    required String name,
    required List<String> clothingItemUids,
    String? occasion,
    String? season,
    String? notes,
    String? folder,
    String? mannequinImagePath,
    int rating = 0,
  }) async {
    final now = DateTime.now();
    final outfit = Outfit(
      uid: _uuid.v4(),
      name: name,
      clothingItemUids: clothingItemUids,
      occasion: occasion,
      season: season,
      notes: notes,
      folder: folder,
      mannequinImagePath: mannequinImagePath,
      rating: rating,
      createdAt: now,
      updatedAt: now,
    );

    await _db.saveOutfit(outfit);
    _outfits.insert(0, outfit);
    notifyListeners();
    return outfit;
  }

  /// Kullanıcı isim girmediyse arka planda AI ile şık 2-4 kelimelik ad üretir.
  Future<void> autoNameIfDefault(
    Outfit outfit, {
    required bool userProvidedName,
  }) async {
    if (userProvidedName) return;
    try {
      final generated = await ApiService.nameOutfit(
        pieceUids: outfit.clothingItemUids,
        occasion: outfit.occasion,
        season: outfit.season,
      );
      final trimmed = generated.trim();
      if (trimmed.isNotEmpty) {
        outfit.name = trimmed;
        await updateOutfit(outfit);
      }
    } catch (_) {
      // Varsayılan isim kalır; kaydetme akışını bozmaz.
    }
  }

  Future<void> moveOutfitToFolder(Outfit outfit, String? folder) async {
    final trimmed = folder?.trim();
    outfit.folder = (trimmed == null || trimmed.isEmpty) ? null : trimmed;
    await updateOutfit(outfit);
  }

  Future<void> setMannequinImage(Outfit outfit, String? imagePath) async {
    final trimmed = imagePath?.trim();
    outfit.mannequinImagePath =
        (trimmed == null || trimmed.isEmpty) ? null : trimmed;
    await updateOutfit(outfit);
  }

  Future<void> renameFolder(String oldName, String newName) async {
    final trimmed = newName.trim();
    if (trimmed.isEmpty || trimmed == oldName) return;
    for (final o in _outfits.where((o) => o.folder == oldName)) {
      o.folder = trimmed;
      o.updatedAt = DateTime.now();
      await _db.saveOutfit(o);
    }
    if (_filterFolder == oldName) {
      _filterFolder = trimmed;
    }
    notifyListeners();
  }

  Future<Outfit> upsertRatedOutfit({
    required List<String> clothingItemUids,
    required int rating,
    String? name,
    String? occasion,
    String? season,
  }) async {
    final targetKey = (List<String>.from(clothingItemUids)..sort()).join(',');
    final existing = _outfits.cast<Outfit?>().firstWhere(
      (o) =>
          o != null &&
          (List<String>.from(o.clothingItemUids)..sort()).join(',') == targetKey,
      orElse: () => null,
    );
    if (existing != null) {
      existing.rating = rating;
      await updateOutfit(existing);
      return existing;
    }
    return createOutfit(
      name: name ?? 'Wishlist Kombini',
      clothingItemUids: clothingItemUids,
      occasion: occasion,
      season: season,
      rating: rating,
    );
  }

  Future<void> updateOutfit(Outfit outfit) async {
    outfit.updatedAt = DateTime.now();
    await _db.saveOutfit(outfit);
    final index = _outfits.indexWhere((o) => o.id == outfit.id);
    if (index != -1) {
      _outfits[index] = outfit;
    }
    notifyListeners();
  }

  Future<void> deleteOutfit(Outfit outfit) async {
    if (outfit.id != null) {
      await _db.deleteOutfit(outfit.id!, uid: outfit.uid);
    }
    _outfits.removeWhere((o) => o.id == outfit.id);
    notifyListeners();
  }

  Future<void> toggleFavorite(Outfit outfit) async {
    outfit.isFavorite = !outfit.isFavorite;
    await updateOutfit(outfit);
  }

  Future<void> rateOutfit(Outfit outfit, int rating) async {
    outfit.rating = rating;
    await updateOutfit(outfit);
  }

  Future<void> incrementWorn(Outfit outfit) async {
    outfit.timesWorn++;
    await updateOutfit(outfit);
  }

  void setShowFavoritesOnly(bool value) {
    _showFavoritesOnly = value;
    notifyListeners();
  }

  void setFilterOccasion(String? occasion) {
    _filterOccasion = occasion;
    notifyListeners();
  }

  void setFilterSeason(String? season) {
    _filterSeason = season;
    notifyListeners();
  }

  void setFilterFolder(String? folder) {
    _filterFolder = folder;
    notifyListeners();
  }

  void clearFilters() {
    _showFavoritesOnly = false;
    _filterOccasion = null;
    _filterSeason = null;
    _filterFolder = null;
    notifyListeners();
  }

  /// Rastgele kombin oluştur
  Outfit? generateRandomOutfit(List<ClothingItem> allItems) {
    final random = Random();
    final tops = allItems
        .where((i) => i.category == 'Üst Giyim' && !i.isArchived)
        .toList();
    final bottoms = allItems
        .where((i) => i.category == 'Alt Giyim' && !i.isArchived)
        .toList();
    final shoes = allItems
        .where((i) => i.category == 'Ayakkabı' && !i.isArchived)
        .toList();

    if (tops.isEmpty || bottoms.isEmpty) return null;

    final selectedUids = <String>[
      tops[random.nextInt(tops.length)].uid,
      bottoms[random.nextInt(bottoms.length)].uid,
    ];

    if (shoes.isNotEmpty) {
      selectedUids.add(shoes[random.nextInt(shoes.length)].uid);
    }

    final now = DateTime.now();
    return Outfit(
      uid: _uuid.v4(),
      name: 'Rastgele Kombin',
      clothingItemUids: selectedUids,
      createdAt: now,
      updatedAt: now,
    );
  }
}
