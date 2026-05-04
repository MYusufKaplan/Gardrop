import 'dart:io';

import 'package:flutter/material.dart';

import '../models/clothing_item.dart';

/// Kombin kolaj/mood board görünümü.
///
/// Parçaları kategori hiyerarşisine göre düzenler:
/// - Ana parçalar (üst+alt veya elbise) büyük alan kaplar
/// - Ayakkabı, çanta, aksesuar küçük thumbnail olarak alt/yan kısımda
class OutfitCollage extends StatelessWidget {
  final List<ClothingItem> items;
  final double height;

  const OutfitCollage({super.key, required this.items, this.height = 300});

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) {
      return SizedBox(
        height: height,
        child: const Center(child: Icon(Icons.style, size: 48)),
      );
    }

    // Parçaları kategoriye göre ayır
    final mainPieces = <ClothingItem>[]; // Üst, alt, elbise
    final layers = <ClothingItem>[]; // Dış giyim
    final smallPieces = <ClothingItem>[]; // Ayakkabı, çanta, aksesuar, eşarp

    for (final item in items) {
      switch (item.category) {
        case 'Üst Giyim':
        case 'Alt Giyim':
        case 'Elbise':
          mainPieces.add(item);
          break;
        case 'Dış Giyim':
          layers.add(item);
          break;
        default:
          smallPieces.add(item);
      }
    }

    return SizedBox(
      height: height,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: _buildLayout(mainPieces, layers, smallPieces),
      ),
    );
  }

  Widget _buildLayout(
    List<ClothingItem> mainPieces,
    List<ClothingItem> layers,
    List<ClothingItem> smallPieces,
  ) {
    // Tüm büyük parçalar (ana + katman)
    final bigPieces = [...mainPieces, ...layers];

    if (bigPieces.isEmpty && smallPieces.isEmpty) {
      return const SizedBox.shrink();
    }

    // Küçük parça yoksa: sadece büyük parçaları göster
    if (smallPieces.isEmpty) {
      return _buildBigGrid(bigPieces);
    }

    // Büyük parça yoksa: sadece küçük parçaları göster
    if (bigPieces.isEmpty) {
      return _buildSmallRow(smallPieces);
    }

    // Her ikisi de var: büyük parçalar üstte, küçükler altta
    return Column(
      children: [
        Expanded(flex: 3, child: _buildBigGrid(bigPieces)),
        const SizedBox(height: 2),
        SizedBox(height: 70, child: _buildSmallRow(smallPieces)),
      ],
    );
  }

  /// Ana parçaları grid olarak düzenle
  Widget _buildBigGrid(List<ClothingItem> pieces) {
    if (pieces.length == 1) {
      return _imageWidget(pieces[0]);
    }

    if (pieces.length == 2) {
      return Row(
        children: [
          Expanded(child: _imageWidget(pieces[0])),
          const SizedBox(width: 2),
          Expanded(child: _imageWidget(pieces[1])),
        ],
      );
    }

    if (pieces.length == 3) {
      return Row(
        children: [
          Expanded(flex: 3, child: _imageWidget(pieces[0])),
          const SizedBox(width: 2),
          Expanded(
            flex: 2,
            child: Column(
              children: [
                Expanded(child: _imageWidget(pieces[1])),
                const SizedBox(height: 2),
                Expanded(child: _imageWidget(pieces[2])),
              ],
            ),
          ),
        ],
      );
    }

    // 4+ parça: 2x2 grid
    return Column(
      children: [
        Expanded(
          child: Row(
            children: [
              Expanded(child: _imageWidget(pieces[0])),
              const SizedBox(width: 2),
              Expanded(child: _imageWidget(pieces[1])),
            ],
          ),
        ),
        const SizedBox(height: 2),
        Expanded(
          child: Row(
            children: [
              Expanded(child: _imageWidget(pieces[2])),
              if (pieces.length > 3) ...[
                const SizedBox(width: 2),
                Expanded(child: _imageWidget(pieces[3])),
              ],
            ],
          ),
        ),
      ],
    );
  }

  /// Küçük parçaları yatay sıra olarak göster
  Widget _buildSmallRow(List<ClothingItem> pieces) {
    return Row(
      children: pieces.map((item) {
        return Expanded(
          child: Padding(
            padding: const EdgeInsets.only(right: 2),
            child: _imageWidget(item, showLabel: true),
          ),
        );
      }).toList(),
    );
  }

  Widget _imageWidget(ClothingItem item, {bool showLabel = false}) {
    return Stack(
      fit: StackFit.expand,
      children: [
        Image.file(
          File(item.imagePath),
          fit: BoxFit.cover,
          errorBuilder: (_, e, s) => Container(
            color: Colors.grey.shade200,
            child: const Center(child: Icon(Icons.broken_image)),
          ),
        ),
        if (showLabel)
          Positioned(
            bottom: 0,
            left: 0,
            right: 0,
            child: Container(
              color: Colors.black54,
              padding: const EdgeInsets.symmetric(vertical: 2, horizontal: 4),
              child: Text(
                item.name,
                style: const TextStyle(color: Colors.white, fontSize: 9),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
              ),
            ),
          ),
      ],
    );
  }
}
