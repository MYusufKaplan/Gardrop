import 'dart:async';
import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../design_system/gardrop_components.dart';
import '../design_system/gardrop_theme.dart';
import '../l10n/l10n_helper.dart';
import '../models/clothing_item.dart';
import '../providers/wardrobe_provider.dart';
import '../screens/outfits/create_outfit_screen.dart';
import '../screens/outfits/smart_suggest_screen.dart';
import '../screens/wardrobe/edit_item_screen.dart';
import '../utils/currency_format.dart';
import 'server_image.dart';

const _trMonthsShort = [
  'OCA',
  'ŞUB',
  'MAR',
  'NİS',
  'MAY',
  'HAZ',
  'TEM',
  'AĞU',
  'EYL',
  'EKİ',
  'KAS',
  'ARA',
];

const _enMonthsShort = [
  'JAN',
  'FEB',
  'MAR',
  'APR',
  'MAY',
  'JUN',
  'JUL',
  'AUG',
  'SEP',
  'OCT',
  'NOV',
  'DEC',
];

String formatWornStampDate(DateTime date, {bool? isEnglish}) {
  final en = isEnglish ?? AppLocale.isEnglish;
  final m = (en ? _enMonthsShort : _trMonthsShort)[(date.month - 1).clamp(0, 11)];
  return en ? 'WORN · $m ${date.day}' : 'GİYİLDİ · ${date.day} $m';
}

/// Crisp rotated terracotta ink seal stamped briefly when an item is logged as worn.
class WornInkStamp extends StatelessWidget {
  final bool visible;
  final String? label;

