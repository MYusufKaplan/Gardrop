import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

import '../models/clothing_item.dart';
import '../services/analytics_service.dart';
import '../services/database_service.dart';
import '../services/image_service.dart';

enum WardrobeSort { newest, mostWorn, leastWorn, name }

class WardrobeProvider extends ChangeNotifier {
  final DatabaseService _db = DatabaseService();
  static const _uuid = Uuid();

  List<ClothingItem> _items = [];
  final Map<String, Timer> _pendingDeleteTimers = {};
  final Map<String, ClothingItem> _pendingDeletedItems = {};
  bool _isLoading = false;
  String? _selectedCategory;
  String? _selectedSeason;
  String _searchQuery = '';
  bool _showArchived = false;
  bool _showFavoritesOnly = false;
  WardrobeSort _sort = WardrobeSort.newest;

  bool get isLoading => _isLoading;

  List<ClothingItem> get items => _filteredItems;
  List<ClothingItem> get allItems => _items;
  List<ClothingItem> get ownedItems =>
      _items.where((i) => !i.isWishlist && !i.isArchived).toList();
  List<ClothingItem> get wishlistItems {
    final result = _items
        .where((i) => i.isWishlist && !i.isArchived)
        .toList();
    result.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return result;
  }

  Set<String> get wishlistUids =>
      _items.where((i) => i.isWishlist).map((i) => i.uid).toSet();

  String? get selectedCategory => _selectedCategory;
  String? get selectedSeason => _selectedSeason;
  String get searchQuery => _searchQuery;
  bool get showArchived => _showArchived;
  bool get showFavoritesOnly => _showFavoritesOnly;
  WardrobeSort get sort => _sort;

  int get activeFilterCount {
    var count = 0;
    if (_showFavoritesOnly) count++;
    if (_showArchived) count++;
    if (_selectedSeason != null) count++;
    if (_sort != WardrobeSort.newest) count++;
    return count;
  }

  bool get hasActiveFilters => activeFilterCount > 0;

  List<ClothingItem> get _filteredItems {
    var result = _items.where((item) {
      if (item.isWishlist) return false;
      if (!_showArchived && item.isArchived) return false;
      if (_showArchived && !item.isArchived) return false;
      if (_showFavoritesOnly && !item.isFavorite) return false;
      if (_selectedCategory != null && item.category != _selectedCategory) {
        return false;
      }
      if (_selectedSeason != null &&
          !item.seasons.contains(_selectedSeason) &&
          !item.seasons.contains('Tüm Mevsimler')) {
        return false;
      }
      if (_searchQuery.isNotEmpty) {
        final query = _searchQuery.toLowerCase();
        return item.name.toLowerCase().contains(query) ||
            item.category.toLowerCase().contains(query) ||
            (item.brand?.toLowerCase().contains(query) ?? false) ||
            item.colors.any((c) => c.name.toLowerCase().contains(query));
      }
      return true;
    }).toList();

    switch (_sort) {
      case WardrobeSort.newest:
        result.sort((a, b) => b.createdAt.compareTo(a.createdAt));
        break;
      case WardrobeSort.mostWorn:
        result.sort((a, b) => b.timesWorn.compareTo(a.timesWorn));
        break;
      case WardrobeSort.leastWorn:
        result.sort((a, b) => a.timesWorn.compareTo(b.timesWorn));
        break;
      case WardrobeSort.name:
        result.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
        break;
    }
    return result;
  }

