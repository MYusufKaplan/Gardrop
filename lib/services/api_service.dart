import 'dart:convert';
import 'dart:typed_data';
import 'package:http/http.dart' as http;
import 'package:flutter_dotenv/flutter_dotenv.dart';

/// Central API client for communicating with the Go backend.
class ApiService {
  static String get baseUrl =>
      dotenv.env['API_URL'] ?? '';

  // ─── Clothing Items ───

  static Future<List<Map<String, dynamic>>> getAllClothingItems() async {
    final response = await http.get(Uri.parse('$baseUrl/api/clothing'));
    if (response.statusCode == 200) {
      final List<dynamic> data = json.decode(response.body);
      return data.cast<Map<String, dynamic>>();
    }
    throw Exception('Failed to load clothing items: ${response.statusCode}');
  }

  static Future<Map<String, dynamic>?> getClothingItemByUid(String uid) async {
    final response = await http.get(Uri.parse('$baseUrl/api/clothing/$uid'));
    if (response.statusCode == 200) {
      return json.decode(response.body) as Map<String, dynamic>;
    }
    if (response.statusCode == 404) return null;
    throw Exception('Failed to get clothing item: ${response.statusCode}');
  }

  static Future<Map<String, dynamic>> saveClothingItemWithSync(
    Map<String, dynamic> item,
  ) async {
    final uid = item['uid'] as String;
    final id = item['id'] as int?;

    if (id != null) {
      // Update
      final response = await http.put(
        Uri.parse('$baseUrl/api/clothing/$uid'),
        headers: {'Content-Type': 'application/json'},
        body: json.encode(item),
      );
      if (response.statusCode == 200) {
        return json.decode(response.body) as Map<String, dynamic>;
      }
      throw Exception('Failed to update clothing item: ${response.statusCode}');
    } else {
      // Create
      final response = await http.post(
        Uri.parse('$baseUrl/api/clothing'),
        headers: {'Content-Type': 'application/json'},
        body: json.encode(item),
      );
      if (response.statusCode == 201) {
        return json.decode(response.body) as Map<String, dynamic>;
      }
      throw Exception('Failed to create clothing item: ${response.statusCode}');
    }
  }

  static Future<int> saveClothingItem(Map<String, dynamic> item) async {
    final data = await saveClothingItemWithSync(item);
    return (data['id'] as num?)?.toInt() ?? (item['id'] as int);
  }

  static Future<void> deleteClothingItem(String uid) async {
    final response = await http.delete(Uri.parse('$baseUrl/api/clothing/$uid'));
    if (response.statusCode != 204) {
      throw Exception('Failed to delete clothing item: ${response.statusCode}');
    }
  }

  // ─── Outfits ───

  static Future<List<Map<String, dynamic>>> getAllOutfits() async {
    final response = await http.get(Uri.parse('$baseUrl/api/outfits'));
    if (response.statusCode == 200) {
      final List<dynamic> data = json.decode(response.body);
      return data.cast<Map<String, dynamic>>();
    }
    throw Exception('Failed to load outfits: ${response.statusCode}');
  }

  static Future<int> saveOutfit(Map<String, dynamic> outfit) async {
    final uid = outfit['uid'] as String;
    final id = outfit['id'] as int?;

    if (id != null) {
      final response = await http.put(
        Uri.parse('$baseUrl/api/outfits/$uid'),
        headers: {'Content-Type': 'application/json'},
        body: json.encode(outfit),
      );
      if (response.statusCode == 200) return id;
      throw Exception('Failed to update outfit: ${response.statusCode}');
    } else {
      final response = await http.post(
        Uri.parse('$baseUrl/api/outfits'),
        headers: {'Content-Type': 'application/json'},
        body: json.encode(outfit),
      );
      if (response.statusCode == 201) {
        final data = json.decode(response.body) as Map<String, dynamic>;
        return data['id'] as int;
      }
      throw Exception('Failed to create outfit: ${response.statusCode}');
    }
  }

  static Future<void> deleteOutfit(String uid) async {
    final response = await http.delete(Uri.parse('$baseUrl/api/outfits/$uid'));
    if (response.statusCode != 204) {
      throw Exception('Failed to delete outfit: ${response.statusCode}');
    }
  }

  // ─── Calendar ───

  static Future<List<Map<String, dynamic>>> getCalendarEntries() async {
    final response = await http.get(Uri.parse('$baseUrl/api/calendar'));
    if (response.statusCode == 200) {
      final List<dynamic> data = json.decode(response.body);
      return data.cast<Map<String, dynamic>>();
    }
    throw Exception('Failed to load calendar entries: ${response.statusCode}');
  }

