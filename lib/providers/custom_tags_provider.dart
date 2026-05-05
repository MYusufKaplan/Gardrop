import 'package:flutter/material.dart';
import 'package:sqflite/sqflite.dart';

import '../constants/colors.dart';
import '../constants/categories.dart';
import '../services/database_service.dart';

/// Kullanıcının eklediği özel renkleri, desenleri ve kategorileri yönetir.
/// Bunlar varsayılan listelerin sonuna eklenir.
class CustomTagsProvider extends ChangeNotifier {
  List<CustomColor> _customColors = [];
  List<String> _customPatterns = [];
  List<String> _customCategories = [];

  List<CustomColor> get customColors => _customColors;
  List<String> get customPatterns => _customPatterns;
  List<String> get customCategories => _customCategories;

  /// Tüm renkler: varsayılan + özel
  Map<String, Color> get allColors {
    final map = Map<String, Color>.from(ClothingColors.all);
    for (final c in _customColors) {
      map[c.name] = c.color;
    }
    return map;
  }

  List<String> get allColorNames => allColors.keys.toList();

  /// Tüm desenler: varsayılan + özel
  List<String> get allPatterns {
    return [...Patterns.all, ..._customPatterns];
  }

  /// Tüm kategoriler: varsayılan + özel
  List<String> get allCategories {
    return [...Categories.all, ..._customCategories];
  }

  Future<void> load() async {
    final db = await DatabaseService.database;

    // Tabloyu oluştur (yoksa)
    await db.execute('''
      CREATE TABLE IF NOT EXISTS custom_colors (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL UNIQUE,
        hex TEXT NOT NULL
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS custom_patterns (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL UNIQUE
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS custom_categories (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL UNIQUE
      )
    ''');

    final colorMaps = await db.query('custom_colors');
    _customColors = colorMaps.map((m) {
      final hex = m['hex'] as String;
      final colorValue = int.parse(hex, radix: 16);
      return CustomColor(name: m['name'] as String, color: Color(colorValue));
    }).toList();

    final patternMaps = await db.query('custom_patterns');
    _customPatterns = patternMaps.map((m) => m['name'] as String).toList();

    final categoryMaps = await db.query('custom_categories');
    _customCategories = categoryMaps.map((m) => m['name'] as String).toList();

    notifyListeners();
  }

  Future<void> addColor(String name, Color color) async {
    // Zaten varsa ekleme
    if (allColors.containsKey(name)) return;

    final db = await DatabaseService.database;
    final hex = color.toARGB32().toRadixString(16).padLeft(8, '0');
    await db.insert('custom_colors', {
      'name': name,
      'hex': hex,
    }, conflictAlgorithm: ConflictAlgorithm.ignore);

    _customColors.add(CustomColor(name: name, color: color));
    notifyListeners();
  }

  Future<void> removeColor(String name) async {
    final db = await DatabaseService.database;
    await db.delete('custom_colors', where: 'name = ?', whereArgs: [name]);
    _customColors.removeWhere((c) => c.name == name);
    notifyListeners();
  }

  Future<void> addPattern(String name) async {
    if (allPatterns.contains(name)) return;

    final db = await DatabaseService.database;
    await db.insert('custom_patterns', {
      'name': name,
    }, conflictAlgorithm: ConflictAlgorithm.ignore);

    _customPatterns.add(name);
    notifyListeners();
  }

  Future<void> removePattern(String name) async {
    final db = await DatabaseService.database;
    await db.delete('custom_patterns', where: 'name = ?', whereArgs: [name]);
    _customPatterns.remove(name);
    notifyListeners();
  }

  Future<void> addCategory(String name) async {
    if (allCategories.contains(name)) return;

    final db = await DatabaseService.database;
    await db.insert('custom_categories', {
      'name': name,
    }, conflictAlgorithm: ConflictAlgorithm.ignore);

    _customCategories.add(name);
    notifyListeners();
  }

  Future<void> removeCategory(String name) async {
    final db = await DatabaseService.database;
    await db.delete('custom_categories', where: 'name = ?', whereArgs: [name]);
    _customCategories.remove(name);
    notifyListeners();
  }
}

class CustomColor {
  final String name;
  final Color color;

  const CustomColor({required this.name, required this.color});
}
