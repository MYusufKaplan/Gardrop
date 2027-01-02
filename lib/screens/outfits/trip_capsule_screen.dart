import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../../design_system/gardrop_components.dart';
import '../../design_system/gardrop_theme.dart';
import '../../l10n/l10n_helper.dart';
import '../../providers/outfit_provider.dart';
import '../../providers/profile_provider.dart';
import '../../providers/wardrobe_provider.dart';
import '../../services/analytics_service.dart';
import '../../services/trip_capsule_service.dart';
import '../../widgets/outfit_collage.dart';
import '../../widgets/server_image.dart';
import 'outfit_detail_screen.dart';

/// Atelier Archive Trip Capsule Packing Builder (zero AI cost).
class TripCapsuleScreen extends StatefulWidget {
  const TripCapsuleScreen({super.key});

  @override
  State<TripCapsuleScreen> createState() => _TripCapsuleScreenState();
}

class _TripCapsuleScreenState extends State<TripCapsuleScreen> {
  static const _seasons = ['İlkbahar', 'Yaz', 'Sonbahar', 'Kış'];
  static const _occasions = ['Karışık', 'Tatil', 'İş', 'Günlük'];

  int _days = 4;
  String _season = 'Sonbahar';
  String _occasion = 'Karışık';
  bool _hijabiMode = false;
  int _tabIndex = 0; // 0: Valiz Listesi, 1: Günlük Plan
  final Set<String> _packedUids = {};

  @override
  void initState() {
    super.initState();
    _season = _currentSeason(DateTime.now().month);
    _hijabiMode = context.read<ProfileProvider>().hijabiMode;
    AnalyticsService.logEvent(
      'trip_capsule_generated',
      category: 'outfit',
      params: {'days': _days, 'season': _season},
    );
  }

  static String _currentSeason(int month) {
    if (month >= 3 && month <= 5) return 'İlkbahar';
    if (month >= 6 && month <= 8) return 'Yaz';
    if (month >= 9 && month <= 11) return 'Sonbahar';
    return 'Kış';
  }

