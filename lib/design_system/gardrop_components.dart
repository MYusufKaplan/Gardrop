import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../l10n/l10n_helper.dart';
import '../models/clothing_item.dart';
import '../providers/auth_provider.dart';
import 'gardrop_theme.dart';

/// Warm tonal pill segmented switcher used across Wardrobe, Outfits, Calendar, and Add Item.
class GardropPillSegment<T> extends StatelessWidget {
  final List<({T value, String label, IconData? icon})> segments;
  final T selected;
  final ValueChanged<T> onChanged;
  final EdgeInsetsGeometry padding;

  const GardropPillSegment({
    super.key,
    required this.segments,
    required this.selected,
    required this.onChanged,
    this.padding = const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final trackBg = isDark
        ? GardropColors.darkStudioWell
        : GardropColors.lightStudioWell;
    final activeBg = isDark ? GardropColors.darkCard : GardropColors.lightCard;

    return Padding(
      padding: padding,
      child: Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: trackBg,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: cs.outlineVariant.withValues(alpha: 0.7)),
        ),
        child: Row(
          children: segments.map((seg) {
            final active = seg.value == selected;
            return Expanded(
              child: GestureDetector(
                onTap: () {
                  if (!active) {
                    HapticFeedback.selectionClick();
                    onChanged(seg.value);
                  }
                },
                behavior: HitTestBehavior.opaque,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  curve: Curves.easeOutCubic,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 9,
                  ),
                  decoration: BoxDecoration(
                    color: active ? activeBg : Colors.transparent,
                    borderRadius: BorderRadius.circular(10),
                    border: active
                        ? Border.all(color: cs.outlineVariant, width: 1)
                        : null,
                    boxShadow: active
                        ? [
                            BoxShadow(
                              color: cs.shadow.withValues(alpha: 0.06),
                              blurRadius: 6,
                              offset: const Offset(0, 1),
                            ),
                          ]
                        : null,
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      if (seg.icon != null) ...[
                        Icon(
                          seg.icon,
                          size: 14,
                          color: active ? cs.primary : cs.onSurfaceVariant,
                        ),
                        const SizedBox(width: 6),
                      ],
                      Flexible(
                        child: Text(
                          seg.label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.labelMedium
                              ?.copyWith(
                                fontWeight: active
                                    ? FontWeight.w600
                                    : FontWeight.w500,
                                color: active
                                    ? cs.onSurface
                                    : cs.onSurfaceVariant,
                              ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          }).toList(),
        ),
      ),
    );
  }
}

/// Studio Stone garment display well so photos float cleanly without cropping.
class GardropStudioWell extends StatelessWidget {
  final Widget child;
  final double radius;
  final EdgeInsetsGeometry padding;
  final Color? backgroundColor;
  final Border? border;

  const GardropStudioWell({
    super.key,
    required this.child,
    this.radius = GardropRadii.gallery,
    this.padding = const EdgeInsets.all(6),
    this.backgroundColor,
    this.border,
  });

  static Color defaultColor(BuildContext context) {
    final theme = Theme.of(context);
    return theme.brightness == Brightness.dark
        ? GardropColors.darkStudioWell
        : theme.colorScheme.surfaceContainerHighest;
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: backgroundColor ?? defaultColor(context),
        borderRadius: BorderRadius.circular(radius),
        border: border,
      ),
      clipBehavior: Clip.antiAlias,
      child: Padding(padding: padding, child: child),
    );
  }
}

/// Circular dark frosted icon button floating over hero photos and mannequins.
class GardropFrostedIconButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback? onPressed;
  final String? tooltip;
  final Color iconColor;
  final double size;
  final double iconSize;

  const GardropFrostedIconButton({
    super.key,
    required this.icon,
    this.onPressed,
    this.tooltip,
    this.iconColor = Colors.white,
    this.size = 40,
    this.iconSize = 18,
  });

  @override
  Widget build(BuildContext context) {
    final button = Material(
      color: Colors.black.withValues(alpha: 0.52),
      shape: const CircleBorder(),
      clipBehavior: Clip.antiAlias,
      child: SizedBox(
        width: size,
        height: size,
        child: IconButton(
          tooltip: tooltip,
          onPressed: onPressed,
          padding: EdgeInsets.zero,
          icon: Icon(icon, size: iconSize, color: iconColor),
        ),
      ),
    );
    return button;
  }
}

