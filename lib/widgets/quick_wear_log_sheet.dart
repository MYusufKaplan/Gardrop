import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../design_system/gardrop_theme.dart';
import '../l10n/l10n_helper.dart';
import '../models/outfit.dart';
import '../providers/calendar_provider.dart';
import '../providers/outfit_provider.dart';
import '../providers/wardrobe_provider.dart';
import '../services/analytics_service.dart';
import 'outfit_collage.dart';
import 'server_image.dart';

/// #23 "Bugün Giydim" hızlı kayıt bottom sheet.
Future<void> showQuickWearLogSheet(
  BuildContext context, {
  DateTime? targetDate,
}) {
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => _QuickWearLogSheet(
      targetDate: targetDate ?? DateTime.now(),
    ),
  );
}

class _QuickWearLogSheet extends StatefulWidget {
  final DateTime targetDate;

  const _QuickWearLogSheet({required this.targetDate});

  @override
  State<_QuickWearLogSheet> createState() => _QuickWearLogSheetState();
}

class _QuickWearLogSheetState extends State<_QuickWearLogSheet> {
  final Set<String> _pickedUids = {};
  bool _saving = false;

  Future<void> _logSavedOutfit(Outfit outfit) async {
    setState(() => _saving = true);
    HapticFeedback.mediumImpact();
    final calendar = context.read<CalendarProvider>();
    final outfitProvider = context.read<OutfitProvider>();
    final wardrobe = context.read<WardrobeProvider>();

    await calendar.logOutfitForDate(widget.targetDate, outfit.uid);
    await outfitProvider.incrementWorn(outfit);
    for (final uid in outfit.clothingItemUids) {
      final matches = wardrobe.getItemsByUids([uid]);
      if (matches.isNotEmpty) await wardrobe.incrementWorn(matches.first);
    }
    AnalyticsService.logEvent(
      'quick_wear_logged',
      category: 'engagement',
      params: {'mode': 'saved_outfit'},
    );

    if (!mounted) return;
    final msg = context.l10n.commonSavedNamed(outfit.name);
    Navigator.pop(context);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg)),
    );
  }

  Future<void> _logPickedPieces() async {
    if (_pickedUids.isEmpty) return;
    setState(() => _saving = true);
    HapticFeedback.mediumImpact();

    final outfitProvider = context.read<OutfitProvider>();
    final calendar = context.read<CalendarProvider>();
    final wardrobe = context.read<WardrobeProvider>();
    final d = widget.targetDate;

    final outfitName = context.l10n.wearLogOutfitName(d.day, d.month);
    final savedMsg = context.l10n.wearLogDailySaved;
    final created = await outfitProvider.createOutfit(
      name: outfitName,
      clothingItemUids: _pickedUids.toList(),
    );
    outfitProvider.autoNameIfDefault(created, userProvidedName: false);
    await calendar.logOutfitForDate(d, created.uid);
    await outfitProvider.incrementWorn(created);
    for (final uid in _pickedUids) {
      final matches = wardrobe.getItemsByUids([uid]);
      if (matches.isNotEmpty) await wardrobe.incrementWorn(matches.first);
    }
    AnalyticsService.logEvent(
      'quick_wear_logged',
      category: 'engagement',
      params: {'mode': 'quick_pick', 'piece_count': _pickedUids.length},
    );

    if (!mounted) return;
    Navigator.pop(context);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(savedMsg)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final outfitProvider = context.watch<OutfitProvider>();
    final wardrobe = context.watch<WardrobeProvider>();
    final calendar = context.watch<CalendarProvider>();
    final savedOutfits = outfitProvider.allRegularOutfits(wardrobe.wishlistUids);
    final owned = wardrobe.ownedItems;

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.72,
      minChildSize: 0.45,
      maxChildSize: 0.92,
      builder: (context, scrollController) {
        return DefaultTabController(
          length: 2,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: Row(
                  children: [
                    Icon(LucideIcons.calendarCheck, color: cs.primary, size: 20),
                    const SizedBox(width: 8),
                    Text(
                      context.l10n.wearLogTitle,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ],
                ),
              ),
              TabBar(
                tabs: [
                  Tab(text: context.l10n.wearLogSavedTab),
                  Tab(text: context.l10n.wearLogQuickTab),
                ],
              ),
              Expanded(
                child: TabBarView(
                  children: [
                    savedOutfits.isEmpty
                        ? Center(child: Text(context.l10n.wearLogNoSaved))
                        : ListView.builder(
                            controller: scrollController,
                            padding: const EdgeInsets.all(12),
                            itemCount: savedOutfits.length,
                            itemBuilder: (context, index) {
                              final o = savedOutfits[index];
                              final pieces = wardrobe.getItemsByUids(
                                o.clothingItemUids,
                              );
                              final repeated = calendar.recentlyWornMainPieces(
                                pieces,
                                outfitProvider.allOutfits,
                                referenceDate: widget.targetDate,
                              );
                              return Card(
                                margin: const EdgeInsets.only(bottom: 8),
                                child: ListTile(
                                  contentPadding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 4,
                                  ),
                                  leading: ClipRRect(
                                    borderRadius: BorderRadius.circular(8),
                                    child: SizedBox(
                                      width: 44,
                                      height: 58,
                                      child: (o.mannequinImagePath != null &&
                                              o.mannequinImagePath!.isNotEmpty)
                                          ? ServerImage(
                                              imagePath: o.mannequinImagePath!,
                                              fit: BoxFit.cover,
                                            )
                                          : OutfitCollage(
                                              items: pieces,
                                              height: 58,
                                            ),
                                    ),
                                  ),
                                  title: Text(
                                    o.name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  subtitle: repeated.isNotEmpty
                                      ? Text(
                                          context.l10n.calWornInDays(
                                            calendar.noRepeatDays,
                                            repeated.first.name,
                                          ),
                                          style: TextStyle(
                                            color: GardropColors.warning(context),
                                            fontSize: 11,
                                          ),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        )
                                      : Text(
                                          context.l10n.commonPiecesCount(
                                            pieces.length,
                                          ),
                                          style: TextStyle(
                                            color: cs.onSurfaceVariant,
                                            fontSize: 12,
                                          ),
                                        ),
                                  trailing: FilledButton.tonal(
                                    onPressed: _saving
                                        ? null
                                        : () => _logSavedOutfit(o),
                                    child: Text(context.l10n.stylistWoreToday),
                                  ),
                                ),
                              );
                            },
                          ),
                    Column(
                      children: [
                        Expanded(
                          child: GridView.builder(
                            padding: const EdgeInsets.all(12),
                            gridDelegate:
                                const SliverGridDelegateWithFixedCrossAxisCount(
                                  crossAxisCount: 3,
                                  childAspectRatio: 0.78,
                                  crossAxisSpacing: 8,
                                  mainAxisSpacing: 8,
                                ),
                            itemCount: owned.length,
                            itemBuilder: (context, index) {
                              final item = owned[index];
                              final selected = _pickedUids.contains(item.uid);
                              return GestureDetector(
                                onTap: () {
                                  HapticFeedback.selectionClick();
                                  setState(() {
                                    if (selected) {
                                      _pickedUids.remove(item.uid);
                                    } else {
                                      _pickedUids.add(item.uid);
                                    }
                                  });
                                },
                                child: Container(
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(
                                      color: selected
                                          ? cs.primary
                                          : cs.outlineVariant,
                                      width: selected ? 2.5 : 1,
                                    ),
                                  ),
                                  clipBehavior: Clip.antiAlias,
                                  child: Stack(
                                    fit: StackFit.expand,
                                    children: [
                                      ServerImage(
                                        imagePath: item.imagePath,
                                        fit: BoxFit.cover,
                                      ),
                                      if (selected)
                                        Positioned(
                                          top: 4,
                                          right: 4,
                                          child: CircleAvatar(
                                            radius: 11,
                                            backgroundColor: cs.primary,
                                            child: Icon(
                                              LucideIcons.check,
                                              size: 13,
                                              color: cs.onPrimary,
                                            ),
                                          ),
                                        ),
                                      Positioned(
                                        bottom: 0,
                                        left: 0,
                                        right: 0,
                                        child: Container(
                                          color: Colors.black.withValues(alpha: 0.62),
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 4,
                                            vertical: 2,
                                          ),
                                          child: Text(
                                            item.name,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              color: Colors.white,
                                              fontSize: 10,
                                            ),
                                            textAlign: TextAlign.center,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.all(12),
                          child: SizedBox(
                            width: double.infinity,
                            child: FilledButton.icon(
                              onPressed: (_saving || _pickedUids.isEmpty)
                                  ? null
                                  : _logPickedPieces,
                              icon: const Icon(LucideIcons.check, size: 18),
                              label: Text(
                                _pickedUids.isEmpty
                                    ? context.l10n.wearLogPickPrompt
                                    : context.l10n.wearLogSavePieces(
                                        _pickedUids.length,
                                      ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