  Future<void> _saveDayLook(TripDayLook look) async {
    final name = context.l10n.tripOutfitName(look.day);
    final created = await context.read<OutfitProvider>().createOutfit(
      name: name,
      clothingItemUids: look.pieces.map((e) => e.uid).toList(),
      season: _season,
      occasion: _occasion == 'Karışık' ? 'Tatil' : _occasion,
    );
    AnalyticsService.logEvent('trip_capsule_day_saved', category: 'outfit');
    if (!mounted) return;
    HapticFeedback.lightImpact();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(context.l10n.commonSavedToOutfits(name)),
        action: SnackBarAction(
          label: context.l10n.commonView,
          onPressed: () {
            Navigator.of(context, rootNavigator: true).push(
              MaterialPageRoute(
                settings: const RouteSettings(name: 'outfit_detail'),
                builder: (_) => OutfitDetailScreen(outfit: created),
              ),
            );
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final isMen = context.watch<ProfileProvider>().isMen;
    final wardrobe = context.watch<WardrobeProvider>();
    final outfits = context.watch<OutfitProvider>();

    final plan = TripCapsuleService.generate(
      ownedItems: wardrobe.ownedItems,
      days: _days,
      season: _season,
      occasion: _occasion == 'Karışık' ? null : _occasion,
      hijabiMode: !isMen && _hijabiMode,
      ratedOutfits: outfits.allOutfits,
    );

    final packedCount = plan.packedItems
        .where((i) => _packedUids.contains(i.uid))
        .length;
    final totalCount = plan.packedItems.length;
    final progress = totalCount > 0 ? packedCount / totalCount : 0.0;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          context.l10n.tripTitle,
          style: GardropTypography.editorial(
            context,
            fontSize: 22,
            fontWeight: FontWeight.w500,
          ),
        ),
        actions: [
          if (!isMen)
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: InkWell(
                borderRadius: BorderRadius.circular(GardropRadii.chip),
                onTap: () {
                  HapticFeedback.selectionClick();
                  setState(() => _hijabiMode = !_hijabiMode);
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: _hijabiMode
                        ? cs.secondary.withValues(alpha: 0.14)
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(GardropRadii.chip),
                    border: Border.all(
                      color: _hijabiMode ? cs.secondary : cs.outlineVariant,
                    ),
                  ),
                  child: Text(
                    context.l10n.commonHijabi,
                    style: tt.labelSmall?.copyWith(
                      color: _hijabiMode ? cs.secondary : cs.onSurfaceVariant,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
      body: Column(
        children: [
          // Compact hairline controls
          Container(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
            decoration: BoxDecoration(
              border: Border(
                bottom: BorderSide(color: cs.outlineVariant, width: 1),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      context.l10n.tripDaysUpper,
                      style: GardropTypography.eyebrow(context, fontSize: 9),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [2, 3, 4, 5, 6, 7].map((d) {
                            final active = _days == d;
                            return Padding(
                              padding: const EdgeInsets.only(right: 6),
                              child: InkWell(
                                borderRadius: BorderRadius.circular(6),
                                onTap: () {
                                  HapticFeedback.selectionClick();
                                  setState(() => _days = d);
                                },
                                child: Container(
                                  width: 34,
                                  height: 28,
                                  alignment: Alignment.center,
                                  decoration: BoxDecoration(
                                    color: active
                                        ? cs.onSurface
                                        : Colors.transparent,
                                    borderRadius: BorderRadius.circular(6),
                                    border: Border.all(
                                      color: active
                                          ? cs.onSurface
                                          : cs.outlineVariant,
                                    ),
                                  ),
                                  child: Text(
                                    '$d',
                                    style: tt.labelSmall?.copyWith(
                                      color: active
                                          ? cs.surface
                                          : cs.onSurfaceVariant,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            for (final s in _seasons)
                              Padding(
                                padding: const EdgeInsets.only(right: 6),
                                child: _MiniToggleChip(
                                  label: context.locTaxonomy(s),
                                  selected: _season == s,
                                  onTap: () => setState(() => _season = s),
                                ),
                              ),
                            Container(
                              width: 1,
                              height: 18,
                              margin: const EdgeInsets.symmetric(horizontal: 6),
                              color: cs.outlineVariant,
                            ),
                            for (final o in _occasions)
                              Padding(
                                padding: const EdgeInsets.only(right: 6),
                                child: _MiniToggleChip(
                                  label: o == 'Karışık'
                                      ? context.l10n.tripMixed
                                      : context.locTaxonomy(o),
                                  selected: _occasion == o,
                                  onTap: () => setState(() => _occasion = o),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          if (totalCount == 0)
            Expanded(
              child: GardropEmptyState(
                icon: LucideIcons.briefcase,
                iconColor: cs.secondary,
                title: context.l10n.tripEmptyTitle,
                message: context.l10n.tripEmptyMsg,
                primaryAction: OutlinedButton(
                  onPressed: () => Navigator.maybePop(context),
                  child: Text(context.l10n.commonGoBack),
                ),
              ),
            )
          else ...[
            // Editorial summary strip with packing progress
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          context.l10n.tripSummaryUpper(totalCount, _days),
                          style: GardropTypography.eyebrow(context),
                        ),
                      ),
                      Text(
                        context.l10n.tripReadyUpper((progress * 100).round()),
                        style: GardropTypography.eyebrow(
                          context,
                          color: cs.secondary,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(2),
                    child: LinearProgressIndicator(
                      value: progress,
                      minHeight: 3,
                      backgroundColor: cs.outlineVariant.withValues(alpha: 0.5),
                      color: cs.secondary,
                    ),
                  ),
                ],
              ),
            ),

            AtelierTabRow<int>(
              selected: _tabIndex,
              onChanged: (v) => setState(() => _tabIndex = v),
              segments: [
                (
                  value: 0,
                  label: context.l10n.tripTabPacking,
                  count: totalCount,
                ),
                (
                  value: 1,
                  label: context.l10n.tripTabDaily,
                  count: plan.dayLooks.length,
                ),
              ],
            ),

            Expanded(
              child: _tabIndex == 0
                  ? ListView.builder(
                      padding: EdgeInsets.fromLTRB(
                        16,
                        4,
                        16,
                        24 + MediaQuery.paddingOf(context).bottom,
                      ),
                      itemCount: plan.packedItems.length,
                      itemBuilder: (context, idx) {
                        final item = plan.packedItems[idx];
                        final checked = _packedUids.contains(item.uid);
                        return InkWell(
                          onTap: () {
                            HapticFeedback.selectionClick();
                            setState(() {
                              if (checked) {
                                _packedUids.remove(item.uid);
                              } else {
                                _packedUids.add(item.uid);
                              }
                            });
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 10),
                            decoration: BoxDecoration(
                              border: Border(
                                bottom: BorderSide(color: cs.outlineVariant),
                              ),
                            ),
                            child: Row(
                              children: [
                                SizedBox(
                                  width: 40,
                                  height: 48,
                                  child: GardropStudioWell(
                                    radius: 4,
                                    padding: const EdgeInsets.all(3),
                                    child: Opacity(
                                      opacity: checked ? 0.45 : 1.0,
                                      child: ServerImage(
                                        imagePath: item.imagePath,
                                        thumbnail: true,
                                        fit: BoxFit.contain,
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        item.name,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: tt.bodyMedium?.copyWith(
                                          fontWeight: FontWeight.w600,
                                          decoration: checked
                                              ? TextDecoration.lineThrough
                                              : null,
                                          color: checked
                                              ? cs.onSurfaceVariant
                                              : cs.onSurface,
                                        ),
                                      ),
                                      Text(
                                        context.locTaxonomy(
                                          item.subCategory ?? item.category,
                                        ),
                                        style: tt.bodySmall?.copyWith(
                                          color: cs.onSurfaceVariant,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Container(
                                  width: 24,
                                  height: 24,
                                  decoration: BoxDecoration(
                                    color: checked
                                        ? cs.onSurface
                                        : Colors.transparent,
                                    borderRadius: BorderRadius.circular(5),
                                    border: Border.all(
                                      color: checked
                                          ? cs.onSurface
                                          : cs.outlineVariant,
                                    ),
                                  ),
                                  child: checked
                                      ? Icon(
                                          LucideIcons.check,
                                          size: 14,
                                          color: cs.surface,
                                        )
                                      : null,
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    )
                  : ListView.builder(
                      padding: EdgeInsets.fromLTRB(
                        16,
                        12,
                        16,
                        24 + MediaQuery.paddingOf(context).bottom,
                      ),
                      itemCount: plan.dayLooks.length,
                      itemBuilder: (context, idx) {
                        final look = plan.dayLooks[idx];
                        final scoreColor = look.score >= 70
                            ? GardropColors.success(context)
                            : look.score >= 50
                            ? GardropColors.warning(context)
                            : cs.error;
                        return Container(
                          margin: const EdgeInsets.only(bottom: 14),
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: Theme.of(context).cardTheme.color,
                            borderRadius: BorderRadius.circular(
                              GardropRadii.card,
                            ),
                            border: Border.all(color: cs.outlineVariant),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Row(
                                children: [
                                  Text(
                                    context.l10n.tripDayUpper(
                                      '${look.day}'.padLeft(2, '0'),
                                    ),
                                    style: GardropTypography.eyebrow(
                                      context,
                                      color: cs.secondary,
                                    ),
                                  ),
                                  const Spacer(),
                                  Text(
                                    '${look.score}/100',
                                    style: GardropTypography.eyebrow(
                                      context,
                                      color: scoreColor,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              SizedBox(
                                height: 158,
                                child: GardropStudioWell(
                                  radius: GardropRadii.gallery,
                                  padding: const EdgeInsets.all(6),
                                  child: OutfitCollage(
                                    items: look.pieces,
                                    height: null,
                                    showLabels: false,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 10),
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      look.pieces
                                          .map((e) => e.name)
                                          .take(3)
                                          .join(' · '),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: tt.bodySmall?.copyWith(
                                        color: cs.onSurfaceVariant,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  TextButton(
                                    onPressed: () => _saveDayLook(look),
                                    child: Text(context.l10n.commonSave),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        );
                      },
                    ),
            ),
          ],
        ],
      ),
    );
  }
}

class _MiniToggleChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _MiniToggleChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    return InkWell(
      borderRadius: BorderRadius.circular(6),
      onTap: () {
        HapticFeedback.selectionClick();
        onTap();
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: selected
              ? cs.secondary.withValues(alpha: 0.14)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(
            color: selected ? cs.secondary : cs.outlineVariant,
          ),
        ),
        child: Text(
          label,
          style: tt.labelSmall?.copyWith(
            color: selected ? cs.secondary : cs.onSurfaceVariant,
            fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
          ),
        ),
      ),
    );
  }
}
