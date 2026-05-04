import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';

import '../models/clothing_item.dart';
import '../models/outfit.dart';
import '../models/calendar_entry.dart';

class DatabaseService {
  static Database? _database;

  static Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDatabase();
    return _database!;
  }

  static Future<Database> _initDatabase() async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, 'gardrop.db');

    return openDatabase(
      path,
      version: 1,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE clothing_items (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            uid TEXT NOT NULL UNIQUE,
            name TEXT NOT NULL,
            imagePath TEXT NOT NULL,
            category TEXT NOT NULL,
            subCategory TEXT,
            colors TEXT,
            pattern TEXT,
            brand TEXT,
            season TEXT,
            occasion TEXT,
            price REAL,
            purchaseDate TEXT,
            notes TEXT,
            isFavorite INTEGER DEFAULT 0,
            isArchived INTEGER DEFAULT 0,
            timesWorn INTEGER DEFAULT 0,
            createdAt TEXT NOT NULL,
            updatedAt TEXT NOT NULL
          )
        ''');

        await db.execute('''
          CREATE TABLE outfits (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            uid TEXT NOT NULL UNIQUE,
            name TEXT NOT NULL,
            clothingItemUids TEXT NOT NULL,
            occasion TEXT,
            season TEXT,
            notes TEXT,
            rating INTEGER DEFAULT 0,
            isFavorite INTEGER DEFAULT 0,
            timesWorn INTEGER DEFAULT 0,
            createdAt TEXT NOT NULL,
            updatedAt TEXT NOT NULL
          )
        ''');

        await db.execute('''
          CREATE TABLE calendar_entries (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            uid TEXT NOT NULL UNIQUE,
            date TEXT NOT NULL,
            outfitUid TEXT NOT NULL,
            notes TEXT,
            createdAt TEXT NOT NULL
          )
        ''');
      },
    );
  }

  static Future<void> initialize() async {
    await database;
  }

  // ─── Kıyafet İşlemleri ───

  Future<List<ClothingItem>> getAllClothingItems() async {
    final db = await database;
    final maps = await db.query('clothing_items');
    return maps.map((m) => ClothingItem.fromMap(m)).toList();
  }

  Future<ClothingItem?> getClothingItemByUid(String uid) async {
    final db = await database;
    final maps = await db.query(
      'clothing_items',
      where: 'uid = ?',
      whereArgs: [uid],
    );
    if (maps.isEmpty) return null;
    return ClothingItem.fromMap(maps.first);
  }

  Future<int> saveClothingItem(ClothingItem item) async {
    final db = await database;
    if (item.id != null) {
      await db.update(
        'clothing_items',
        item.toMap(),
        where: 'id = ?',
        whereArgs: [item.id],
      );
      return item.id!;
    } else {
      final id = await db.insert('clothing_items', item.toMap());
      item.id = id;
      return id;
    }
  }

  Future<void> deleteClothingItem(int id) async {
    final db = await database;
    await db.delete('clothing_items', where: 'id = ?', whereArgs: [id]);
  }

  // ─── Kombin İşlemleri ───

  Future<List<Outfit>> getAllOutfits() async {
    final db = await database;
    final maps = await db.query('outfits');
    return maps.map((m) => Outfit.fromMap(m)).toList();
  }

  Future<Outfit?> getOutfitByUid(String uid) async {
    final db = await database;
    final maps = await db.query('outfits', where: 'uid = ?', whereArgs: [uid]);
    if (maps.isEmpty) return null;
    return Outfit.fromMap(maps.first);
  }

  Future<int> saveOutfit(Outfit outfit) async {
    final db = await database;
    if (outfit.id != null) {
      await db.update(
        'outfits',
        outfit.toMap(),
        where: 'id = ?',
        whereArgs: [outfit.id],
      );
      return outfit.id!;
    } else {
      final id = await db.insert('outfits', outfit.toMap());
      outfit.id = id;
      return id;
    }
  }

  Future<void> deleteOutfit(int id) async {
    final db = await database;
    await db.delete('outfits', where: 'id = ?', whereArgs: [id]);
  }

  // ─── Takvim İşlemleri ───

  Future<List<CalendarEntry>> getCalendarEntries() async {
    final db = await database;
    final maps = await db.query('calendar_entries');
    return maps.map((m) => CalendarEntry.fromMap(m)).toList();
  }

  Future<List<CalendarEntry>> getEntriesForDate(DateTime date) async {
    final db = await database;
    final start = DateTime(date.year, date.month, date.day).toIso8601String();
    final end = DateTime(date.year, date.month, date.day + 1).toIso8601String();
    final maps = await db.query(
      'calendar_entries',
      where: 'date >= ? AND date < ?',
      whereArgs: [start, end],
    );
    return maps.map((m) => CalendarEntry.fromMap(m)).toList();
  }

  Future<int> saveCalendarEntry(CalendarEntry entry) async {
    final db = await database;
    if (entry.id != null) {
      await db.update(
        'calendar_entries',
        entry.toMap(),
        where: 'id = ?',
        whereArgs: [entry.id],
      );
      return entry.id!;
    } else {
      final id = await db.insert('calendar_entries', entry.toMap());
      entry.id = id;
      return id;
    }
  }

  Future<void> deleteCalendarEntry(int id) async {
    final db = await database;
    await db.delete('calendar_entries', where: 'id = ?', whereArgs: [id]);
  }
}
