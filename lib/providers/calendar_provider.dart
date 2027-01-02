import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

import '../models/calendar_entry.dart';
import '../models/clothing_item.dart';
import '../models/outfit.dart';
import '../services/analytics_service.dart';
import '../services/database_service.dart';
import '../services/storage_helper.dart' as storage;

class CalendarProvider extends ChangeNotifier {
  final DatabaseService _db = DatabaseService();
  static const _uuid = Uuid();
  static const _noRepeatKey = 'gardrop_no_repeat_days';
  static const _mainCategories = {
    'Üst Giyim',
    'Alt Giyim',
    'Elbise',
    'Dış Giyim',
  };

  List<CalendarEntry> _entries = [];
  int _noRepeatDays = 7;

  CalendarProvider() {
    final saved = storage.readLocalValue(_noRepeatKey);
    final parsed = int.tryParse(saved ?? '');
    if (parsed != null && parsed >= 0 && parsed <= 30) {
      _noRepeatDays = parsed;
    }
  }

  List<CalendarEntry> get entries => _entries;
  int get noRepeatDays => _noRepeatDays;

  void setNoRepeatDays(int days) {
    final clamped = days.clamp(0, 30);
    if (_noRepeatDays == clamped) return;
    _noRepeatDays = clamped;
    storage.writeLocalValue(_noRepeatKey, '$clamped');
    AnalyticsService.logEvent(
      'no_repeat_days_changed',
      category: 'settings',
      params: {'days': clamped},
    );
    notifyListeners();
  }

  /// Son `noRepeatDays` gün içinde giyilmiş ana parçaları döndürür.
  List<ClothingItem> recentlyWornMainPieces(
    List<ClothingItem> pieces,
    List<Outfit> allOutfits, {
    DateTime? referenceDate,
  }) {
    if (_noRepeatDays <= 0 || pieces.isEmpty) return const [];
    final ref = referenceDate ?? DateTime.now();
    final refDay = DateTime(ref.year, ref.month, ref.day);
    final outfitByUid = {for (final o in allOutfits) o.uid: o};
    final wornUids = <String>{};

    for (final entry in _entries) {
      final entryDay = DateTime(
        entry.date.year,
        entry.date.month,
        entry.date.day,
      );
      final diff = refDay.difference(entryDay).inDays.abs();
      if (diff == 0 && entryDay == refDay) continue;
      if (diff <= _noRepeatDays) {
        final o = outfitByUid[entry.outfitUid];
        if (o != null) {
          wornUids.addAll(o.clothingItemUids);
        }
      }
    }
    return pieces
        .where(
          (p) => _mainCategories.contains(p.category) && wornUids.contains(p.uid),
        )
        .toList();
  }

  Future<void> loadEntries() async {
    _entries = await _db.getCalendarEntries();
    _entries.sort((a, b) => b.date.compareTo(a.date));
    notifyListeners();
  }

  List<CalendarEntry> entriesForDate(DateTime date) {
    return _entries.where((e) {
      return e.date.year == date.year &&
          e.date.month == date.month &&
          e.date.day == date.day;
    }).toList();
  }

  Future<CalendarEntry> logOutfitForDate(
    DateTime date,
    String outfitUid, {
    String? notes,
  }) async {
    final normalized = DateTime(date.year, date.month, date.day);
    final entry = CalendarEntry(
      uid: _uuid.v4(),
      date: normalized,
      outfitUid: outfitUid,
      notes: notes,
      createdAt: DateTime.now(),
    );
    await _db.saveCalendarEntry(entry);
    _entries.insert(0, entry);
    AnalyticsService.logEvent('calendar_outfit_logged', category: 'engagement');
    notifyListeners();
    return entry;
  }

  Future<void> deleteEntry(CalendarEntry entry) async {
    await _db.deleteCalendarEntry(entry.id ?? 0, uid: entry.uid);
    _entries.removeWhere((e) => e.uid == entry.uid);
    AnalyticsService.logEvent('calendar_entry_deleted', category: 'engagement');
    notifyListeners();
  }

  void reset() {
    _entries = [];
    notifyListeners();
  }
}