/// Safe-area pinned sticky footer bar with 1 or 2 thumb-zone actions.
class GardropBottomActionBar extends StatelessWidget {
  final Widget primary;
  final Widget? secondary;
  final EdgeInsetsGeometry padding;

  const GardropBottomActionBar({
    super.key,
    required this.primary,
    this.secondary,
    this.padding = const EdgeInsets.fromLTRB(16, 10, 16, 12),
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final cardBg = Theme.of(context).brightness == Brightness.dark
        ? GardropColors.darkCard
        : GardropColors.lightCard;

    return Container(
      decoration: BoxDecoration(
        color: cardBg,
        border: Border(
          top: BorderSide(color: cs.outlineVariant, width: 1),
        ),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: padding,
          child: secondary == null
              ? SizedBox(width: double.infinity, child: primary)
              : Row(
                  children: [
                    Expanded(flex: 1, child: secondary!),
                    const SizedBox(width: 10),
                    Expanded(flex: 1, child: primary),
                  ],
                ),
        ),
      ),
    );
  }
}

/// Crisp 1px warm stone hairline divider.
class AtelierHairlineRule extends StatelessWidget {
  final EdgeInsetsGeometry margin;

  const AtelierHairlineRule({super.key, this.margin = EdgeInsets.zero});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: margin,
      height: 1,
      width: double.infinity,
      color: Theme.of(context).colorScheme.outlineVariant,
    );
  }
}

/// Bare typographic inline tab switcher anchored on a full-bleed hairline baseline.
class AtelierTabRow<T> extends StatelessWidget {
  final List<({T value, String label, int? count})> segments;
  final T selected;
  final ValueChanged<T> onChanged;
  final Widget? trailing;
  final EdgeInsetsGeometry padding;

  const AtelierTabRow({
    super.key,
    required this.segments,
    required this.selected,
    required this.onChanged,
    this.trailing,
    this.padding = const EdgeInsets.symmetric(horizontal: 16),
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;

    return Container(
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: cs.outlineVariant, width: 1)),
      ),
      padding: padding,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (var i = 0; i < segments.length; i++) ...[
            if (i > 0) const SizedBox(width: 22),
            Builder(
              builder: (context) {
                final seg = segments[i];
                final active = seg.value == selected;
                return GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () {
                    if (!active) {
                      HapticFeedback.selectionClick();
                      onChanged(seg.value);
                    }
                  },
                  child: Container(
                    padding: const EdgeInsets.only(top: 6, bottom: 9),
                    decoration: BoxDecoration(
                      border: Border(
                        bottom: BorderSide(
                          color: active ? cs.onSurface : Colors.transparent,
                          width: 1.6,
                        ),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.baseline,
                      textBaseline: TextBaseline.alphabetic,
                      children: [
                        Text(
                          seg.label,
                          style: tt.bodyMedium?.copyWith(
                            fontSize: 13.5,
                            fontWeight: active
                                ? FontWeight.w600
                                : FontWeight.w500,
                            color: active ? cs.onSurface : cs.onSurfaceVariant,
                          ),
                        ),
                        if (seg.count != null) ...[
                          const SizedBox(width: 5),
                          Text(
                            '${seg.count}',
                            style: GardropTypography.eyebrow(
                              context,
                              fontSize: 10,
                              color: active
                                  ? cs.secondary
                                  : cs.onSurfaceVariant,
                            ).copyWith(letterSpacing: 0.4),
                          ),
                        ],
                      ],
                    ),
                  ),
                );
              },
            ),
          ],
          const Spacer(),
          if (trailing != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: trailing!,
            ),
        ],
      ),
    );
  }
}

/// Horizontal bare-text category/folder rail without bubbly pill chips.
class AtelierCategoryRail extends StatelessWidget {
  final List<({String? value, String label, VoidCallback? onLongPress})> items;
  final String? selected;
  final ValueChanged<String?> onSelected;
  final Widget? trailing;
  final EdgeInsetsGeometry padding;

