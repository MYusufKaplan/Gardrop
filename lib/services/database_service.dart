import '../models/clothing_item.dart';
import '../models/outfit.dart';
import '../models/calendar_entry.dart';
import 'api_service.dart';

/// Database service that delegates all persistence to the Go backend API.
/// Maintains the same interface so providers don't need changes.
class DatabaseService {
  bool _lastSaveUnlockedWelcomeBonus = false;

  bool takeWelcomeBonusUnlocked() {
    final v = _lastSaveUnlockedWelcomeBonus;
    _lastSaveUnlockedWelcomeBonus = false;
    return v;
  }

  static Future<void> initialize() async {
    // No local DB to initialize — just verify server is reachable
    // Could add a health check here if desired
  }

  // ─── Kıyafet İşlemleri ───

  Future<List<ClothingItem>> getAllClothingItems() async {
    final maps = await ApiService.getAllClothingItems();
    return maps.map((m) => ClothingItem.fromMap(_normalizeMap(m))).toList();
  }

  Future<ClothingItem?> getClothingItemByUid(String uid) async {
    final map = await ApiService.getClothingItemByUid(uid);
    if (map == null) return null;
    return ClothingItem.fromMap(_normalizeMap(map));
  }

  Future<int> saveClothingItem(ClothingItem item) async {
    final savedMap = await ApiService.saveClothingItemWithSync(item.toMap());
    _lastSaveUnlockedWelcomeBonus = savedMap['welcomeBonusUnlocked'] == true;
    final saved = ClothingItem.fromMap(_normalizeMap(savedMap));
    item.id = saved.id ?? item.id;
    item.subCategory = saved.subCategory;
    item.fit = saved.fit;
    item.fabric = saved.fabric;
    item.colors = saved.colors;
    item.patterns = saved.patterns;
    item.seasons = saved.seasons;
    item.occasions = saved.occasions;
    return item.id!;
  }

  Future<void> deleteClothingItem(int id, {String? uid}) async {
    if (uid != null) {
      await ApiService.deleteClothingItem(uid);
    }
  }

  // ─── Kombin İşlemleri ───

  Future<List<Outfit>> getAllOutfits() async {
    final maps = await ApiService.getAllOutfits();
    return maps.map((m) => Outfit.fromMap(_normalizeMap(m))).toList();
  }

  Future<Outfit?> getOutfitByUid(String uid) async {
    final maps = await ApiService.getAllOutfits();
    final matching = maps.where((m) => m['uid'] == uid);
    if (matching.isEmpty) return null;
    return Outfit.fromMap(_normalizeMap(matching.first));
  }

  Future<int> saveOutfit(Outfit outfit) async {
    final id = await ApiService.saveOutfit(outfit.toMap());
    outfit.id = id;
    return id;
  }

  Future<void> deleteOutfit(int id, {String? uid}) async {
    if (uid != null) {
      await ApiService.deleteOutfit(uid);
    }
  }

  // ─── Takvim İşlemleri ───

  Future<List<CalendarEntry>> getCalendarEntries() async {
    final maps = await ApiService.getCalendarEntries();
    return maps.map((m) => CalendarEntry.fromMap(_normalizeMap(m))).toList();
  }

  Future<List<CalendarEntry>> getEntriesForDate(DateTime date) async {
    final all = await getCalendarEntries();
    return all.where((e) {
      return e.date.year == date.year &&
          e.date.month == date.month &&
          e.date.day == date.day;
    }).toList();
  }

  Future<int> saveCalendarEntry(CalendarEntry entry) async {
    final id = await ApiService.saveCalendarEntry(entry.toMap());
    entry.id = id;
    return id;
  }

  Future<void> deleteCalendarEntry(int id, {String? uid}) async {
    if (uid != null) {
      await ApiService.deleteCalendarEntry(uid);
    }
  }

  /// Normalize JSON keys — the API returns the same column names as the DB.
  static Map<String, dynamic> _normalizeMap(Map<String, dynamic> m) {
    // Handle null values for integer fields that the Flutter model expects
    return {
      ...m,
      'isFavorite': m['isFavorite'] ?? 0,
      'isArchived': m['isArchived'] ?? 0,
      'isWishlist': m['isWishlist'] ?? 0,
      'timesWorn': m['timesWorn'] ?? 0,
      'rating': m['rating'] ?? 0,
    };
  }
}