  static Future<int> saveCalendarEntry(Map<String, dynamic> entry) async {
    final response = await http.post(
      Uri.parse('$baseUrl/api/calendar'),
      headers: {'Content-Type': 'application/json'},
      body: json.encode(entry),
    );
    if (response.statusCode == 201) {
      final data = json.decode(response.body) as Map<String, dynamic>;
      return data['id'] as int;
    }
    throw Exception('Failed to create calendar entry: ${response.statusCode}');
  }

  static Future<void> deleteCalendarEntry(String uid) async {
    final response = await http.delete(Uri.parse('$baseUrl/api/calendar/$uid'));
    if (response.statusCode != 204) {
      throw Exception(
        'Failed to delete calendar entry: ${response.statusCode}',
      );
    }
  }

  // ─── Custom Tags ───

  static Future<Map<String, dynamic>> getCustomTags() async {
    final response = await http.get(Uri.parse('$baseUrl/api/custom-tags'));
    if (response.statusCode == 200) {
      return json.decode(response.body) as Map<String, dynamic>;
    }
    throw Exception('Failed to load custom tags: ${response.statusCode}');
  }

  static Future<void> addCustomColor(String name, String hex) async {
    await http.post(
      Uri.parse('$baseUrl/api/custom-tags/colors'),
      headers: {'Content-Type': 'application/json'},
      body: json.encode({'name': name, 'hex': hex}),
    );
  }

  static Future<void> removeCustomColor(String name) async {
    await http.delete(
      Uri.parse('$baseUrl/api/custom-tags/colors/${Uri.encodeComponent(name)}'),
    );
  }

  static Future<void> addCustomPattern(String name) async {
    await http.post(
      Uri.parse('$baseUrl/api/custom-tags/patterns'),
      headers: {'Content-Type': 'application/json'},
      body: json.encode({'name': name}),
    );
  }

  static Future<void> removeCustomPattern(String name) async {
    await http.delete(
      Uri.parse(
        '$baseUrl/api/custom-tags/patterns/${Uri.encodeComponent(name)}',
      ),
    );
  }

  static Future<void> addCustomCategory(String name) async {
    await http.post(
      Uri.parse('$baseUrl/api/custom-tags/categories'),
      headers: {'Content-Type': 'application/json'},
      body: json.encode({'name': name}),
    );
  }

  static Future<void> removeCustomCategory(String name) async {
    await http.delete(
      Uri.parse(
        '$baseUrl/api/custom-tags/categories/${Uri.encodeComponent(name)}',
      ),
    );
  }

  // ─── Images ───

  /// Upload image bytes and return the server image path.
  static Future<String> uploadImage(Uint8List bytes, String filename) async {
    final uri = Uri.parse('$baseUrl/api/images/upload');
    final request = http.MultipartRequest('POST', uri);
    request.files.add(
      http.MultipartFile.fromBytes('image', bytes, filename: filename),
    );

    final streamedResponse = await request.send();
    final response = await http.Response.fromStream(streamedResponse);

    if (response.statusCode == 201) {
      final data = json.decode(response.body) as Map<String, dynamic>;
      return data['imagePath'] as String;
    }
    throw Exception('Failed to upload image: ${response.statusCode}');
  }

  /// Get the full URL for an image path stored in the DB.
  static String getImageUrl(String imagePath, {bool thumbnail = false}) {
    if (imagePath.startsWith('http')) return imagePath;
    if (thumbnail) return '$baseUrl/uploads/$imagePath?thumb=1';
    return '$baseUrl/uploads/$imagePath';
  }

  // ─── Profil ───

  static Future<Map<String, dynamic>> getProfile() async {
    final response = await http.get(Uri.parse('$baseUrl/api/profile'));
    if (response.statusCode == 200) {
      return json.decode(response.body) as Map<String, dynamic>;
    }
    throw Exception('Failed to load profile: ${response.statusCode}');
  }

  static Future<Map<String, dynamic>> updateProfile(String gender) async {
    final response = await http.put(
      Uri.parse('$baseUrl/api/profile'),
      headers: {'Content-Type': 'application/json'},
      body: json.encode({'gender': gender}),
    );
    if (response.statusCode == 200) {
      return json.decode(response.body) as Map<String, dynamic>;
    }
    throw Exception('Failed to update profile: ${response.statusCode}');
  }

  // ─── AI Servisleri ───

