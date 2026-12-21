import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

import '../models/calendar_entry.dart';
import '../services/database_service.dart';

class CalendarProvider extends ChangeNotifier {
  final DatabaseService _db = DatabaseService();
  static const _uuid = Uuid();

  List<CalendarEntry> _entries = [];

  List<CalendarEntry> get entries => _entries;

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
    notifyListeners();
    return entry;
  }

  Future<void> deleteEntry(CalendarEntry entry) async {
    await _db.deleteCalendarEntry(entry.id ?? 0, uid: entry.uid);
    _entries.removeWhere((e) => e.uid == entry.uid);
    notifyListeners();
  }
}
