import 'dart:io';
import 'dart:convert';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';

import '../models/clothing_item.dart';
import '../models/outfit.dart';
import '../constants/colors.dart';
import 'database_service.dart';

/// Test verisi oluşturucu — tüm özellikleri test etmek için
/// sahte kıyafetler ve kombinler ekler.
class SeedService {
  static const _uuid = Uuid();
  static final _random = Random(42);
  static final _db = DatabaseService();

  // Pexels API key (.env dosyasından)
  static String get _pexelsApiKey => dotenv.env['PEXELS_API_KEY'] ?? '';

  /// Tüm seed verilerini yükle
  static Future<void> seed() async {
    final items = await _createClothingItems();
    final outfits = await _createOutfits(items);
    assert(outfits.isNotEmpty);
  }

  /// Pexels'ten gerçek fotoğraf indir
  static Future<String> _downloadImage(String query) async {
    final appDir = await getApplicationDocumentsDirectory();
    final clothesDir = Directory('${appDir.path}/clothes_images');
    if (!await clothesDir.exists()) {
      await clothesDir.create(recursive: true);
    }

    final fileName = '${_uuid.v4()}.jpg';
    final filePath = '${clothesDir.path}/$fileName';

    try {
      final uri = Uri.parse(
        'https://api.pexels.com/v1/search?query=${Uri.encodeComponent(query)}&per_page=5&orientation=square',
      );
      final response = await http.get(
        uri,
        headers: {'Authorization': _pexelsApiKey},
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        final photos = data['photos'] as List;
        if (photos.isNotEmpty) {
          // Rastgele bir fotoğraf seç (ilk 5'ten)
          final photo = photos[_random.nextInt(photos.length)];
          final imageUrl = photo['src']['medium'] as String;

          final imageResponse = await http.get(Uri.parse(imageUrl));
          if (imageResponse.statusCode == 200) {
            final file = File(filePath);
            await file.writeAsBytes(imageResponse.bodyBytes);
            return filePath;
          }
        }
      }
    } catch (_) {
      // İnternet yoksa veya hata olursa placeholder'a düş
    }

    // Fallback: renkli placeholder
    return _generatePlaceholderImage(Colors.grey, query);
  }

  /// Renkli placeholder görseller oluştur (fallback)
  static Future<String> _generatePlaceholderImage(
    Color color,
    String label,
  ) async {
    final appDir = await getApplicationDocumentsDirectory();
    final clothesDir = Directory('${appDir.path}/clothes_images');
    if (!await clothesDir.exists()) {
      await clothesDir.create(recursive: true);
    }

    final fileName = '${_uuid.v4()}.png';
    final filePath = '${clothesDir.path}/$fileName';

    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    final size = const Size(400, 400);

    final bgPaint = Paint()..color = color;
    canvas.drawRect(Rect.fromLTWH(0, 0, size.width, size.height), bgPaint);

    final patternPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.2)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;

    for (int i = 0; i < 8; i++) {
      canvas.drawCircle(
        Offset(size.width / 2, size.height / 2),
        30.0 + i * 20,
        patternPaint,
      );
    }