  static Future<Map<String, dynamic>> recreateOutfitFromImage({
    required String imagePath,
    required bool hijabiMode,
  }) async {
    final response = await http
        .post(
          Uri.parse('$baseUrl/api/ai/recreate-outfit'),
          headers: {'Content-Type': 'application/json'},
          body: json.encode({
            'imagePath': imagePath,
            'hijabiMode': hijabiMode,
          }),
        )
        .timeout(const Duration(seconds: 45));
    if (response.statusCode == 200) {
      return json.decode(response.body) as Map<String, dynamic>;
    }
    throw Exception(
      response.body.isNotEmpty
          ? response.body
          : 'Kombin eşleştirme başarısız (${response.statusCode})',
    );
  }

  static Future<Map<String, dynamic>> autoTagImage(String imagePath) async {
    final response = await http.post(
      Uri.parse('$baseUrl/api/ai/auto-tag'),
      headers: {'Content-Type': 'application/json'},
      body: json.encode({'imagePath': imagePath}),
    );
    if (response.statusCode == 200) {
      return json.decode(response.body) as Map<String, dynamic>;
    }
    throw Exception(
      response.body.isNotEmpty
          ? response.body
          : 'Auto-tag başarısız (${response.statusCode})',
    );
  }

  static Future<String> touchUpImage(String imagePath) async {
    final response = await http
        .post(
          Uri.parse('$baseUrl/api/ai/touch-up'),
          headers: {'Content-Type': 'application/json'},
          body: json.encode({'imagePath': imagePath}),
        )
        .timeout(const Duration(seconds: 60));
    if (response.statusCode == 200) {
      final data = json.decode(response.body) as Map<String, dynamic>;
      return data['imagePath'] as String;
    }
    throw Exception(
      response.body.isNotEmpty
          ? response.body
          : 'Stüdyo fotoğrafı oluşturulamadı (${response.statusCode})',
    );
  }

  static Future<String> generateMannequin({
    required List<String> pieceUids,
    String? occasion,
    String? season,
  }) async {
    final response = await http
        .post(
          Uri.parse('$baseUrl/api/ai/mannequin'),
          headers: {'Content-Type': 'application/json'},
          body: json.encode({
            'pieceUids': pieceUids,
            'occasion': occasion ?? '',
            'season': season ?? '',
          }),
        )
        .timeout(const Duration(seconds: 75));
    if (response.statusCode == 200) {
      final data = json.decode(response.body) as Map<String, dynamic>;
      return data['imagePath'] as String;
    }
    throw Exception(
      response.body.isNotEmpty
          ? response.body
          : 'Manken fotoğrafı oluşturulamadı (${response.statusCode})',
    );
  }

  static Future<List<Map<String, dynamic>>> extractColors(
    String imagePath, {
    String? name,
    String? category,
  }) async {
    final response = await http.post(
      Uri.parse('$baseUrl/api/ai/extract-colors'),
      headers: {'Content-Type': 'application/json'},
      body: json.encode({
        'imagePath': imagePath,
        'name': name ?? '',
        'category': category ?? '',
      }),
    );
    if (response.statusCode == 200) {
      final data = json.decode(response.body) as Map<String, dynamic>;
      final list = data['colors'] as List<dynamic>? ?? const [];
      return list.whereType<Map<String, dynamic>>().toList();
    }
    throw Exception(
      response.body.isNotEmpty
          ? response.body
          : 'Renk analizi başarısız (${response.statusCode})',
    );
  }

  static Future<Map<String, dynamic>> critiqueOutfit({
    required List<String> outfitItemUids,
    String? occasion,
    String? season,
  }) async {
    final response = await http.post(
      Uri.parse('$baseUrl/api/ai/critique-outfit'),
      headers: {'Content-Type': 'application/json'},
      body: json.encode({
        'outfitItemUids': outfitItemUids,
        'occasion': occasion ?? '',
        'season': season ?? '',
      }),
    );
    if (response.statusCode == 200) {
      return json.decode(response.body) as Map<String, dynamic>;
    }
    throw Exception(
      response.body.isNotEmpty
          ? response.body
          : 'AI yorumu alınamadı (${response.statusCode})',
    );
  }

  static Future<Map<String, dynamic>> outfitChat({
    required List<Map<String, String>> messages,
    required bool hijabiMode,
    Map<String, dynamic>? weather,
  }) async {
    final response = await http.post(
      Uri.parse('$baseUrl/api/ai/outfit-chat'),
      headers: {'Content-Type': 'application/json'},
      body: json.encode({
        'messages': messages,
        'hijabiMode': hijabiMode,
        'weather': weather,
      }),
    );
    if (response.statusCode == 200) {
      return json.decode(response.body) as Map<String, dynamic>;
    }
    throw Exception(
      response.body.isNotEmpty
          ? response.body
          : 'AI sohbet hatası (${response.statusCode})',
    );
  }

