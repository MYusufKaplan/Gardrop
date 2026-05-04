import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:intl/intl.dart';

import '../models/clothing_item.dart';
import '../models/outfit.dart';
import 'database_service.dart';

/// Yedekleme ve geri yükleme servisi
/// Verileri JSON olarak dışa aktarır, Dosyalar uygulamasına kaydeder
class BackupService {
  static final _db = DatabaseService();

  /// Tüm verileri JSON olarak dışa aktar ve paylaş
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

    final dir = await getTemporaryDirectory();
    final dateStr = DateFormat('yyyy-MM-dd_HH-mm').format(DateTime.now());
    final file = File('${dir.path}/gardrop_yedek_$dateStr.json');
    await file.writeAsString(jsonStr);

    await Share.shareXFiles([XFile(file.path)], subject: 'Gardırop Yedeği');
  }

  static Map<String, dynamic> _clothingToJson(ClothingItem item) {
    return {
      'uid': item.uid,
      'name': item.name,
      'imagePath': item.imagePath,
      'category': item.category,
      'subCategory': item.subCategory,
      'colors': item.colors,
      'patterns': item.patterns,
      'brand': item.brand,
      'seasons': item.seasons,
      'occasions': item.occasions,
      'price': item.price,
      'purchaseDate': item.purchaseDate?.toIso8601String(),
      'notes': item.notes,
      'isFavorite': item.isFavorite,
      'isArchived': item.isArchived,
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
      'rating': outfit.rating,
      'isFavorite': outfit.isFavorite,
      'timesWorn': outfit.timesWorn,
      'createdAt': outfit.createdAt.toIso8601String(),
      'updatedAt': outfit.updatedAt.toIso8601String(),
    };
  }
}
