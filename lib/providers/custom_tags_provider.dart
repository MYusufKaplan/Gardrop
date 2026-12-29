import 'package:flutter/material.dart';

import '../constants/colors.dart';
import '../constants/categories.dart';
import '../services/api_service.dart';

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
    final data = await ApiService.getCustomTags();

    final colorsList = data['colors'] as List<dynamic>? ?? [];
    _customColors = colorsList.map((m) {
      final hex = m['hex'] as String;
      final colorValue = int.parse(hex, radix: 16);
      return CustomColor(name: m['name'] as String, color: Color(colorValue));
    }).toList();

    _customPatterns = (data['patterns'] as List<dynamic>? ?? []).cast<String>();
    _customCategories = (data['categories'] as List<dynamic>? ?? [])
        .cast<String>();

    notifyListeners();
  }

  Future<void> addColor(String name, Color color) async {
    if (allColors.containsKey(name)) return;

    final hex = color.toARGB32().toRadixString(16).padLeft(8, '0');
    await ApiService.addCustomColor(name, hex);

    _customColors.add(CustomColor(name: name, color: color));
    notifyListeners();
  }

  Future<void> removeColor(String name) async {
    await ApiService.removeCustomColor(name);
    _customColors.removeWhere((c) => c.name == name);
    notifyListeners();
  }

  Future<void> addPattern(String name) async {
    if (allPatterns.contains(name)) return;

    await ApiService.addCustomPattern(name);
    _customPatterns.add(name);
    notifyListeners();
  }

  Future<void> removePattern(String name) async {
    await ApiService.removeCustomPattern(name);
    _customPatterns.remove(name);
    notifyListeners();
  }

  Future<void> addCategory(String name) async {
    if (allCategories.contains(name)) return;

    await ApiService.addCustomCategory(name);
    _customCategories.add(name);
    notifyListeners();
  }

  Future<void> removeCategory(String name) async {
    await ApiService.removeCustomCategory(name);
    _customCategories.remove(name);
    notifyListeners();
  }

  void reset() {
    _customColors = [];
    _customPatterns = [];
    _customCategories = [];
    notifyListeners();
  }
}

class CustomColor {
  final String name;
  final Color color;

  const CustomColor({required this.name, required this.color});
}