    final textPainter = TextPainter(
      text: TextSpan(
        text: label,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 24,
          fontWeight: FontWeight.bold,
        ),
      ),
      textDirection: TextDirection.ltr,
    );
    textPainter.layout(maxWidth: size.width - 40);
    textPainter.paint(
      canvas,
      Offset(
        (size.width - textPainter.width) / 2,
        (size.height - textPainter.height) / 2,
      ),
    );

    final picture = recorder.endRecording();
    final image = await picture.toImage(
      size.width.toInt(),
      size.height.toInt(),
    );
    final byteData = await image.toByteData(format: ui.ImageByteFormat.png);

    if (byteData != null) {
      final file = File(filePath);
      await file.writeAsBytes(byteData.buffer.asUint8List());
    }

    return filePath;
  }

  static Future<List<ClothingItem>> _createClothingItems() async {
    final items = <ClothingItem>[];

    final seedData = [
      // ─── Üst Giyim ───
      _SeedItem(
        'Siyah Kazak',
        'Üst Giyim',
        'Kazak',
        ['Siyah'],
        ['Düz'],
        'Zara',
        ['Kış'],
        ['Günlük'],
        249.90,
        "black knit sweater women",
      ),
      _SeedItem(
        'Beyaz Gömlek',
        'Üst Giyim',
        'Gömlek',
        ['Beyaz'],
        ['Düz'],
        'Mango',
        ['İlkbahar', 'Yaz', 'Sonbahar', 'Kış'],
        ['İş', 'Resmi'],
        399.90,
        "white button shirt women",
      ),
      _SeedItem(
        'Kırmızı Bluz',
        'Üst Giyim',
        'Bluz',
        ['Kırmızı'],
        ['Düz'],
        'H&M',
        ['İlkbahar', 'Yaz'],
        ['Randevu', 'Parti'],
        179.90,
        "red blouse women",
      ),
      _SeedItem(
        'Çizgili Tişört',
        'Üst Giyim',
        'Tişört',
        ['Beyaz', 'Lacivert'],
        ['Çizgili'],
        'Pull&Bear',
        ['Yaz'],
        ['Günlük'],
        129.90,
        "striped t-shirt navy white women",
      ),
      _SeedItem(
        'Haki Sweatshirt',
        'Üst Giyim',
        'Sweatshirt',
        ['Haki'],
        ['Düz'],
        null,
        ['Sonbahar', 'Kış'],
        ['Günlük'],
        199.90,
        "khaki green sweatshirt women",
      ),
      _SeedItem(
        'Pembe Crop Top',
        'Üst Giyim',
        'Crop Top',
        ['Pembe'],
        ['Düz'],
        'Bershka',
        ['Yaz'],
        ['Parti', 'Günlük'],
        89.90,
        "pink crop top women",
      ),
      _SeedItem(
        'Lacivert Hırka',
        'Üst Giyim',
        'Hırka',
        ['Lacivert'],
        ['Düz'],
        'Massimo Dutti',
        ['Sonbahar', 'Kış'],
        ['İş'],
        599.90,
        "navy blue cardigan women",
      ),
      _SeedItem(
        'Çiçekli Bluz',
        'Üst Giyim',
        'Bluz',
        ['Çok Renkli'],
        ['Çiçekli'],
        'Koton',
        ['İlkbahar', 'Yaz'],
        ['Günlük'],
        159.90,
        "floral blouse women colorful",
      ),

      // ─── Alt Giyim ───
      _SeedItem(
        'Mavi Jean',
        'Alt Giyim',
        'Jean',
        ['Mavi'],
        ['Düz'],
        'Levi\'s',
        ['İlkbahar', 'Yaz', 'Sonbahar', 'Kış'],
        ['Günlük'],
        699.90,
        "blue jeans women denim",
      ),
      _SeedItem(
        'Siyah Pantolon',
        'Alt Giyim',
        'Pantolon',
        ['Siyah'],
        ['Düz'],
        'Zara',
        ['İlkbahar', 'Yaz', 'Sonbahar', 'Kış'],
        ['İş', 'Resmi'],
        449.90,
        "black dress pants women",
      ),
      _SeedItem(
        'Bej Etek',
        'Alt Giyim',
        'Etek',
        ['Bej'],
        ['Düz'],
        'Mango',
        ['İlkbahar', 'Yaz'],
        ['Günlük'],
        299.90,
        "beige midi skirt women",
      ),
      _SeedItem(
        'Siyah Tayt',
        'Alt Giyim',
        'Tayt',
        ['Siyah'],
        ['Düz'],
        'Nike',
        ['İlkbahar', 'Yaz', 'Sonbahar', 'Kış'],
        ['Spor'],
        349.90,
        "black leggings women",
      ),
      _SeedItem(
        'Beyaz Pantolon',
        'Alt Giyim',
        'Pantolon',
        ['Beyaz'],
        ['Düz'],
        'Massimo Dutti',
        ['Yaz'],
        ['Resmi', 'Randevu'],
        549.90,
        "white wide leg pants women",
      ),
      _SeedItem(
        'Kahverengi Etek',
        'Alt Giyim',
        'Etek',
        ['Kahverengi'],
        ['Kareli'],
        'Koton',
        ['Sonbahar'],
        ['İş'],
        259.90,
        "brown plaid skirt women",
      ),

      // ─── Elbise ───
      _SeedItem(
        'Siyah Mini Elbise',
        'Elbise',
        'Mini Elbise',
        ['Siyah'],
        ['Düz'],
        'Zara',
        ['İlkbahar', 'Yaz', 'Sonbahar', 'Kış'],
        ['Parti'],
        599.90,
        "little black dress women",
      ),
      _SeedItem(
        'Çiçekli Midi Elbise',
        'Elbise',
        'Midi Elbise',
        ['Çok Renkli'],
        ['Çiçekli'],
        'H&M',
        ['Yaz', 'İlkbahar'],
        ['Günlük', 'Tatil'],
        449.90,
        "floral midi dress women summer",
      ),
      _SeedItem(
        'Kırmızı Maxi Elbise',
        'Elbise',
        'Maxi Elbise',
        ['Kırmızı'],
        ['Düz'],
        'Mango',
        ['Yaz'],
        ['Resmi', 'Parti'],
        899.90,
        "red maxi dress women elegant",
      ),

      // ─── Dış Giyim ───
      _SeedItem(
        'Siyah Deri Ceket',
        'Dış Giyim',
        'Ceket',
        ['Siyah'],
        ['Düz'],
        'Zara',
        ['Sonbahar', 'İlkbahar'],
        ['Günlük', 'Parti'],
        1299.90,
        "black leather jacket women",
      ),
      _SeedItem(
        'Bej Trençkot',
        'Dış Giyim',
        'Trençkot',
        ['Bej'],
        ['Düz'],
        'Burberry',
        ['İlkbahar', 'Sonbahar'],
        ['İş'],
        2499.90,
        "beige trench coat women",
      ),
      _SeedItem(
        'Puffer Mont',
        'Dış Giyim',
        'Mont',
        ['Siyah'],
        ['Düz'],
        'The North Face',
        ['Kış'],
        ['Günlük'],
        1899.90,
        "black puffer jacket women winter",
      ),

      // ─── Ayakkabı ───
      _SeedItem(
        'Beyaz Spor Ayakkabı',
        'Ayakkabı',
        'Spor Ayakkabı',
        ['Beyaz'],
        ['Düz'],
        'Nike',
        ['İlkbahar', 'Yaz', 'Sonbahar', 'Kış'],
        ['Günlük', 'Spor'],
        1199.90,
        "white sneakers women",
      ),
      _SeedItem(
        'Siyah Topuklu',
        'Ayakkabı',
        'Topuklu',
        ['Siyah'],
        ['Düz'],
        'Aldo',
        ['İlkbahar', 'Yaz', 'Sonbahar', 'Kış'],
        ['Resmi', 'Parti'],
        899.90,
        "black high heels women",
      ),
      _SeedItem(
        'Kahverengi Bot',
        'Ayakkabı',
        'Bot',
        ['Kahverengi'],
        ['Düz'],
        'Timberland',
        ['Kış', 'Sonbahar'],
        ['Günlük'],
        1599.90,
        "brown ankle boots women",
      ),
      _SeedItem(
        'Bej Sandalet',
        'Ayakkabı',
        'Sandalet',
        ['Bej'],
        ['Düz'],
        'Aldo',
        ['Yaz'],
        ['Günlük', 'Tatil'],
        499.90,
        "beige strappy sandals women",
      ),
      _SeedItem(
        'Siyah Düz Ayakkabı',
        'Ayakkabı',
        'Düz Ayakkabı',
        ['Siyah'],
        ['Düz'],
        'Hotiç',
        ['İlkbahar', 'Yaz', 'Sonbahar', 'Kış'],
        ['İş'],
        699.90,
        "black flat shoes women",
      ),

      // ─── Çanta ───
      _SeedItem(
        'Siyah El Çantası',
        'Çanta',
        'El Çantası',
        ['Siyah'],
        ['Düz'],
        'Michael Kors',
        ['İlkbahar', 'Yaz', 'Sonbahar', 'Kış'],
        ['İş'],
        2999.90,
        "black leather handbag women",
      ),
      _SeedItem(
        'Bej Omuz Çantası',
        'Çanta',
        'Omuz Çantası',
        ['Bej'],
        ['Düz'],
        'Coach',
        ['İlkbahar', 'Yaz', 'Sonbahar', 'Kış'],
        ['Günlük'],
        1899.90,
        "beige shoulder bag women",
      ),
      _SeedItem(
        'Kırmızı Clutch',
        'Çanta',
        'Clutch',
        ['Kırmızı'],
        ['Düz'],
        'Zara',
        ['İlkbahar', 'Yaz', 'Sonbahar', 'Kış'],
        ['Parti'],
        399.90,
        "red clutch bag women",
      ),

      // ─── Aksesuar ───
      _SeedItem(
        'Altın Kolye',
        'Aksesuar',
        'Kolye',
        ['Altın'],
        ['Düz'],
        'Atasay',
        ['İlkbahar', 'Yaz', 'Sonbahar', 'Kış'],
        ['Resmi', 'Parti'],
        1499.90,
        "gold necklace women jewelry",
      ),
      _SeedItem(
        'Gümüş Küpe',
        'Aksesuar',
        'Küpe',
        ['Gümüş'],
        ['Düz'],
        'Pandora',
        ['İlkbahar', 'Yaz', 'Sonbahar', 'Kış'],
        ['Günlük'],
        799.90,
        "silver earrings women",
      ),
      _SeedItem(
        'Siyah Kemer',
        'Aksesuar',
        'Kemer',
        ['Siyah'],
        ['Düz'],
        'Gucci',
        ['İlkbahar', 'Yaz', 'Sonbahar', 'Kış'],
        ['İş'],
        1299.90,
        "black leather belt women",
      ),

      // ─── Spor Giyim ───
      _SeedItem(
        'Siyah Spor Tayt',
        'Spor Giyim',
        'Spor Tayt',
        ['Siyah'],
        ['Düz'],
        'Nike',
        ['İlkbahar', 'Yaz', 'Sonbahar', 'Kış'],
        ['Spor'],
        449.90,
        "black sports leggings women",
      ),
      _SeedItem(
        'Gri Spor Tişört',
        'Spor Giyim',
        'Spor Tişört',
        ['Gri'],
        ['Düz'],
        'Adidas',
        ['İlkbahar', 'Yaz', 'Sonbahar', 'Kış'],
        ['Spor'],
        249.90,
        "grey athletic t-shirt women",
      ),

      // ─── Elbise (ek) ───
      _SeedItem(
        'Beyaz Yazlık Elbise',
        'Elbise',
        'Midi Elbise',
        ['Beyaz'],
        ['Düz'],
        'Zara',
        ['Yaz'],
        ['Günlük', 'Tatil'],
        399.90,
        "white summer dress women",
      ),
      _SeedItem(
        'Siyah Kadife Elbise',
        'Elbise',
        'Mini Elbise',
        ['Siyah'],
        ['Düz'],
        'Mango',
        ['Kış', 'Sonbahar'],
        ['Parti', 'Resmi'],
        699.90,
        "black velvet dress women",
      ),
      _SeedItem(
        'Yeşil Saten Elbise',
        'Elbise',
        'Midi Elbise',
        ['Yeşil'],
        ['Düz'],
        'H&M',
        ['İlkbahar'],
        ['Randevu', 'Parti'],
        549.90,
        "green satin dress women",
      ),

      // ─── Dış Giyim (ek) ───
      _SeedItem(
        'Denim Ceket',
        'Dış Giyim',
        'Ceket',
        ['Mavi'],
        ['Düz'],
        'Levi\'s',
        ['İlkbahar', 'Yaz'],
        ['Günlük'],
        899.90,
        "denim jacket women",
      ),
      _SeedItem(
        'Kırmızı Yün Kaban',
        'Dış Giyim',
        'Kaban',
        ['Kırmızı'],
        ['Düz'],
        'Zara',
        ['Kış'],
        ['İş', 'Resmi'],
        1799.90,
        "red wool coat women",
      ),
      _SeedItem(
        'Haki Yağmurluk',
        'Dış Giyim',
        'Yağmurluk',
        ['Haki'],
        ['Düz'],
        null,
        ['İlkbahar', 'Sonbahar'],
        ['Günlük'],
        599.90,
        "khaki rain jacket women",
      ),

      // ─── Ayakkabı (ek) ───
      _SeedItem(
        'Kırmızı Topuklu',
        'Ayakkabı',
        'Topuklu',
        ['Kırmızı'],
        ['Düz'],
        'Aldo',
        ['İlkbahar', 'Yaz', 'Sonbahar', 'Kış'],
        ['Parti', 'Randevu'],
        799.90,
        "red high heels women",
      ),
      _SeedItem(
        'Beyaz Platform Spor',
        'Ayakkabı',
        'Spor Ayakkabı',
        ['Beyaz'],
        ['Düz'],
        'Adidas',
        ['İlkbahar', 'Yaz'],
        ['Günlük'],
        1399.90,
        "white platform sneakers women",
      ),

      // ─── Çanta (ek) ───
      _SeedItem(
        'Siyah Sırt Çantası',
        'Çanta',
        'Sırt Çantası',
        ['Siyah'],
        ['Düz'],
        'Kanken',
        ['İlkbahar', 'Yaz', 'Sonbahar', 'Kış'],
        ['Günlük', 'Spor'],
        699.90,
        "black backpack women",
      ),
      _SeedItem(
        'Beyaz Hasır Çanta',
        'Çanta',
        'Omuz Çantası',
        ['Beyaz', 'Bej'],
        ['Düz'],
        null,
        ['Yaz'],
        ['Günlük', 'Tatil'],
        349.90,
        "white straw bag women summer",
      ),
      _SeedItem(
        'Bordo El Çantası',
        'Çanta',
        'El Çantası',
        ['Bordo'],
        ['Düz'],
        'Coach',
        ['Sonbahar', 'Kış'],
        ['İş', 'Resmi'],
        2199.90,
        "burgundy handbag women",
      ),

      // ─── Aksesuar (ek) ───
      _SeedItem(
        'İnci Kolye',
        'Aksesuar',
        'Kolye',
        ['Beyaz'],
        ['Düz'],
        null,
        ['İlkbahar', 'Yaz', 'Sonbahar', 'Kış'],
        ['Resmi', 'Randevu'],
        599.90,
        "pearl necklace women",
      ),
      _SeedItem(
        'Altın Bileklik',
        'Aksesuar',
        'Bileklik',
        ['Altın'],
        ['Düz'],
        'Atasay',
        ['İlkbahar', 'Yaz', 'Sonbahar', 'Kış'],
        ['Günlük', 'Parti'],
        899.90,
        "gold bracelet women",
      ),
      _SeedItem(
        'Siyah Güneş Gözlüğü',
        'Aksesuar',
        'Gözlük',
        ['Siyah'],
        ['Düz'],
        'Ray-Ban',
        ['İlkbahar', 'Yaz'],
        ['Günlük', 'Tatil'],
        1299.90,
        "black sunglasses women",
      ),
      _SeedItem(
        'Kahverengi Deri Kemer',
        'Aksesuar',
        'Kemer',
        ['Kahverengi'],
        ['Düz'],
        null,
        ['İlkbahar', 'Yaz', 'Sonbahar', 'Kış'],
        ['Günlük', 'İş'],
        399.90,
        "brown leather belt women",
      ),

      // ─── Spor Giyim (ek) ───
      _SeedItem(
        'Pembe Spor Sütyeni',
        'Spor Giyim',
        'Spor Sütyeni',
        ['Pembe'],
        ['Düz'],
        'Nike',
        ['İlkbahar', 'Yaz', 'Sonbahar', 'Kış'],
        ['Spor'],
        349.90,
        "pink sports bra women",
      ),
      _SeedItem(
        'Lacivert Spor Tayt',
        'Spor Giyim',
        'Spor Tayt',
        ['Lacivert'],
        ['Düz'],
        'Adidas',
        ['İlkbahar', 'Yaz', 'Sonbahar', 'Kış'],
        ['Spor'],
        499.90,
        "navy blue sports leggings women",
      ),
      _SeedItem(
        'Beyaz Spor Tişört',
        'Spor Giyim',
        'Spor Tişört',
        ['Beyaz'],
        ['Düz'],
        'Under Armour',
        ['İlkbahar', 'Yaz', 'Sonbahar', 'Kış'],
        ['Spor'],
        299.90,
        "white athletic shirt women",
      ),

      // ─── Üst Giyim (ek — yaz/ilkbahar) ───
      _SeedItem(
        'Beyaz Keten Gömlek',
        'Üst Giyim',
        'Gömlek',
        ['Beyaz'],
        ['Düz'],
        'Massimo Dutti',
        ['Yaz'],
        ['Günlük', 'Tatil'],
        449.90,
        "white linen shirt women",
      ),
      _SeedItem(
        'Turuncu Tişört',
        'Üst Giyim',
        'Tişört',
        ['Turuncu'],
        ['Düz'],
        null,
        ['Yaz'],
        ['Günlük'],
        99.90,
        "orange t-shirt women",
      ),
      _SeedItem(
        'Bordo Boğazlı Kazak',
        'Üst Giyim',
        'Kazak',
        ['Bordo'],
        ['Düz'],
        'Zara',
        ['Kış'],
        ['İş', 'Günlük'],
        349.90,
        "burgundy turtleneck sweater women",
      ),

      // ─── Alt Giyim (ek) ───
      _SeedItem(
        'Beyaz Keten Şort',
        'Alt Giyim',
        'Şort',
        ['Beyaz'],
        ['Düz'],
        'H&M',
        ['Yaz'],
        ['Günlük', 'Tatil'],
        179.90,
        "white linen shorts women",
      ),
      _SeedItem(
        'Siyah Deri Etek',
        'Alt Giyim',
        'Etek',
        ['Siyah'],
        ['Düz'],
        'Zara',
        ['Sonbahar', 'Kış'],
        ['Parti', 'Randevu'],
        449.90,
        "black leather skirt women",
      ),

      // ─── Eşarp (20 adet) ───
      _SeedItem(
        'Siyah İpek Eşarp',
        'Eşarp',
        'İpek Eşarp',
        ['Siyah'],
        ['Düz'],
        'Aker',
        ['İlkbahar', 'Yaz', 'Sonbahar', 'Kış'],
        ['İş', 'Resmi', 'Günlük'],
        299.90,
        "black silk hijab scarf",
      ),
      _SeedItem(
        'Beyaz Şifon Eşarp',
        'Eşarp',
        'Şifon',
        ['Beyaz'],
        ['Düz'],
        'Armine',
        ['Yaz', 'İlkbahar'],
        ['Günlük', 'Resmi'],
        189.90,
        "white chiffon hijab scarf",
      ),
      _SeedItem(
        'Lacivert Pamuk Eşarp',
        'Eşarp',
        'Pamuk Eşarp',
        ['Lacivert'],
        ['Düz'],
        'Aker',
        ['Sonbahar', 'Kış'],
        ['İş', 'Günlük'],
        159.90,
        "navy blue cotton hijab",
      ),
      _SeedItem(
        'Bordo İpek Eşarp',
        'Eşarp',
        'İpek Eşarp',
        ['Bordo'],
        ['Düz'],
        'Vakko',
        ['Sonbahar', 'Kış'],
        ['Resmi', 'İş'],
        449.90,
        "burgundy silk hijab scarf",
      ),
      _SeedItem(
        'Pembe Şifon Eşarp',
        'Eşarp',
        'Şifon',
        ['Pembe'],
        ['Düz'],
        'Armine',
        ['İlkbahar', 'Yaz'],
        ['Günlük', 'Randevu'],
        169.90,
        "pink chiffon hijab scarf",
      ),
      _SeedItem(
        'Yeşil Pamuk Eşarp',
        'Eşarp',
        'Pamuk Eşarp',
        ['Yeşil'],
        ['Düz'],
        null,
        ['İlkbahar', 'Yaz'],
        ['Günlük'],
        129.90,
        "green cotton hijab scarf",
      ),
      _SeedItem(
        'Mor İpek Eşarp',
        'Eşarp',
        'İpek Eşarp',
        ['Mor'],
        ['Düz'],
        'Aker',
        ['İlkbahar', 'Sonbahar'],
        ['Parti', 'Resmi'],
        349.90,
        "purple silk hijab scarf",
      ),
      _SeedItem(
        'Gri Kaşmir Şal',
        'Eşarp',
        'Şal',
        ['Gri'],
        ['Düz'],
        'Vakko',
        ['Sonbahar', 'Kış'],
        ['İş', 'Günlük'],
        599.90,
        "grey cashmere shawl",
      ),
      _SeedItem(
        'Bej Pamuk Eşarp',
        'Eşarp',
        'Pamuk Eşarp',
        ['Bej'],
        ['Düz'],
        'Armine',
        ['İlkbahar', 'Yaz', 'Sonbahar', 'Kış'],
        ['Günlük', 'İş'],
        149.90,
        "beige cotton hijab scarf",
      ),
      _SeedItem(
        'Turuncu Şifon Eşarp',
        'Eşarp',
        'Şifon',
        ['Turuncu'],
        ['Düz'],
        null,
        ['Yaz', 'Sonbahar'],
        ['Günlük', 'Tatil'],
        139.90,
        "orange chiffon hijab scarf",
      ),
      _SeedItem(
        'Mavi İpek Eşarp',
        'Eşarp',
        'İpek Eşarp',
        ['Mavi'],
        ['Düz'],
        'Aker',
        ['İlkbahar', 'Yaz'],
        ['Günlük', 'İş'],
        279.90,
        "blue silk hijab scarf",
      ),
      _SeedItem(
        'Kırmızı Pamuk Eşarp',
        'Eşarp',
        'Pamuk Eşarp',
        ['Kırmızı'],
        ['Düz'],
        'Armine',
        ['Sonbahar', 'Kış'],
        ['Günlük', 'Parti'],
        159.90,
        "red cotton hijab scarf",
      ),
      _SeedItem(
        'Kahverengi Şal',
        'Eşarp',
        'Şal',
        ['Kahverengi'],
        ['Düz'],
        null,
        ['Sonbahar', 'Kış'],
        ['Günlük'],
        199.90,
        "brown wool shawl",
      ),
      _SeedItem(
        'Çiçekli İpek Eşarp',
        'Eşarp',
        'İpek Eşarp',
        ['Çok Renkli'],
        ['Çiçekli'],
        'Aker',
        ['İlkbahar', 'Yaz'],
        ['Günlük', 'Randevu'],
        389.90,
        "floral silk scarf colorful",
      ),
      _SeedItem(
        'Sarı Şifon Eşarp',
        'Eşarp',
        'Şifon',
        ['Sarı'],
        ['Düz'],
        'Armine',
        ['Yaz'],
        ['Günlük', 'Tatil'],
        149.90,
        "yellow chiffon hijab scarf",
      ),
      _SeedItem(
        'Haki Pamuk Eşarp',
        'Eşarp',
        'Pamuk Eşarp',
        ['Haki'],
        ['Düz'],
        null,
        ['Sonbahar', 'İlkbahar'],
        ['Günlük'],
        119.90,
        "khaki cotton hijab scarf",
      ),
      _SeedItem(
        'Altın İpek Eşarp',
        'Eşarp',
        'İpek Eşarp',
        ['Altın'],
        ['Düz'],
        'Vakko',
        ['İlkbahar', 'Yaz', 'Sonbahar', 'Kış'],
        ['Resmi', 'Parti'],
        499.90,
        "gold silk hijab scarf",
      ),
      _SeedItem(
        'Geometrik Eşarp',
        'Eşarp',
        'İpek Eşarp',
        ['Lacivert', 'Beyaz'],
        ['Geometrik'],
        'Aker',
        ['İlkbahar', 'Sonbahar'],
        ['İş'],
        329.90,
        "geometric pattern scarf navy",
      ),
      _SeedItem(
        'Puantiyeli Eşarp',
        'Eşarp',
        'Şifon',
        ['Siyah', 'Beyaz'],
        ['Puantiyeli'],
        'Armine',
        ['İlkbahar', 'Yaz', 'Sonbahar', 'Kış'],
        ['Günlük', 'İş'],
        179.90,
        "polka dot scarf black white",
      ),
      _SeedItem(
        'Gümüş Şal',
        'Eşarp',
        'Şal',
        ['Gümüş'],
        ['Düz'],
        'Vakko',
        ['Sonbahar', 'Kış'],
        ['Resmi', 'Parti'],
        549.90,
        "silver grey shawl wrap",
      ),
    ];

    for (final data in seedData) {
      final imagePath = await _downloadImage(data.searchQuery);
      final now = DateTime.now().subtract(Duration(days: _random.nextInt(180)));

      final item = ClothingItem(
        uid: _uuid.v4(),
        name: data.name,
        imagePath: imagePath,
        category: data.category,
        subCategory: data.subCategory,
        colors: data.colors.map((name) {
          final c = ClothingColors.all[name];
          final hex = c != null
              ? c.toARGB32().toRadixString(16).padLeft(8, '0').substring(2)
              : '808080';
          return ClothingColor(name: name, hex: hex);
        }).toList(),
        patterns: data.patterns,
        brand: data.brand,
        seasons: data.seasons,
        occasions: data.occasions,
        price: data.price,
        purchaseDate: now.subtract(Duration(days: _random.nextInt(60))),
        isFavorite: _random.nextDouble() > 0.7,
        isArchived: false,
        timesWorn: _random.nextInt(20),
        createdAt: now,
        updatedAt: now.subtract(Duration(days: _random.nextInt(30))),
      );

      await _db.saveClothingItem(item);
      items.add(item);
    }

    // Arşivlenmiş bir parça ekle
    final archivedImage = await _downloadImage('old worn sweater');
    final archivedItem = ClothingItem(
      uid: _uuid.v4(),
      name: 'Eski Yırtık Kazak',
      imagePath: archivedImage,
      category: 'Üst Giyim',
      subCategory: 'Kazak',
      colors: [ClothingColor(name: 'Gri', hex: '9E9E9E')],
      patterns: ['Düz'],
      seasons: ['Kış'],
      occasions: ['Ev'],
      notes: 'Yırtıldı, bağışlanacak',
      isArchived: true,
      timesWorn: 45,
      createdAt: DateTime.now().subtract(const Duration(days: 365)),
      updatedAt: DateTime.now().subtract(const Duration(days: 30)),
    );
    await _db.saveClothingItem(archivedItem);
    items.add(archivedItem);

    return items;
  }

  static Future<List<Outfit>> _createOutfits(List<ClothingItem> items) async {
    final outfits = <Outfit>[];

    ClothingItem? find(String name) {
      try {
        return items.firstWhere((i) => i.name == name);
      } catch (_) {
        return null;
      }
    }

    final outfitData = [
      _SeedOutfit(
        'Ofis Klasik',
        [
          'Beyaz Gömlek',
          'Siyah Pantolon',
          'Siyah Düz Ayakkabı',
          'Siyah El Çantası',
        ],
        'İş',
        'Tüm Mevsimler',
        4,
        12,
      ),
      _SeedOutfit(
        'Günlük Rahat',
        ['Çizgili Tişört', 'Mavi Jean', 'Beyaz Spor Ayakkabı'],
        'Günlük',
        'İlkbahar',
        5,
        18,
      ),
      _SeedOutfit(
        'Parti Gecesi',
        ['Siyah Mini Elbise', 'Siyah Topuklu', 'Kırmızı Clutch', 'Altın Kolye'],
        'Parti',
        'Tüm Mevsimler',
        5,
        4,
      ),
      _SeedOutfit(
        'Sonbahar Yürüyüşü',
        ['Haki Sweatshirt', 'Mavi Jean', 'Kahverengi Bot', 'Bej Omuz Çantası'],
        'Günlük',
        'Sonbahar',
        4,
        8,
      ),
      _SeedOutfit(
        'Romantik Akşam',
        ['Kırmızı Bluz', 'Beyaz Pantolon', 'Bej Sandalet', 'Altın Kolye'],
        'Randevu',
        'Yaz',
        5,
        3,
      ),
      _SeedOutfit(
        'Spor Sabahı',
        ['Gri Spor Tişört', 'Siyah Spor Tayt', 'Beyaz Spor Ayakkabı'],
        'Spor',
        'Tüm Mevsimler',
        3,
        22,
      ),
      _SeedOutfit(
        'İş Toplantısı',
        [
          'Lacivert Hırka',
          'Beyaz Gömlek',
          'Siyah Pantolon',
          'Siyah Düz Ayakkabı',
          'Siyah Kemer',
        ],
        'İş',
        'Kış',
        4,
        6,
      ),
      _SeedOutfit(
        'Yaz Gezisi',
        [
          'Çiçekli Midi Elbise',
          'Bej Sandalet',
          'Bej Omuz Çantası',
          'Gümüş Küpe',
        ],
        'Günlük',
        'Yaz',
        5,
        5,
      ),
      _SeedOutfit(
        'Kış Kombini',
        ['Siyah Kazak', 'Siyah Pantolon', 'Puffer Mont', 'Kahverengi Bot'],
        'Günlük',
        'Kış',
        4,
        10,
      ),
      _SeedOutfit(
        'Şık Brunch',
        ['Pembe Crop Top', 'Bej Etek', 'Bej Sandalet', 'Gümüş Küpe'],
        'Günlük',
        'Yaz',
        3,
        2,
      ),
      _SeedOutfit(
        'Deri Ceket Kombini',
        ['Çizgili Tişört', 'Siyah Deri Ceket', 'Mavi Jean', 'Kahverengi Bot'],
        'Günlük',
        'Sonbahar',
        5,
        7,
      ),
      _SeedOutfit(
        'Trençkot Şıklığı',
        [
          'Beyaz Gömlek',
          'Bej Trençkot',
          'Siyah Pantolon',
          'Siyah Düz Ayakkabı',
        ],
        'İş',
        'İlkbahar',
        4,
        4,
      ),
    ];

    for (final data in outfitData) {
      final uids = <String>[];
      for (final itemName in data.itemNames) {
        final item = find(itemName);
        if (item != null) {
          uids.add(item.uid);
        }
      }

      if (uids.length >= 2) {
        final now = DateTime.now().subtract(
          Duration(days: _random.nextInt(90)),
        );
        final outfit = Outfit(
          uid: _uuid.v4(),
          name: data.name,
          clothingItemUids: uids,
          occasion: data.occasion,
          season: data.season,
          rating: data.rating,
          isFavorite: data.rating >= 5,
          timesWorn: data.timesWorn,
          createdAt: now,
          updatedAt: now,
        );

        await _db.saveOutfit(outfit);
        outfits.add(outfit);
      }
    }

    return outfits;
  }
}

class _SeedItem {
  final String name;
  final String category;
  final String? subCategory;
  final List<String> colors;
  final List<String> patterns;
  final String? brand;
  final List<String> seasons;
  final List<String> occasions;
  final double? price;
  final String searchQuery; // Pexels arama sorgusu

  const _SeedItem(
    this.name,
    this.category,
    this.subCategory,
    this.colors,
    this.patterns,
    this.brand,
    this.seasons,
    this.occasions,
    this.price,
    this.searchQuery,
  );
}

class _SeedOutfit {
  final String name;
  final List<String> itemNames;
  final String? occasion;
  final String? season;
  final int rating;
  final int timesWorn;

  const _SeedOutfit(
    this.name,
    this.itemNames,
    this.occasion,
    this.season,
    this.rating,
    this.timesWorn,
  );
}
