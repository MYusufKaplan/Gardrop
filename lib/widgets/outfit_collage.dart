import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../models/clothing_item.dart';
import 'server_image.dart';

enum OutfitCollageLayout { headToToe, grid }

/// Kombin kolaj/mood board görünümü.
///
/// Varsayılan [OutfitCollageLayout.headToToe] düzeni parçaları baştan ayağa
/// anatomik sırayla yerleştirir: Eşarp → Üst/Elbise (+Dış Giyim) → Alt (+Çanta/Aksesuar) → Ayakkabı.
class OutfitCollage extends StatelessWidget {
  final List<ClothingItem> items;
  final double? height;
  final OutfitCollageLayout layout;
  final bool showLabels;

  const OutfitCollage({
    super.key,
    required this.items,
    this.height = 300,
    this.layout = OutfitCollageLayout.headToToe,
    this.showLabels = false,
  });

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) {
      const empty = Center(child: Icon(LucideIcons.sparkles, size: 48));
      if (height == null) return empty;
      return SizedBox(height: height, child: empty);
    }

    final content = ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: layout == OutfitCollageLayout.headToToe
          ? _buildHeadToToe(context)
          : _buildLegacyGrid(context),
    );

    if (height == null) return content;
    return SizedBox(height: height, child: content);
  }

  Widget _buildHeadToToe(BuildContext context) {
    final scarves = <ClothingItem>[];
    final outerwear = <ClothingItem>[];
    final tops = <ClothingItem>[];
    final dresses = <ClothingItem>[];
    final bottoms = <ClothingItem>[];
    final bags = <ClothingItem>[];
    final shoes = <ClothingItem>[];
    final extras = <ClothingItem>[];

    for (final item in items) {
      switch (item.category) {
        case 'Eşarp':
          scarves.add(item);
          break;
        case 'Dış Giyim':
          outerwear.add(item);
          break;
        case 'Üst Giyim':
        case 'Spor Giyim':
          tops.add(item);
          break;
        case 'Elbise':
          dresses.add(item);
          break;
        case 'Alt Giyim':
          bottoms.add(item);
          break;
        case 'Çanta':
          bags.add(item);
          break;
        case 'Ayakkabı':
          shoes.add(item);
          break;
        default:
          extras.add(item);
      }
    }

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final canvasBg = isDark ? const Color(0xFF22202A) : const Color(0xFFF6F5F8);

    final rows = <({int flex, Widget child})>[];

    // 1. Baş / Eşarp katmanı
    if (scarves.isNotEmpty) {
      rows.add((
        flex: 14,
        child: _buildRowItems(scarves, showLabel: showLabels, bgColor: canvasBg),
      ));
    }

    // 2. Gövde katmanı: Elbise varsa dış giyim/çanta ile; yoksa Üst + Dış Giyim
    if (dresses.isNotEmpty) {
      final upperMid = <ClothingItem>[...dresses, ...outerwear, ...bags];
      rows.add((
        flex: 48,
        child: _buildRowItems(upperMid, showLabel: showLabels, bgColor: canvasBg),
      ));
    } else {
      final upper = <ClothingItem>[...tops, ...outerwear];
      if (upper.isNotEmpty) {
        rows.add((
          flex: 32,
          child: _buildRowItems(upper, showLabel: showLabels, bgColor: canvasBg),
        ));
      }

      // 3. Alt katman: Alt Giyim + Çanta
      final lower = <ClothingItem>[...bottoms, ...bags];
      if (lower.isNotEmpty) {
        rows.add((
          flex: 34,
          child: _buildRowItems(lower, showLabel: showLabels, bgColor: canvasBg),
        ));
      }
    }

    // 4. Aksesuar / ek parça şeridi
    if (extras.isNotEmpty) {
      rows.add((
        flex: 13,
        child: _buildRowItems(extras, showLabel: showLabels, bgColor: canvasBg),
      ));
    }

    // 5. Ayakkabı katmanı
    if (shoes.isNotEmpty) {
      rows.add((
        flex: 16,
        child: _buildRowItems(shoes, showLabel: showLabels, bgColor: canvasBg),
      ));
    }

    if (rows.isEmpty) {
      return Container(
        color: canvasBg,
        child: _buildRowItems(items, showLabel: showLabels, bgColor: canvasBg),
      );
    }

    return Container(
      color: canvasBg,
      child: Column(
        children: [
          for (int i = 0; i < rows.length; i++) ...[
            if (i > 0) const SizedBox(height: 1),
            Expanded(flex: rows[i].flex, child: rows[i].child),
          ],
        ],
      ),
    );
  }

  Widget _buildRowItems(
    List<ClothingItem> rowItems, {
    bool showLabel = false,
    required Color bgColor,
  }) {
    if (rowItems.length == 1) {
      return _imageWidget(
        rowItems.first,
        showLabel: showLabel,
        contain: true,
        bgColor: bgColor,
      );
    }
    return Row(
      children: [
        for (int i = 0; i < rowItems.length; i++) ...[
          if (i > 0) const SizedBox(width: 2),
          Expanded(
            child: _imageWidget(
              rowItems[i],
              showLabel: showLabel,
              contain: true,
              bgColor: bgColor,
            ),
          ),
        ],
      ],
    );
  }

  // ─── Klasik Izgara Düzeni (#19 için alternatif) ───

  Widget _buildLegacyGrid(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final canvasBg = isDark ? const Color(0xFF22202A) : const Color(0xFFF6F5F8);
    final mainPieces = <ClothingItem>[];
    final layers = <ClothingItem>[];
    final smallPieces = <ClothingItem>[];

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

    final bigPieces = [...mainPieces, ...layers];
    if (bigPieces.isEmpty && smallPieces.isEmpty) return const SizedBox.shrink();
    if (smallPieces.isEmpty) return _buildBigGrid(bigPieces, bgColor: canvasBg);
    if (bigPieces.isEmpty) return _buildSmallRow(smallPieces, bgColor: canvasBg);

    return Column(
      children: [
        Expanded(flex: 3, child: _buildBigGrid(bigPieces, bgColor: canvasBg)),
        const SizedBox(height: 2),
        SizedBox(
          height: 70,
          child: _buildSmallRow(smallPieces, bgColor: canvasBg),
        ),
      ],
    );
  }

  Widget _buildBigGrid(List<ClothingItem> pieces, {required Color bgColor}) {
    if (pieces.length == 1) return _imageWidget(pieces[0], bgColor: bgColor);
    if (pieces.length == 2) {
      return Row(
        children: [
          Expanded(child: _imageWidget(pieces[0], bgColor: bgColor)),
          const SizedBox(width: 2),
          Expanded(child: _imageWidget(pieces[1], bgColor: bgColor)),
        ],
      );
    }
    if (pieces.length == 3) {
      return Row(
        children: [
          Expanded(flex: 3, child: _imageWidget(pieces[0], bgColor: bgColor)),
          const SizedBox(width: 2),
          Expanded(
            flex: 2,
            child: Column(
              children: [
                Expanded(child: _imageWidget(pieces[1], bgColor: bgColor)),
                const SizedBox(height: 2),
                Expanded(child: _imageWidget(pieces[2], bgColor: bgColor)),
              ],
            ),
          ),
        ],
      );
    }
    return Column(
      children: [
        Expanded(
          child: Row(
            children: [
              Expanded(child: _imageWidget(pieces[0], bgColor: bgColor)),
              const SizedBox(width: 2),
              Expanded(child: _imageWidget(pieces[1], bgColor: bgColor)),
            ],
          ),
        ),
        const SizedBox(height: 2),
        Expanded(
          child: Row(
            children: [
              Expanded(child: _imageWidget(pieces[2], bgColor: bgColor)),
              if (pieces.length > 3) ...[
                const SizedBox(width: 2),
                Expanded(child: _imageWidget(pieces[3], bgColor: bgColor)),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildSmallRow(List<ClothingItem> pieces, {required Color bgColor}) {
    return Row(
      children: [
        for (int i = 0; i < pieces.length; i++) ...[
          if (i > 0) const SizedBox(width: 2),
          Expanded(
            child: _imageWidget(pieces[i], showLabel: true, bgColor: bgColor),
          ),
        ],
      ],
    );
  }

  Widget _imageWidget(
    ClothingItem item, {
    bool showLabel = false,
    bool contain = false,
    required Color bgColor,
  }) {
    return Stack(
      fit: StackFit.expand,
      children: [
        Container(
          color: bgColor,
          padding: contain
              ? const EdgeInsets.symmetric(horizontal: 4, vertical: 2)
              : EdgeInsets.zero,
          child: ServerImage(
            imagePath: item.imagePath,
            memoryBytes: item.localImageBytes,
            fit: contain ? BoxFit.contain : BoxFit.cover,
          ),
        ),
        if (showLabel)
          Positioned(
            bottom: 2,
            left: 4,
            right: 4,
            child: Center(
              child: Container(
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.62),
                  borderRadius: BorderRadius.circular(6),
                ),
                padding: const EdgeInsets.symmetric(vertical: 2, horizontal: 6),
                child: Text(
                  item.name,
                  style: const TextStyle(color: Colors.white, fontSize: 10),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                ),
              ),
            ),
          ),
      ],
    );
  }
}