  const WornInkStamp({
    super.key,
    required this.visible,
    this.label,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final stampColor = cs.secondary;
    final bg = Theme.of(context).scaffoldBackgroundColor.withValues(alpha: 0.94);

    return IgnorePointer(
      child: AnimatedOpacity(
        duration: const Duration(milliseconds: 180),
        opacity: visible ? 1.0 : 0.0,
        child: AnimatedScale(
          duration: const Duration(milliseconds: 260),
          curve: Curves.easeOutBack,
          scale: visible ? 1.0 : 1.45,
          child: Transform.rotate(
            angle: -11 * math.pi / 180,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: bg,
                borderRadius: BorderRadius.circular(4),
                border: Border.all(color: stampColor, width: 2),
              ),
              child: Text(
                label ?? formatWornStampDate(DateTime.now(), isEnglish: context.isEn),
                style: GoogleFonts.dmMono(
                  fontSize: 10,
                  fontWeight: FontWeight.w500,
                  letterSpacing: 1.3,
                  color: stampColor,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Opens the frosted Atelier Archive long-press "Hanger Peek" quick-action modal.
Future<void> showHangerPeekSheet(
  BuildContext context, {
  required ClothingItem item,
}) {
  return showGeneralDialog<void>(
    context: context,
    useRootNavigator: true,
    barrierDismissible: true,
    barrierLabel: context.l10n.commonClose,
    barrierColor: Colors.black.withValues(alpha: 0.36),
    transitionDuration: const Duration(milliseconds: 200),
    pageBuilder: (ctx, anim, secondaryAnim) => _HangerPeekDialog(item: item),
    transitionBuilder: (ctx, anim, secondaryAnim, child) {
      final curved = CurvedAnimation(parent: anim, curve: Curves.easeOutCubic);
      return FadeTransition(
        opacity: curved,
        child: ScaleTransition(
          scale: Tween<double>(begin: 0.94, end: 1.0).animate(curved),
          child: child,
        ),
      );
    },
  );
}

class _HangerPeekDialog extends StatefulWidget {
  final ClothingItem item;

  const _HangerPeekDialog({required this.item});

  @override
  State<_HangerPeekDialog> createState() => _HangerPeekDialogState();
}

class _HangerPeekDialogState extends State<_HangerPeekDialog> {
  bool _stamped = false;
  Timer? _closeTimer;

  @override
  void dispose() {
    _closeTimer?.cancel();
    super.dispose();
  }

  void _logWorn(BuildContext context, ClothingItem liveItem) {
    if (_stamped) return;
    HapticFeedback.mediumImpact();
    context.read<WardrobeProvider>().incrementWorn(liveItem);
    setState(() => _stamped = true);
    _closeTimer = Timer(const Duration(milliseconds: 850), () {
      if (mounted && Navigator.of(context).canPop()) {
        Navigator.of(context).pop();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final provider = context.watch<WardrobeProvider>();
    final liveItem = provider.allItems.firstWhere(
      (i) => i.uid == widget.item.uid,
      orElse: () => widget.item,
    );
    final surface = Theme.of(context).cardTheme.color ?? cs.surface;
    final catLabel = context.locTaxonomy(liveItem.category);
    final eyebrow = liveItem.isWishlist
        ? '${context.isEn ? catLabel.toUpperCase() : GardropTypography.toUpperTr(catLabel)} · WISHLIST'
        : '${context.isEn ? catLabel.toUpperCase() : GardropTypography.toUpperTr(catLabel)} · ${context.l10n.commonWornTimesUpper(liveItem.timesWorn)}';

    final cpw = (!liveItem.isWishlist &&
            liveItem.price != null &&
            liveItem.price! > 0 &&
            liveItem.timesWorn > 0)
        ? liveItem.price! / liveItem.timesWorn
        : null;
    final metaLine = [
      if (liveItem.price != null)
        formatCurrency(liveItem.price!, isEnglish: context.isEn),
      if (cpw != null)
        context.l10n.detailPerWearShort(
          formatCurrency(cpw, isEnglish: context.isEn),
        ),
      if (liveItem.price == null && liveItem.subCategory != null)
        context.locTaxonomy(liveItem.subCategory!),
    ].join(' · ');

    return BackdropFilter(
      filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
      child: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
            child: Material(
              color: Colors.transparent,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 344),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                  // Garment Preview Card
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: surface,
                      borderRadius: BorderRadius.circular(GardropRadii.folio),
                      border: Border.all(color: cs.outlineVariant),
                    ),
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        Row(
                          children: [
                            SizedBox(
                              width: 68,
                              height: 80,
                              child: GardropStudioWell(
                                radius: GardropRadii.gallery,
                                padding: const EdgeInsets.all(6),
                                child: ServerImage(
                                  imagePath: liveItem.imagePath,
                                  thumbnail: true,
                                  fit: BoxFit.contain,
                                ),
                              ),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    eyebrow,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: GardropTypography.eyebrow(
                                      context,
                                      fontSize: 9.5,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    liveItem.name,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: GardropTypography.italicEditorial(
                                      context,
                                      fontSize: 20,
                                    ),
                                  ),
                                  if (metaLine.isNotEmpty) ...[
                                    const SizedBox(height: 4),
                                    Text(
                                      metaLine,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodySmall
                                          ?.copyWith(color: cs.onSurfaceVariant),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ],
                        ),
                        WornInkStamp(visible: _stamped),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),

                  // Hairline Atelier Action Sheet
                  Container(
                    clipBehavior: Clip.antiAlias,
                    decoration: BoxDecoration(
                      color: surface,
                      borderRadius: BorderRadius.circular(GardropRadii.folio),
                      border: Border.all(color: cs.outlineVariant),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _PeekActionRow(
                          index: '01',
                          label: context.l10n.peekBuildOutfit,
                          trailing: Icon(
                            LucideIcons.arrowRight,
                            size: 16,
                            color: cs.onSurfaceVariant,
                          ),
                          onTap: () {
                            final nav = Navigator.of(
                              context,
                              rootNavigator: true,
                            );
                            nav.pop();
                            nav.push(
                              MaterialPageRoute(
                                builder: (_) => SmartSuggestScreen(
                                  pinnedItem: liveItem,
                                  wishlistMode: liveItem.isWishlist,
                                ),
                              ),
                            );
                          },
                        ),
                        const AtelierHairlineRule(),
                        if (liveItem.isWishlist)
                          _PeekActionRow(
                            index: '02',
                            label: context.l10n.peekTryOutfit,
                            trailing: Icon(
                              LucideIcons.arrowRight,
                              size: 16,
                              color: cs.onSurfaceVariant,
                            ),
                            onTap: () {
                              final nav = Navigator.of(
                                context,
                                rootNavigator: true,
                              );
                              nav.pop();
                              nav.push(
                                MaterialPageRoute(
                                  builder: (_) => CreateOutfitScreen(
                                    initialItemUid: liveItem.uid,
                                    showRatingPicker: true,
                                  ),
                                ),
                              );
                            },
                          )
                        else
                          _PeekActionRow(
                            index: '02',
                            label: context.l10n.commonLogWornToday,
                            trailing: Text(
                              _stamped
                                  ? context.l10n.commonSaved
                                  : context.l10n.peekStamp,
                              style: GardropTypography.eyebrow(
                                context,
                                fontSize: 9.5,
                                color: _stamped
                                    ? GardropColors.success(context)
                                    : cs.secondary,
                              ),
                            ),
                            onTap: () => _logWorn(context, liveItem),
                          ),
                        const AtelierHairlineRule(),
                        _PeekActionRow(
                          index: '03',
                          label: liveItem.isFavorite
                              ? context.l10n.peekUnfav
                              : context.l10n.peekFav,
                          trailing: Icon(
                            liveItem.isFavorite
                                ? Icons.favorite_rounded
                                : Icons.favorite_border_rounded,
                            size: 18,
                            color: liveItem.isFavorite
                                ? GardropColors.darkError
                                : cs.onSurfaceVariant,
                          ),
                          onTap: () {
                            HapticFeedback.lightImpact();
                            provider.toggleFavorite(liveItem);
                          },
                        ),
                        const AtelierHairlineRule(),
                        _PeekActionRow(
                          index: '04',
                          label: context.l10n.commonEdit,
                          trailing: Icon(
                            LucideIcons.arrowRight,
                            size: 16,
                            color: cs.onSurfaceVariant,
                          ),
                          onTap: () {
                            final nav = Navigator.of(
                              context,
                              rootNavigator: true,
                            );
                            nav.pop();
                            nav.push(
                              MaterialPageRoute(
                                builder: (_) => EditItemScreen(item: liveItem),
                              ),
                            );
                          },
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
    );
  }
}

class _PeekActionRow extends StatelessWidget {
  final String index;
  final String label;
  final Widget trailing;
  final VoidCallback onTap;

  const _PeekActionRow({
    required this.index,
    required this.label,
    required this.trailing,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          children: [
            Text(
              index,
              style: GardropTypography.eyebrow(
                context,
                fontSize: 10,
                color: cs.secondary,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w500,
                  color: cs.onSurface,
                ),
              ),
            ),
            trailing,
          ],
        ),
      ),
    );
  }
}