  const AtelierCategoryRail({
    super.key,
    required this.items,
    required this.selected,
    required this.onSelected,
    this.trailing,
    this.padding = const EdgeInsets.symmetric(horizontal: 16),
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;

    return SizedBox(
      height: 38,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: padding,
        children: [
          for (var i = 0; i < items.length; i++) ...[
            if (i > 0) const SizedBox(width: 18),
            Builder(
              builder: (context) {
                final item = items[i];
                final active = item.value == selected;
                return GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () {
                    HapticFeedback.selectionClick();
                    onSelected(active && item.value != null ? null : item.value);
                  },
                  onLongPress: item.onLongPress,
                  child: Center(
                    child: Container(
                      padding: const EdgeInsets.only(bottom: 3),
                      decoration: BoxDecoration(
                        border: Border(
                          bottom: BorderSide(
                            color: active ? cs.onSurface : Colors.transparent,
                            width: 1.4,
                          ),
                        ),
                      ),
                      child: Text(
                        item.label,
                        style: tt.bodySmall?.copyWith(
                          fontSize: 12.5,
                          fontWeight: active
                              ? FontWeight.w600
                              : FontWeight.w500,
                          color: active ? cs.onSurface : cs.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ],
          if (trailing != null) ...[
            const SizedBox(width: 18),
            Center(child: trailing!),
          ],
        ],
      ),
    );
  }
}

/// Dramatic matte Espresso Ink editorial feature spread.
class AtelierEspressoFolio extends StatelessWidget {
  final String? eyebrow;
  final Widget? action;
  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry margin;
  final bool showAccentRule;

  const AtelierEspressoFolio({
    super.key,
    this.eyebrow,
    this.action,
    required this.child,
    this.onTap,
    this.padding = const EdgeInsets.all(18),
    this.margin = EdgeInsets.zero,
    this.showAccentRule = true,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = GardropColors.espressoBg(context);
    final borderRadius = BorderRadius.circular(GardropRadii.folio);

    Widget content = Padding(
      padding: padding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (eyebrow != null || action != null)
            Row(
              children: [
                if (eyebrow != null)
                  Expanded(
                    child: Text(
                      eyebrow!,
                      style: GardropTypography.eyebrow(
                        context,
                        fontSize: 9.5,
                        color: GardropColors.darkGold,
                      ),
                    ),
                  ),
                ?action,
              ],
            ),
          if (showAccentRule && (eyebrow != null || action != null)) ...[
            const SizedBox(height: 8),
            Container(
              width: 26,
              height: 1.5,
              color: GardropColors.darkAccent,
            ),
            const SizedBox(height: 10),
          ] else if (eyebrow != null || action != null)
            const SizedBox(height: 8),
          child,
        ],
      ),
    );

    if (onTap != null) {
      content = Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: borderRadius,
          splashColor: GardropColors.darkAccent.withValues(alpha: 0.14),
          highlightColor: Colors.white.withValues(alpha: 0.04),
          onTap: onTap,
          child: content,
        ),
      );
    }

    return Container(
      margin: margin,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: borderRadius,
        border: isDark
            ? Border.all(color: GardropColors.darkBorder, width: 1)
            : null,
      ),
      clipBehavior: Clip.antiAlias,
      child: content,
    );
  }
}

/// Numbered hairline editorial index row (`01` · serif title · arrow/trailing).
class AtelierIndexRow extends StatelessWidget {
  final String number;
  final String title;
  final String? subtitle;
  final Widget? leadingThumb;
  final Widget? trailing;
  final VoidCallback? onTap;
  final bool serifTitle;
  final bool showDivider;
  final EdgeInsetsGeometry padding;

  const AtelierIndexRow({
    super.key,
    required this.number,
    required this.title,
    this.subtitle,
    this.leadingThumb,
    this.trailing,
    this.onTap,
    this.serifTitle = true,
    this.showDivider = true,
    this.padding = const EdgeInsets.symmetric(vertical: 14),
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;

    Widget row = Container(
      padding: padding,
      decoration: showDivider
          ? BoxDecoration(
              border: Border(
                bottom: BorderSide(color: cs.outlineVariant, width: 1),
              ),
            )
          : null,
      child: Row(
        children: [
          SizedBox(
            width: 24,
            child: Text(
              number,
              style: GardropTypography.eyebrow(
                context,
                fontSize: 10.5,
                color: cs.secondary,
              ).copyWith(letterSpacing: 0.6),
            ),
          ),
          if (leadingThumb != null) ...[
            leadingThumb!,
            const SizedBox(width: 12),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: serifTitle
                      ? GardropTypography.editorial(
                          context,
                          fontSize: 18,
                          fontWeight: FontWeight.w500,
                        )
                      : tt.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                          color: cs.onSurface,
                        ),
                ),
                if (subtitle != null && subtitle!.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    subtitle!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 8),
          trailing ??
              Icon(
                LucideIcons.arrowRight,
                size: 16,
                color: cs.onSurfaceVariant,
              ),
        ],
      ),
    );

    if (onTap != null) {
      return InkWell(onTap: onTap, child: row);
    }
    return row;
  }
}

/// Aggregated color entry for the Atelier Color DNA spectrum.
class ColorDnaEntry {
  final String key;
  final String label;
  final Color color;
  final String hex;
  final double weight;
  final double frac;
  final int itemCount;
  final int rank;

  const ColorDnaEntry({
    required this.key,
    required this.label,
    required this.color,
    required this.hex,
    required this.weight,
    required this.frac,
    required this.itemCount,
    required this.rank,
  });

  /// Compact percentage label for legend pills (`<1%` below 1%, else integer%).
  String formatCompactPct() {
    final pct = frac * 100.0;
    if (pct < 1.0) return '<1%';
    return '${pct.round()}%';
  }

  /// Locale-formatted exact percentage (`3,9%` in TR, `3.9%` in EN).
  String formatExactPct({bool? isEnglish}) {
    final en = isEnglish ?? AppLocale.isEnglish;
    final pct = frac * 100.0;
    final str = pct >= 1.0 ? pct.toStringAsFixed(1) : pct.toStringAsFixed(2);
    return en ? '$str%' : '${str.replaceAll('.', ',')}%';
  }
}

/// Complete Color DNA breakdown in both dominance and Spektrum Akışı order.
class ColorDnaAnalysis {
  final List<ColorDnaEntry> byWeight;
  final List<ColorDnaEntry> bySpectrum;

  const ColorDnaAnalysis({
    required this.byWeight,
    required this.bySpectrum,
  });

  bool get isEmpty => byWeight.isEmpty;
  int get length => byWeight.length;
}

/// Aggregates every color in a wardrobe using weighted RGB averaging and zero "Diğer" bucketing.
class ColorDnaAnalyzer {
  static bool _isNeutral(HSLColor hsl) =>
      hsl.saturation < 0.14 || hsl.lightness < 0.13 || hsl.lightness > 0.92;

  static (int, int, int) _parseRgb(String rawHex) {
    final clean = rawHex.replaceAll('#', '').trim();
    if (clean.length == 6) {
      final parsed = int.tryParse(clean, radix: 16);
      if (parsed != null) {
        return (
          (parsed >> 16) & 0xFF,
          (parsed >> 8) & 0xFF,
          parsed & 0xFF,
        );
      }
    }
    return (0x8E, 0x88, 0x80);
  }

  static String _toHex6(int r, int g, int b) {
    String byte(int v) => v.toRadixString(16).padLeft(2, '0').toUpperCase();
    return '${byte(r)}${byte(g)}${byte(b)}';
  }

  static ColorDnaAnalysis analyze(List<ClothingItem> items) {
    final accs =
        <
          String,
          ({
            String label,
            double weight,
            double rw,
            double gw,
            double bw,
            int itemCount,
          })
        >{};

    for (final item in items) {
      if (item.colors.isEmpty) continue;
      final seenInItem = <String>{};
      for (final c in item.colors) {
        final rawName = c.name.trim();
        if (rawName.isEmpty) continue;
        final key = rawName.toLowerCase();
        final w = (c.percentage ?? (100 / item.colors.length)).toDouble();
        if (w <= 0) continue;
        final (r, g, b) = _parseRgb(c.hex);
        final isNewItem = seenInItem.add(key);
        final existing = accs[key];
        if (existing == null) {
          accs[key] = (
            label: rawName,
            weight: w,
            rw: r * w,
            gw: g * w,
            bw: b * w,
            itemCount: isNewItem ? 1 : 0,
          );
        } else {
          accs[key] = (
            label: existing.label,
            weight: existing.weight + w,
            rw: existing.rw + r * w,
            gw: existing.gw + g * w,
            bw: existing.bw + b * w,
            itemCount: existing.itemCount + (isNewItem ? 1 : 0),
          );
        }
      }
    }

    if (accs.isEmpty) {
      return const ColorDnaAnalysis(byWeight: [], bySpectrum: []);
    }

    final sortedRaw = accs.entries.toList()
      ..sort((a, b) {
        final cmp = b.value.weight.compareTo(a.value.weight);
        if (cmp != 0) return cmp;
        return a.value.label.compareTo(b.value.label);
      });

    final total = sortedRaw.fold<double>(0, (s, e) => s + e.value.weight);
    if (total <= 0) {
      return const ColorDnaAnalysis(byWeight: [], bySpectrum: []);
    }

    final byWeight = <ColorDnaEntry>[];
    for (var i = 0; i < sortedRaw.length; i++) {
      final entry = sortedRaw[i];
      final v = entry.value;
      final avgR = (v.rw / v.weight).round().clamp(0, 255);
      final avgG = (v.gw / v.weight).round().clamp(0, 255);
      final avgB = (v.bw / v.weight).round().clamp(0, 255);
      byWeight.add(
        ColorDnaEntry(
          key: entry.key,
          label: v.label,
          color: Color.fromARGB(255, avgR, avgG, avgB),
          hex: _toHex6(avgR, avgG, avgB),
          weight: v.weight,
          frac: v.weight / total,
          itemCount: v.itemCount,
          rank: i + 1,
        ),
      );
    }

    final hslByKey = {
      for (final e in byWeight) e.key: HSLColor.fromColor(e.color),
    };
    final bySpectrum = List<ColorDnaEntry>.from(byWeight)
      ..sort((a, b) {
        final ah = hslByKey[a.key]!;
        final bh = hslByKey[b.key]!;
        final na = _isNeutral(ah);
        final nb = _isNeutral(bh);
        if (na != nb) return na ? -1 : 1;
        if (na) {
          final lCmp = ah.lightness.compareTo(bh.lightness);
          if (lCmp != 0) return lCmp;
          return b.weight.compareTo(a.weight);
        }
        if ((ah.hue - bh.hue).abs() > 0.1) {
          return ah.hue.compareTo(bh.hue);
        }
        final lCmp = ah.lightness.compareTo(bh.lightness);
        if (lCmp != 0) return lCmp;
        return b.weight.compareTo(a.weight);
      });

    return ColorDnaAnalysis(
      byWeight: List.unmodifiable(byWeight),
      bySpectrum: List.unmodifiable(bySpectrum),
    );
  }
}

/// Seamless horizontal Spektrum Akışı bar painter shared by Analiz & Share Cards.
class ColorDnaSpectrumPainter extends CustomPainter {
  final List<ColorDnaEntry> entries;
  final String? selectedKey;
  final Color accentColor;
  final double minSegmentWidth;

  const ColorDnaSpectrumPainter({
    required this.entries,
    this.selectedKey,
    required this.accentColor,
    this.minSegmentWidth = 2.0,
  });

  /// Deterministic horizontal segment bounds for rendering and hit-testing.
  static List<({double start, double end, ColorDnaEntry entry})> computeBounds(
    double width,
    List<ColorDnaEntry> entries, {
    double minSegmentWidth = 2.0,
  }) {
    if (width <= 0 || entries.isEmpty) return const [];
    final floor = (width * 0.42 / entries.length).clamp(0.0, minSegmentWidth);
    final remaining = (width - floor * entries.length).clamp(0.0, width);
    final result = <({double start, double end, ColorDnaEntry entry})>[];
    var x = 0.0;
    for (var i = 0; i < entries.length; i++) {
      final e = entries[i];
      final segW = floor + e.frac * remaining;
      final end = (i == entries.length - 1) ? width : (x + segW).clamp(x, width);
      result.add((start: x, end: end, entry: e));
      x = end;
    }
    return result;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final bounds = computeBounds(
      size.width,
      entries,
      minSegmentWidth: minSegmentWidth,
    );
    if (bounds.isEmpty) return;

    final hasSelection = selectedKey != null;
    final fillPaint = Paint()..style = PaintingStyle.fill;
    ({double start, double end, ColorDnaEntry entry})? activeBound;

    for (var i = 0; i < bounds.length; i++) {
      final b = bounds[i];
      final isActive = hasSelection && b.entry.key == selectedKey;
      if (isActive) activeBound = b;
      final right = (i < bounds.length - 1)
          ? (b.end + 0.5).clamp(b.start, size.width)
          : size.width;
      fillPaint.color =
          (hasSelection && !isActive) ? b.entry.color.withValues(alpha: 0.36) : b.entry.color;
      canvas.drawRect(
        Rect.fromLTRB(b.start, 0, right, size.height),
        fillPaint,
      );
    }

    if (activeBound != null) {
      final segW = activeBound.end - activeBound.start;
      double left = activeBound.start;
      double right = activeBound.end;
      if (segW < 4.0) {
        final center = (left + right) / 2;
        left = (center - 2.0).clamp(0.0, (size.width - 4.0).clamp(0.0, size.width));
        right = (left + 4.0).clamp(0.0, size.width);
      }
      final rect = Rect.fromLTRB(left, 0, right, size.height);
      fillPaint.color = activeBound.entry.color;
      canvas.drawRect(rect, fillPaint);
      final strokePaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..color = accentColor;
      canvas.drawRect(rect.deflate(0.75), strokePaint);
    }
  }

  @override
  bool shouldRepaint(covariant ColorDnaSpectrumPainter oldDelegate) {
    return oldDelegate.entries != entries ||
        oldDelegate.selectedKey != selectedKey ||
        oldDelegate.accentColor != accentColor ||
        oldDelegate.minSegmentWidth != minSegmentWidth;
  }
}

/// Proportional full-spectrum silk-ribbon and Atelier swatch mosaic for Color DNA.
class AtelierColorDnaRibbon extends StatefulWidget {
  final List<ClothingItem> items;

  const AtelierColorDnaRibbon({super.key, required this.items});

  @override
  State<AtelierColorDnaRibbon> createState() => _AtelierColorDnaRibbonState();
}

class _AtelierColorDnaRibbonState extends State<AtelierColorDnaRibbon> {
  String? _selectedKey;

  void _selectFromDx(
    double dx,
    double width,
    List<ColorDnaEntry> spectrum, {
    required bool toggleSame,
  }) {
    final bounds = ColorDnaSpectrumPainter.computeBounds(width, spectrum);
    if (bounds.isEmpty) return;
    final clampedX = dx.clamp(0.0, width);
    ColorDnaEntry? hit;
    for (final b in bounds) {
      if (clampedX >= b.start && clampedX <= b.end) {
        hit = b.entry;
        break;
      }
    }
    final picked = hit ?? bounds.last.entry;

    if (toggleSame && _selectedKey == picked.key) {
      HapticFeedback.selectionClick();
      setState(() => _selectedKey = null);
    } else if (_selectedKey != picked.key) {
      HapticFeedback.selectionClick();
      setState(() => _selectedKey = picked.key);
    }
  }

  void _toggleKey(String key) {
    HapticFeedback.selectionClick();
    setState(() => _selectedKey = (_selectedKey == key) ? null : key);
  }

  @override
  void didUpdateWidget(covariant AtelierColorDnaRibbon oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_selectedKey != null) {
      final analysis = ColorDnaAnalyzer.analyze(widget.items);
      if (!analysis.byWeight.any((e) => e.key == _selectedKey)) {
        _selectedKey = null;
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final analysis = ColorDnaAnalyzer.analyze(widget.items);
    if (analysis.isEmpty) return const SizedBox.shrink();

    final spectrum = analysis.bySpectrum;
    final top6 = analysis.byWeight.take(6).toList();
    final inspected = _selectedKey == null
        ? analysis.byWeight.first
        : analysis.byWeight.firstWhere(
            (e) => e.key == _selectedKey,
            orElse: () => analysis.byWeight.first,
          );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth;
            return GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapDown: (d) => _selectFromDx(
                d.localPosition.dx,
                width,
                spectrum,
                toggleSame: true,
              ),
              onHorizontalDragStart: (d) => _selectFromDx(
                d.localPosition.dx,
                width,
                spectrum,
                toggleSame: false,
              ),
              onHorizontalDragUpdate: (d) => _selectFromDx(
                d.localPosition.dx,
                width,
                spectrum,
                toggleSame: false,
              ),
              child: Container(
                height: 16,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(3),
                  border: Border.all(
                    color: cs.outlineVariant,
                    width: 1.0,
                  ),
                ),
                clipBehavior: Clip.antiAlias,
                child: CustomPaint(
                  size: Size(width, 16),
                  painter: ColorDnaSpectrumPainter(
                    entries: spectrum,
                    selectedKey: _selectedKey,
                    accentColor: cs.secondary,
                  ),
                ),
              ),
            );
          },
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 12,
          runSpacing: 6,
          children: [
            for (final e in top6)
              Builder(
                builder: (context) {
                  final isActive = _selectedKey == e.key;
                  return InkWell(
                    borderRadius: BorderRadius.circular(3),
                    onTap: () => _toggleKey(e.key),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 3,
                        vertical: 1.5,
                      ),
                      decoration: BoxDecoration(
                        color: isActive
                            ? cs.surfaceContainerHighest.withValues(alpha: 0.7)
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(3),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 8,
                            height: 8,
                            decoration: BoxDecoration(
                              color: e.color,
                              borderRadius: BorderRadius.circular(2),
                              border: Border.all(
                                color: isActive
                                    ? cs.secondary
                                    : cs.outlineVariant,
                                width: isActive ? 1.25 : 0.75,
                              ),
                            ),
                          ),
                          const SizedBox(width: 5),
                          Text(
                            '${context.locColor(e.label)} ${e.formatCompactPct()}',
                            style: GardropTypography.eyebrow(
                              context,
                              fontSize: 9.5,
                              color: isActive
                                  ? cs.onSurface
                                  : cs.onSurfaceVariant,
                            ).copyWith(letterSpacing: 0.6),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
          ],
        ),
        if (spectrum.length > 6) ...[
          Container(
            margin: const EdgeInsets.symmetric(vertical: 10),
            height: 1,
            color: cs.outlineVariant.withValues(alpha: 0.6),
          ),
          Row(
            children: [
              Expanded(
                child: Text(
                  context.l10n.dnaAllColors(spectrum.length),
                  style: GardropTypography.eyebrow(context, fontSize: 8.5),
                ),
              ),
              InkWell(
                onTap: _selectedKey != null
                    ? () => setState(() => _selectedKey = null)
                    : null,
                child: Text(
                  _selectedKey != null
                      ? context.l10n.dnaClear
                      : context.l10n.dnaHint,
                  style: GardropTypography.eyebrow(
                    context,
                    fontSize: 8.5,
                    color: cs.secondary,
                  ).copyWith(letterSpacing: 0.9),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 4.5,
            runSpacing: 4.5,
            children: [
              for (final e in spectrum)
                Semantics(
                  button: true,
                  label:
                      '${context.locColor(e.label)} ${e.formatExactPct(isEnglish: context.isEn)}',
                  child: GestureDetector(
                    onTap: () => _toggleKey(e.key),
                    child: AnimatedScale(
                      scale: _selectedKey == e.key ? 1.15 : 1.0,
                      duration: const Duration(milliseconds: 120),
                      child: Container(
                        width: 16,
                        height: 16,
                        decoration: BoxDecoration(
                          color: e.color,
                          borderRadius: BorderRadius.circular(2.5),
                          border: Border.all(
                            color: _selectedKey == e.key
                                ? cs.secondary
                                : cs.outlineVariant,
                            width: _selectedKey == e.key ? 1.5 : 0.75,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 9),
          Row(
            children: [
              Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(
                  color: inspected.color,
                  borderRadius: BorderRadius.circular(2),
                  border: Border.all(color: cs.outlineVariant, width: 0.75),
                ),
              ),
              const SizedBox(width: 7),
              Flexible(
                child: Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: context.isEn
                            ? context.locColor(inspected.label).toUpperCase()
                            : GardropTypography.toUpperTr(inspected.label),
                        style: GardropTypography.eyebrow(
                          context,
                          fontSize: 9.5,
                          color: cs.onSurface,
                        ).copyWith(
                          letterSpacing: 0.8,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      TextSpan(
                        text:
                            '  ·  ${inspected.formatExactPct(isEnglish: context.isEn)}  ·  ${context.l10n.commonPiecesUpper(inspected.itemCount)}',
                        style: GardropTypography.eyebrow(
                          context,
                          fontSize: 9.5,
                          color: cs.onSurfaceVariant,
                        ).copyWith(letterSpacing: 0.6),
                      ),
                    ],
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }
}

/// Quiet Luxury hairline-bordered section card with optional header.
class GardropSectionCard extends StatelessWidget {
  final Widget child;
  final String? title;
  final String? subtitle;
  final Widget? leading;
  final Widget? trailing;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry margin;
  final VoidCallback? onTap;
  final Color? color;
  final Color? borderColor;

  const GardropSectionCard({
    super.key,
    required this.child,
    this.title,
    this.subtitle,
    this.leading,
    this.trailing,
    this.padding = const EdgeInsets.all(14),
    this.margin = EdgeInsets.zero,
    this.onTap,
    this.color,
    this.borderColor,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final bg = color ??
        (Theme.of(context).brightness == Brightness.dark
            ? GardropColors.darkCard
            : GardropColors.lightCard);

    final content = Padding(
      padding: padding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (title != null || leading != null || trailing != null) ...[
            Row(
              children: [
                if (leading != null) ...[leading!, const SizedBox(width: 8)],
                if (title != null)
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title!,
                          style: Theme.of(context).textTheme.titleSmall,
                        ),
                        if (subtitle != null && subtitle!.isNotEmpty) ...[
                          const SizedBox(height: 2),
                          Text(
                            subtitle!,
                            style: Theme.of(context).textTheme.bodySmall
                                ?.copyWith(color: cs.onSurfaceVariant),
                          ),
                        ],
                      ],
                    ),
                  ),
                ?trailing,
              ],
            ),
            const SizedBox(height: 10),
          ],
          child,
        ],
      ),
    );

    return Container(
      margin: margin,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(GardropRadii.card),
        border: Border.all(color: borderColor ?? cs.outlineVariant, width: 1),
      ),
      clipBehavior: Clip.antiAlias,
      child: onTap != null
          ? Material(
              color: Colors.transparent,
              child: InkWell(onTap: onTap, child: content),
            )
          : content,
    );
  }
}

/// Centered warm Atelier empty state with soft Studio Well emblem.
class GardropEmptyState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String message;
  final Widget? primaryAction;
  final Widget? secondaryAction;
  final Color? iconColor;

  const GardropEmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    this.primaryAction,
    this.secondaryAction,
    this.iconColor,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 68,
              height: 68,
              decoration: BoxDecoration(
                color: GardropStudioWell.defaultColor(context),
                shape: BoxShape.circle,
                border: Border.all(color: cs.outlineVariant),
              ),
              child: Icon(
                icon,
                size: 28,
                color: iconColor ?? cs.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              title,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                color: cs.onSurface,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              message,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: cs.onSurfaceVariant,
                height: 1.4,
              ),
            ),
            if (primaryAction != null) ...[
              const SizedBox(height: 20),
              primaryAction!,
            ],
            if (secondaryAction != null) ...[
              const SizedBox(height: 10),
              secondaryAction!,
            ],
          ],
        ),
      ),
    );
  }
}

/// Compact circular avatar/settings button for main tab AppBars.
class GardropSettingsAvatarButton extends StatelessWidget {
  const GardropSettingsAvatarButton({super.key});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final username = context.watch<AuthProvider>().username?.trim() ?? '';
    final initial = username.isNotEmpty ? username[0].toUpperCase() : '';

    return Padding(
      padding: const EdgeInsets.only(right: 12),
      child: Center(
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: () => context.push('/settings'),
          child: Tooltip(
            message: context.l10n.commonSettings,
            child: Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: GardropStudioWell.defaultColor(context),
                shape: BoxShape.circle,
                border: Border.all(color: cs.outlineVariant, width: 1),
              ),
              alignment: Alignment.center,
              child: initial.isNotEmpty
                  ? Text(
                      initial,
                      style: Theme.of(context).textTheme.labelLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: cs.onSurface,
                      ),
                    )
                  : Icon(
                      LucideIcons.settings,
                      size: 16,
                      color: cs.onSurfaceVariant,
                    ),
            ),
          ),
        ),
      ),
    );
  }
}