  static Future<Map<String, dynamic>> scrapeWishlist({
    String? url,
    String? imagePath,
  }) async {
    final response = await http.post(
      Uri.parse('$baseUrl/api/ai/scrape-wishlist'),
      headers: {'Content-Type': 'application/json'},
      body: json.encode({
        'url': url ?? '',
        'imagePath': imagePath ?? '',
      }),
    );
    if (response.statusCode == 200) {
      return json.decode(response.body) as Map<String, dynamic>;
    }
    throw Exception(
      response.body.isNotEmpty
          ? response.body
          : 'Ürün çekilemedi (${response.statusCode})',
    );
  }

  static Future<Map<String, dynamic>> analyzeWardrobeGaps() async {
    final response = await http.post(
      Uri.parse('$baseUrl/api/ai/wardrobe-gaps'),
      headers: {'Content-Type': 'application/json'},
      body: '{}',
    );
    if (response.statusCode == 200) {
      return json.decode(response.body) as Map<String, dynamic>;
    }
    throw Exception(
      response.body.isNotEmpty
          ? response.body
          : 'Gardırop analizi başarısız (${response.statusCode})',
    );
  }

  static Future<Map<String, dynamic>> backfillMissingFields({
    int limit = 10,
    List<String> skipUids = const [],
  }) async {
    final response = await http.post(
      Uri.parse('$baseUrl/api/ai/backfill-missing'),
      headers: {'Content-Type': 'application/json'},
      body: json.encode({'limit': limit, 'skipUids': skipUids}),
    );
    if (response.statusCode == 200) {
      return json.decode(response.body) as Map<String, dynamic>;
    }
    throw Exception(
      response.body.isNotEmpty
          ? response.body
          : 'Toplu AI doldurma başarısız (${response.statusCode})',
    );
  }

  static Future<String> nameOutfit({
    required List<String> pieceUids,
    String? occasion,
    String? season,
  }) async {
    final response = await http.post(
      Uri.parse('$baseUrl/api/ai/name-outfit'),
      headers: {'Content-Type': 'application/json'},
      body: json.encode({
        'pieceUids': pieceUids,
        'occasion': occasion ?? '',
        'season': season ?? '',
      }),
    );
    if (response.statusCode == 200) {
      final data = json.decode(response.body) as Map<String, dynamic>;
      return (data['name'] as String?) ?? '';
    }
    throw Exception('Kombin adlandırılamadı (${response.statusCode})');
  }

  static Future<Map<String, dynamic>> voiceSession({
    required String utterance,
    required List<Map<String, String>> history,
    required Map<String, dynamic> currentState,
    required bool hijabiMode,
    Map<String, dynamic>? weather,
  }) async {
    final response = await http.post(
      Uri.parse('$baseUrl/api/ai/voice-session'),
      headers: {'Content-Type': 'application/json'},
      body: json.encode({
        'utterance': utterance,
        'history': history,
        'currentState': currentState,
        'hijabiMode': hijabiMode,
        'weather': weather,
      }),
    );
    if (response.statusCode == 200) {
      return json.decode(response.body) as Map<String, dynamic>;
    }
    throw Exception(
      response.body.isNotEmpty
          ? response.body
          : 'Sesli stilist hatası (${response.statusCode})',
    );
  }

  static Future<Map<String, dynamic>> getStyleDna() async {
    final response = await http.post(
      Uri.parse('$baseUrl/api/ai/style-dna'),
      headers: {'Content-Type': 'application/json'},
      body: '{}',
    );
    if (response.statusCode == 200) {
      return json.decode(response.body) as Map<String, dynamic>;
    }
    throw Exception(
      response.body.isNotEmpty
          ? response.body
          : 'Stil DNA hatası (${response.statusCode})',
    );
  }

  static Future<Map<String, dynamic>> auditWardrobe() async {
    final response = await http.post(
      Uri.parse('$baseUrl/api/ai/audit-wardrobe'),
      headers: {'Content-Type': 'application/json'},
      body: '{}',
    );
    if (response.statusCode == 200) {
      return json.decode(response.body) as Map<String, dynamic>;
    }
    throw Exception(
      response.body.isNotEmpty
          ? response.body
          : 'Denetim hatası (${response.statusCode})',
    );
  }

