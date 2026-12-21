import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

import '../models/clothing_item.dart';
import '../services/database_service.dart';
import '../services/image_service.dart';

class WardrobeProvider extends ChangeNotifier {
  final DatabaseService _db = DatabaseService();
  static const _uuid = Uuid();

  List<ClothingItem> _items = [];
  String? _selectedCategory;
  String _searchQuery = '';
  bool _showArchived = false;
  bool _showFavoritesOnly = false;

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
  String get searchQuery => _searchQuery;
  bool get showArchived => _showArchived;
  bool get showFavoritesOnly => _showFavoritesOnly;

  List<ClothingItem> get _filteredItems {
    var result = _items.where((item) {
      if (item.isWishlist) return false;
      if (!_showArchived && item.isArchived) return false;
      if (_showArchived && !item.isArchived) return false;
      if (_showFavoritesOnly && !item.isFavorite) return false;
      if (_selectedCategory != null && item.category != _selectedCategory) {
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

    result.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return result;
  }

  Future<void> loadItems() async {
    _items = await _db.getAllClothingItems();
    notifyListeners();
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
    notifyListeners();
  }

  Future<void> toggleFavorite(ClothingItem item) async {
    item.isFavorite = !item.isFavorite;
    await updateItem(item);
  }

  Future<void> toggleArchive(ClothingItem item) async {
    item.isArchived = !item.isArchived;
    await updateItem(item);
  }

  Future<void> markAsPurchased(ClothingItem item) async {
    item.isWishlist = false;
    item.purchaseDate ??= DateTime.now();
    await updateItem(item);
  }

  Future<void> incrementWorn(ClothingItem item) async {
    item.timesWorn++;
    await updateItem(item);
  }

  void setCategory(String? category) {
    _selectedCategory = category;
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
