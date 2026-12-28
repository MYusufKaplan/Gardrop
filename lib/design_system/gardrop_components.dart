import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:provider/provider.dart';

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
    return Theme.of(context).brightness == Brightness.dark
        ? GardropColors.darkStudioWell
        : GardropColors.lightStudioWell;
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

/// Proportional horizontal silk-ribbon visualizing the wardrobe's Color DNA.
class AtelierColorDnaRibbon extends StatelessWidget {
  final List<ClothingItem> items;

  const AtelierColorDnaRibbon({super.key, required this.items});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final canvasBg = Theme.of(context).scaffoldBackgroundColor;

    final weights = <String, ({String label, Color color, double weight})>{};
    for (final item in items) {
      if (item.colors.isEmpty) continue;
      for (final c in item.colors) {
        final rawName = c.name.trim();
        if (rawName.isEmpty) continue;
        final key = rawName.toLowerCase();
        final hex = c.hex.replaceAll('#', '');
        final parsed = int.tryParse('FF$hex', radix: 16);
        final color = parsed != null ? Color(parsed) : const Color(0xFF8E8880);
        final w = (c.percentage ?? (100 / item.colors.length)).toDouble();
        if (w <= 0) continue;
        final existing = weights[key];
        if (existing == null) {
          weights[key] = (label: rawName, color: color, weight: w);
        } else {
          weights[key] = (
            label: existing.label,
            color: existing.color,
            weight: existing.weight + w,
          );
        }
      }
    }

    if (weights.isEmpty) return const SizedBox.shrink();

    final sorted = weights.values.toList()
      ..sort((a, b) => b.weight.compareTo(a.weight));
    final total = sorted.fold<double>(0, (s, e) => s + e.weight);
    if (total <= 0) return const SizedBox.shrink();

    final top = sorted.take(5).toList();
    final restWeight = sorted.skip(5).fold<double>(0, (s, e) => s + e.weight);

    final segments = <({String label, Color color, double frac})>[
      for (final e in top)
        (label: e.label, color: e.color, frac: e.weight / total),
      if (restWeight > 0)
        (
          label: 'Diğer',
          color: cs.outlineVariant,
          frac: restWeight / total,
        ),
    ];

    final legendItems = segments.take(4).toList();
    final legendText = legendItems
        .map((s) => '${s.label} ${(s.frac * 100).round()}%')
        .join('  ·  ');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          height: 12,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(3),
            border: Border.all(
              color: cs.outlineVariant.withValues(alpha: 0.7),
              width: 0.75,
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: Row(
            children: [
              for (var i = 0; i < segments.length; i++) ...[
                if (i > 0) Container(width: 1.5, color: canvasBg),
                Expanded(
                  flex: (segments[i].frac * 1000).round().clamp(1, 1000),
                  child: Container(color: segments[i].color),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 8),
        Text(
          legendText,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: GardropTypography.eyebrow(
            context,
            fontSize: 9.5,
            color: cs.onSurfaceVariant,
          ).copyWith(letterSpacing: 0.7),
        ),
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
            message: 'Ayarlar',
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