  static Future<Map<String, dynamic>> organizeFolders() async {
    final response = await http.post(
      Uri.parse('$baseUrl/api/ai/organize-folders'),
      headers: {'Content-Type': 'application/json'},
      body: '{}',
    );
    if (response.statusCode == 200) {
      return json.decode(response.body) as Map<String, dynamic>;
    }
    throw Exception(
      response.body.isNotEmpty
          ? response.body
          : 'Klasörleme hatası (${response.statusCode})',
    );
  }

  static Future<Map<String, dynamic>> evaluateWardrobeAddition({
    required Uint8List imageBytes,
    required String filename,
    required bool hijabiMode,
    double? price,
    String? note,
    String? season,
  }) async {
    final uri = Uri.parse('$baseUrl/api/ai/evaluate-addition');
    final request = http.MultipartRequest('POST', uri)
      ..fields['hijabiMode'] = hijabiMode.toString()
      ..files.add(
        http.MultipartFile.fromBytes('image', imageBytes, filename: filename),
      );
    if (price != null && price > 0) {
      request.fields['price'] = price.toStringAsFixed(2);
    }
    if (note != null && note.trim().isNotEmpty) {
      request.fields['note'] = note.trim();
    }
    if (season != null && season.trim().isNotEmpty) {
      request.fields['season'] = season.trim();
    }

    final streamed = await request.send().timeout(const Duration(seconds: 60));
    final response = await http.Response.fromStream(streamed);
    if (response.statusCode == 200) {
      return json.decode(response.body) as Map<String, dynamic>;
    }
    throw Exception(
      response.body.isNotEmpty
          ? response.body
          : 'Değerlendirme başarısız (${response.statusCode})',
    );
  }

  static Future<Uint8List> touchUpEphemeralImage({
    required Uint8List imageBytes,
    required String filename,
    String? category,
    String? subCategory,
    String? name,
  }) async {
    final uri = Uri.parse('$baseUrl/api/ai/evaluate-addition/touch-up');
    final request = http.MultipartRequest('POST', uri)
      ..files.add(
        http.MultipartFile.fromBytes('image', imageBytes, filename: filename),
      );
    if (category != null && category.trim().isNotEmpty) {
      request.fields['category'] = category.trim();
    }
    if (subCategory != null && subCategory.trim().isNotEmpty) {
      request.fields['subCategory'] = subCategory.trim();
    }
    if (name != null && name.trim().isNotEmpty) {
      request.fields['name'] = name.trim();
    }

    final streamed = await request.send().timeout(const Duration(seconds: 60));
    final response = await http.Response.fromStream(streamed);
    if (response.statusCode == 200) {
      final data = json.decode(response.body) as Map<String, dynamic>;
      final b64 = data['imageBase64'] as String? ?? '';
      return base64Decode(b64);
    }
    throw Exception(
      response.body.isNotEmpty
          ? response.body
          : 'Stüdyo fotoğrafı oluşturulamadı (${response.statusCode})',
    );
  }

  static Future<Uint8List> generateEphemeralMannequin({
    required Uint8List candidateBytes,
    required String candidateFilename,
    required String candidateName,
    required String candidateCategory,
    String? candidateColors,
    String? candidateFabric,
    required List<String> pieceUids,
    String? occasion,
    String? season,
  }) async {
    final uri = Uri.parse('$baseUrl/api/ai/evaluate-addition/mannequin');
    final request = http.MultipartRequest('POST', uri)
      ..fields['candidateName'] = candidateName
      ..fields['candidateCategory'] = candidateCategory
      ..fields['pieceUids'] = json.encode(pieceUids)
      ..files.add(
        http.MultipartFile.fromBytes(
          'image',
          candidateBytes,
          filename: candidateFilename,
        ),
      );
    if (candidateColors != null && candidateColors.trim().isNotEmpty) {
      request.fields['candidateColors'] = candidateColors.trim();
    }
    if (candidateFabric != null && candidateFabric.trim().isNotEmpty) {
      request.fields['candidateFabric'] = candidateFabric.trim();
    }
    if (occasion != null && occasion.trim().isNotEmpty) {
      request.fields['occasion'] = occasion.trim();
    }
    if (season != null && season.trim().isNotEmpty) {
      request.fields['season'] = season.trim();
    }

    final streamed = await request.send().timeout(const Duration(seconds: 75));
    final response = await http.Response.fromStream(streamed);
    if (response.statusCode == 200) {
      final data = json.decode(response.body) as Map<String, dynamic>;
      final b64 = data['imageBase64'] as String? ?? '';
      return base64Decode(b64);
    }
    throw Exception(
      response.body.isNotEmpty
          ? response.body
          : 'Manken fotoğrafı oluşturulamadı (${response.statusCode})',
    );
  }
}
