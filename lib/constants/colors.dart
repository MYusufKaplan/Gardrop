import 'package:flutter/material.dart';

/// Kıyafet renk seçenekleri (Türkçe)
class ClothingColors {
  static const Map<String, Color> all = {
    'Siyah': Color(0xFF000000),
    'Beyaz': Color(0xFFFFFFFF),
    'Gri': Color(0xFF9E9E9E),
    'Kırmızı': Color(0xFFE53935),
    'Pembe': Color(0xFFEC407A),
    'Turuncu': Color(0xFFFF9800),
    'Sarı': Color(0xFFFFEB3B),
    'Yeşil': Color(0xFF4CAF50),
    'Mavi': Color(0xFF2196F3),
    'Lacivert': Color(0xFF1A237E),
    'Mor': Color(0xFF9C27B0),
    'Kahverengi': Color(0xFF795548),
    'Bej': Color(0xFFF5F5DC),
    'Bordo': Color(0xFF800020),
    'Haki': Color(0xFFC3B091),
    'Altın': Color(0xFFFFD700),
    'Gümüş': Color(0xFFC0C0C0),
    'Çok Renkli': Color(0xFF00BCD4),
  };

  static List<String> get names => all.keys.toList();
}
