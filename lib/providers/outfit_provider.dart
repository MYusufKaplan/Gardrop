import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

import '../models/outfit.dart';
import '../models/clothing_item.dart';
import '../services/database_service.dart';

class OutfitProvider extends ChangeNotifier {
  final DatabaseService _db = DatabaseService();
  static const _uuid = Uuid();

  List<Outfit> _outfits = [];
  bool _showFavoritesOnly = false;
  String? _filterOccasion;
  String? _filterSeason;

  List<Outfit> get outfits {
    var result = _outfits.where((o) {
      if (_showFavoritesOnly && !o.isFavorite) return false;
      if (_filterOccasion != null && o.occasion != _filterOccasion) {
        return false;
      }
      if (_filterSeason != null && o.season != _filterSeason) return false;
      return true;
    }).toList();
    return result;
  }

  List<Outfit> get allOutfits => _outfits;
  bool get showFavoritesOnly => _showFavoritesOnly;
  String? get filterOccasion => _filterOccasion;
  String? get filterSeason => _filterSeason;
  bool get hasActiveFilters =>
      _showFavoritesOnly || _filterOccasion != null || _filterSeason != null;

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
  }) async {
    final now = DateTime.now();
    final outfit = Outfit(
      uid: _uuid.v4(),
      name: name,
      clothingItemUids: clothingItemUids,
      occasion: occasion,
      season: season,
      notes: notes,
      createdAt: now,
      updatedAt: now,
    );

    await _db.saveOutfit(outfit);
    _outfits.insert(0, outfit);
    notifyListeners();
    return outfit;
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
      await _db.deleteOutfit(outfit.id!);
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

  void clearFilters() {
    _showFavoritesOnly = false;
    _filterOccasion = null;
    _filterSeason = null;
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