  Future<void> loadItems() async {
    _isLoading = true;
    notifyListeners();
    try {
      _items = await _db.getAllClothingItems();
      AnalyticsService.syncUserProperties(wardrobeCount: ownedItems.length);
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<ClothingItem> addItem({
    required String name,
    required String imagePath,
    required String category,
    String? subCategory,
    String? fit,
    String? fabric,
    required List<ClothingColor> colors,
    List<String> patterns = const [],
    String? brand,
    List<String> seasons = const [],
    List<String> occasions = const [],
    double? price,
    DateTime? purchaseDate,
    String? notes,
    bool isWishlist = false,
  }) async {
    final now = DateTime.now();
    final item = ClothingItem(
      uid: _uuid.v4(),
      name: name,
      imagePath: imagePath,
      category: category,
      subCategory: subCategory,
      fit: fit,
      fabric: fabric,
      colors: colors,
      patterns: patterns,
      brand: brand,
      seasons: seasons,
      occasions: occasions,
      price: price,
      purchaseDate: purchaseDate,
      notes: notes,
      isWishlist: isWishlist,
      createdAt: now,
      updatedAt: now,
    );

    await _db.saveClothingItem(item);
    _items.add(item);
    AnalyticsService.logEvent(
      'item_added',
      category: 'wardrobe',
      params: {
        'category': category,
        'is_wishlist': isWishlist,
        'has_price': price != null && price > 0,
        'has_brand': brand != null && brand.trim().isNotEmpty,
        'color_count': colors.length,
      },
    );
    AnalyticsService.syncUserProperties(wardrobeCount: ownedItems.length);
    notifyListeners();
    return item;
  }

  Future<void> updateItem(ClothingItem item) async {
    item.updatedAt = DateTime.now();
    await _db.saveClothingItem(item);
    final index = _items.indexWhere((i) => i.id == item.id);
    if (index != -1) {
      _items[index] = item;
    }
    notifyListeners();
  }

  Future<void> deleteItem(ClothingItem item) async {
    await ImageService.deleteImage(item.imagePath);
    if (item.id != null) {
      await _db.deleteClothingItem(item.id!, uid: item.uid);
    }
    _items.removeWhere((i) => i.id == item.id);
    AnalyticsService.logEvent(
      'item_deleted',
      category: 'wardrobe',
      params: {'category': item.category, 'is_wishlist': item.isWishlist},
    );
    AnalyticsService.syncUserProperties(wardrobeCount: ownedItems.length);
    notifyListeners();
  }

  /// Immediately hides the item from UI and commits server DELETE after 5s
  /// unless [restorePendingItem] is called (e.g. Undo SnackBar).
  void deleteItemWithUndo(ClothingItem item) {
    _pendingDeleteTimers[item.uid]?.cancel();
    _pendingDeletedItems[item.uid] = item;
    _items.removeWhere((i) => i.uid == item.uid);
    notifyListeners();
    _pendingDeleteTimers[item.uid] = Timer(const Duration(seconds: 5), () async {
      final removed = _pendingDeletedItems.remove(item.uid);
      _pendingDeleteTimers.remove(item.uid);
      if (removed != null && removed.id != null) {
        await ImageService.deleteImage(removed.imagePath);
        await _db.deleteClothingItem(removed.id!, uid: removed.uid);
      }
    });
  }

  void restorePendingItem(String uid) {
    _pendingDeleteTimers.remove(uid)?.cancel();
    final item = _pendingDeletedItems.remove(uid);
    if (item != null) {
      _items.insert(0, item);
      notifyListeners();
    }
  }

  Future<void> toggleFavorite(ClothingItem item) async {
    item.isFavorite = !item.isFavorite;
    AnalyticsService.logEvent(
      'item_favorited',
      category: 'wardrobe',
      params: {'favorited': item.isFavorite, 'category': item.category},
    );
    await updateItem(item);
  }

  Future<void> toggleArchive(ClothingItem item) async {
    item.isArchived = !item.isArchived;
    AnalyticsService.logEvent(
      'item_archived',
      category: 'wardrobe',
      params: {'archived': item.isArchived, 'category': item.category},
    );
    await updateItem(item);
  }

  Future<void> markAsPurchased(
    ClothingItem item, {
    double? finalPrice,
    DateTime? purchaseDate,
  }) async {
    item.isWishlist = false;
    if (finalPrice != null) {
      item.price = finalPrice;
    }
    item.purchaseDate = purchaseDate ?? item.purchaseDate ?? DateTime.now();
    AnalyticsService.logEvent(
      'wishlist_purchased',
      category: 'wardrobe',
      params: {'category': item.category, 'has_price': item.price != null},
    );
    await updateItem(item);
  }

  Future<void> incrementWorn(ClothingItem item) async {
    item.timesWorn++;
    AnalyticsService.logEvent(
      'item_worn_logged',
      category: 'engagement',
      params: {'category': item.category},
    );
    await updateItem(item);
  }

  void setCategory(String? category) {
    _selectedCategory = category;
    notifyListeners();
  }

  void setSeason(String? season) {
    _selectedSeason = season;
    notifyListeners();
  }

  void setSort(WardrobeSort sort) {
    _sort = sort;
    notifyListeners();
  }

  void clearFilters() {
    _selectedSeason = null;
    _showFavoritesOnly = false;
    _showArchived = false;
    _sort = WardrobeSort.newest;
    notifyListeners();
  }

  bool takeWelcomeBonusUnlocked() => _db.takeWelcomeBonusUnlocked();

  void reset() {
    for (final timer in _pendingDeleteTimers.values) {
      timer.cancel();
    }
    _pendingDeleteTimers.clear();
    _pendingDeletedItems.clear();
    _items = [];
    _isLoading = false;
    _selectedCategory = null;
    _selectedSeason = null;
    _searchQuery = '';
    _showArchived = false;
    _showFavoritesOnly = false;
    _sort = WardrobeSort.newest;
    notifyListeners();
  }

  void setSearchQuery(String query) {
    _searchQuery = query;
    notifyListeners();
  }

  void setShowArchived(bool value) {
    _showArchived = value;
    notifyListeners();
  }

  void setShowFavoritesOnly(bool value) {
    _showFavoritesOnly = value;
    notifyListeners();
  }

  List<ClothingItem> getItemsByUids(List<String> uids) {
    return _items.where((item) => uids.contains(item.uid)).toList();
  }
}
