import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:uuid/uuid.dart';

// ignore: avoid_web_libraries_in_flutter
import 'dart:html' as html;

import '../models/clothing_item.dart';
import '../models/outfit.dart';
import 'database_service.dart';

/// Yedekleme ve geri yükleme servisi (web uyumlu)
class BackupService {
  static final _db = DatabaseService();

  /// Tüm verileri JSON olarak dışa aktar — web'de dosya indirme olarak çalışır
  static Future<void> exportBackup() async {
    final clothes = await _db.getAllClothingItems();
    final outfits = await _db.getAllOutfits();

    final data = {
      'version': 1,
      'exportDate': DateTime.now().toIso8601String(),
      'clothes': clothes.map(_clothingToJson).toList(),
      'outfits': outfits.map(_outfitToJson).toList(),
    };

    final jsonStr = const JsonEncoder.withIndent('  ').convert(data);

    // Web: trigger download
    final bytes = utf8.encode(jsonStr);
    final blob = html.Blob([bytes], 'application/json');
    final url = html.Url.createObjectUrlFromBlob(blob);
    final now = DateTime.now();
    final dateStr =
        '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
    final anchor = html.AnchorElement(href: url)
      ..setAttribute('download', 'gardrop_yedek_$dateStr.json')
      ..click();
    html.Url.revokeObjectUrl(url);
  }

  /// JSON yedek dosyasını içe aktar
  static Future<int> importBackup() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['json'],
      withData: true,
    );

    if (result == null || result.files.isEmpty) {
      return 0;
    }

    final fileBytes = result.files.single.bytes;
    if (fileBytes == null) return 0;

    final jsonStr = utf8.decode(fileBytes);
    final data = jsonDecode(jsonStr) as Map<String, dynamic>;

    int importedCount = 0;

    // Kıyafetleri içe aktar
    if (data['clothes'] != null) {
      final clothesList = data['clothes'] as List<dynamic>;
      for (final itemJson in clothesList) {
        final map = itemJson as Map<String, dynamic>;
        final item = _clothingFromJson(map);
        await _db.saveClothingItem(item);
        importedCount++;
      }
    }

    // Kombinleri içe aktar
    if (data['outfits'] != null) {
      final outfitsList = data['outfits'] as List<dynamic>;
      for (final outfitJson in outfitsList) {
        final map = outfitJson as Map<String, dynamic>;
        final outfit = _outfitFromJson(map);
        await _db.saveOutfit(outfit);
        importedCount++;
      }
    }

    return importedCount;
  }

  static ClothingItem _clothingFromJson(Map<String, dynamic> map) {
    List<ClothingColor> colors = [];
    if (map['colors'] != null) {
      final colorsList = map['colors'];
      if (colorsList is List) {
        for (final c in colorsList) {
          if (c is Map<String, dynamic>) {
            colors.add(
              ClothingColor(
                name: c['name'] as String? ?? '',
                hex: c['hex'] as String? ?? '808080',
              ),
            );
          } else if (c is String) {
            colors.add(ClothingColor(name: c, hex: '808080'));
          }
        }
      }
    }

    return ClothingItem(
      uid: map['uid'] as String? ?? const Uuid().v4(),
      name: map['name'] as String? ?? 'İsimsiz',
      imagePath: map['imagePath'] as String? ?? '',
      category: map['category'] as String? ?? 'Diğer',
      subCategory: map['subCategory'] as String?,
      fit: map['fit'] as String?,
      fabric: map['fabric'] as String?,
      colors: colors,
      patterns: _parseStringList(map['patterns']),
      brand: map['brand'] as String?,
      seasons: _parseStringList(map['seasons']),
      occasions: _parseStringList(map['occasions']),
      price: (map['price'] as num?)?.toDouble(),
      purchaseDate: map['purchaseDate'] != null
          ? DateTime.tryParse(map['purchaseDate'] as String)
          : null,
      notes: map['notes'] as String?,
      isFavorite: map['isFavorite'] == true || map['isFavorite'] == 1,
      isArchived: map['isArchived'] == true || map['isArchived'] == 1,
      isWishlist: map['isWishlist'] == true || map['isWishlist'] == 1,
      timesWorn: (map['timesWorn'] as num?)?.toInt() ?? 0,
      createdAt: map['createdAt'] != null
          ? DateTime.parse(map['createdAt'] as String)
          : DateTime.now(),
      updatedAt: map['updatedAt'] != null
          ? DateTime.parse(map['updatedAt'] as String)
          : DateTime.now(),
    );
  }

  static Outfit _outfitFromJson(Map<String, dynamic> map) {
    return Outfit(
      uid: map['uid'] as String? ?? const Uuid().v4(),
      name: map['name'] as String? ?? 'İsimsiz Kombin',
      clothingItemUids: _parseStringList(map['clothingItemUids']),
      occasion: map['occasion'] as String?,
      season: map['season'] as String?,
      notes: map['notes'] as String?,
      folder: map['folder'] as String?,
      rating: (map['rating'] as num?)?.toInt() ?? 0,
      isFavorite: map['isFavorite'] == true || map['isFavorite'] == 1,
      timesWorn: (map['timesWorn'] as num?)?.toInt() ?? 0,
      createdAt: map['createdAt'] != null
          ? DateTime.parse(map['createdAt'] as String)
          : DateTime.now(),
      updatedAt: map['updatedAt'] != null
          ? DateTime.parse(map['updatedAt'] as String)
          : DateTime.now(),
    );
  }

  static List<String> _parseStringList(dynamic value) {
    if (value == null) return [];
    if (value is List) {
      return value.map((e) => e.toString()).toList();
    }
    if (value is String && value.isNotEmpty) {
      return value.split(',');
    }
    return [];
  }

  static Map<String, dynamic> _clothingToJson(ClothingItem item) {
    return {
      'uid': item.uid,
      'name': item.name,
      'imagePath': item.imagePath,
      'category': item.category,
      'subCategory': item.subCategory,
      'fit': item.fit,
      'fabric': item.fabric,
      'colors': item.colors.map((c) => {'name': c.name, 'hex': c.hex}).toList(),
      'patterns': item.patterns,
      'brand': item.brand,
      'seasons': item.seasons,
      'occasions': item.occasions,
      'price': item.price,
      'purchaseDate': item.purchaseDate?.toIso8601String(),
      'notes': item.notes,
      'isFavorite': item.isFavorite,
      'isArchived': item.isArchived,
      'isWishlist': item.isWishlist,
      'timesWorn': item.timesWorn,
      'createdAt': item.createdAt.toIso8601String(),
      'updatedAt': item.updatedAt.toIso8601String(),
    };
  }

  static Map<String, dynamic> _outfitToJson(Outfit outfit) {
    return {
      'uid': outfit.uid,
      'name': outfit.name,
      'clothingItemUids': outfit.clothingItemUids,
      'occasion': outfit.occasion,
      'season': outfit.season,
      'notes': outfit.notes,
      'folder': outfit.folder,
      'rating': outfit.rating,
      'isFavorite': outfit.isFavorite,
      'timesWorn': outfit.timesWorn,
      'createdAt': outfit.createdAt.toIso8601String(),
      'updatedAt': outfit.updatedAt.toIso8601String(),
    };
  }
}
