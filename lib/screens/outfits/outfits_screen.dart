import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../../constants/categories.dart';
import '../../design_system/gardrop_components.dart';
import '../../design_system/gardrop_theme.dart';
import '../../models/clothing_item.dart';
import '../../models/outfit.dart';
import '../../providers/billing_provider.dart';
import '../../providers/outfit_provider.dart';
import '../../providers/wardrobe_provider.dart';
import '../../services/api_service.dart';
import '../../widgets/billing/billing_prompt_helper.dart';
import '../../widgets/billing/credit_badge.dart';
import '../../widgets/mannequin_preview_dialog.dart';
import '../../widgets/outfit_collage.dart';
import '../../widgets/server_image.dart';
import '../../widgets/skeleton_grid.dart';
import 'calendar_tab.dart';
import 'create_outfit_screen.dart';
import 'outfit_detail_screen.dart';
import 'outfit_reel_screen.dart';

class OutfitsScreen extends StatefulWidget {
  const OutfitsScreen({super.key});

  @override
  State<OutfitsScreen> createState() => _OutfitsScreenState();
}

class _OutfitsScreenState extends State<OutfitsScreen> {
  int _tabIndex = 0; // 0: Lookbook, 1: Takvim

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final provider = context.watch<OutfitProvider>();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Kombinler'),
        actions: [
          IconButton(
            icon: const Icon(LucideIcons.shuffle, size: 19),
            tooltip: 'Kombin Karıştırıcı',
            onPressed: () {
              Navigator.of(context, rootNavigator: true).push(
                MaterialPageRoute(builder: (_) => const OutfitReelScreen()),
              );
            },
          ),
          Stack(
            alignment: Alignment.center,
            children: [
              IconButton(
                icon: const Icon(LucideIcons.slidersHorizontal, size: 19),
                tooltip: 'Filtrele',
                onPressed: () => _showFilterSheet(context),
              ),
              if (provider.hasActiveFilters)
                Positioned(
                  top: 10,
                  right: 10,
                  child: Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: cs.secondary,
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.only(right: 6),
            child: FilledButton.tonalIcon(
              style: FilledButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                visualDensity: VisualDensity.compact,
                minimumSize: const Size(0, 34),
              ),
              onPressed: () {
                Navigator.of(context, rootNavigator: true).push(
                  MaterialPageRoute(
                    builder: (_) => const CreateOutfitScreen(),
                  ),
                );
              },
              icon: const Icon(LucideIcons.plus, size: 15),
              label: const Text('Yeni', style: TextStyle(fontSize: 12.5)),
            ),
          ),
          const GardropSettingsAvatarButton(),
        ],
      ),
      body: Column(
        children: [
          AtelierTabRow<int>(
            selected: _tabIndex,
            onChanged: (v) => setState(() => _tabIndex = v),
            segments: const [
              (value: 0, label: 'Lookbook', count: null),
              (value: 1, label: 'Takvim', count: null),
            ],
          ),
          Expanded(
            child: _tabIndex == 0
                ? const Column(
                    children: [
                      _FolderChips(),
                      Expanded(child: _OutfitList()),
                    ],
                  )
                : const CalendarTab(),
          ),
        ],
      ),
    );
  }

  void _showFilterSheet(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (_) => const _OutfitFilterSheet(),
    );
  }
}

class _OutfitFilterSheet extends StatelessWidget {
  const _OutfitFilterSheet();

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<OutfitProvider>();
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text('Kombin Filtreleri', style: tt.titleMedium),
                const Spacer(),
                if (provider.hasActiveFilters)
                  TextButton(
                    onPressed: provider.clearFilters,
                    child: const Text('Temizle'),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Sadece Favoriler'),
              value: provider.showFavoritesOnly,
              onChanged: provider.setShowFavoritesOnly,
            ),
            const SizedBox(height: 8),
            Text('Kullanım', style: tt.labelLarge?.copyWith(color: cs.onSurfaceVariant)),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                ChoiceChip(
                  label: const Text('Hepsi'),
                  showCheckmark: false,
                  selected: provider.filterOccasion == null,
                  onSelected: (_) => provider.setFilterOccasion(null),
                ),
                ...Occasions.all.map(
                  (o) => ChoiceChip(
                    label: Text(o),
                    showCheckmark: false,
                    selected: provider.filterOccasion == o,
                    onSelected: (_) => provider.setFilterOccasion(
                      provider.filterOccasion == o ? null : o,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Text('Mevsim', style: tt.labelLarge?.copyWith(color: cs.onSurfaceVariant)),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                ChoiceChip(
                  label: const Text('Hepsi'),
                  showCheckmark: false,
                  selected: provider.filterSeason == null,
                  onSelected: (_) => provider.setFilterSeason(null),
                ),
                ...Seasons.all.map(
                  (s) => ChoiceChip(
                    label: Text(s),
                    showCheckmark: false,
                    selected: provider.filterSeason == s,
                    onSelected: (_) => provider.setFilterSeason(
                      provider.filterSeason == s ? null : s,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Uygula'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FolderChips extends StatefulWidget {
  const _FolderChips();

  @override
  State<_FolderChips> createState() => _FolderChipsState();
}

class _FolderChipsState extends State<_FolderChips> {
  bool _organizing = false;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final outfitProvider = context.watch<OutfitProvider>();
    final wishlistUids = context.watch<WardrobeProvider>().wishlistUids;
    final folders = outfitProvider.foldersFor(wishlistUids);
    final hasUnfoldered = outfitProvider
        .allRegularOutfits(wishlistUids)
        .any((o) => o.folder == null || o.folder!.trim().isEmpty);

    if (folders.isEmpty && !hasUnfoldered) {
      return const SizedBox.shrink();
    }

    return AtelierCategoryRail(
      selected: outfitProvider.filterFolder,
      onSelected: outfitProvider.setFilterFolder,
      items: [
        (value: null, label: 'Tümü', onLongPress: null),
        for (final folder in folders)
          (
            value: folder,
            label: folder,
            onLongPress: () => _renameFolderDialog(context, folder),
          ),
      ],
      trailing: hasUnfoldered
          ? InkWell(
              onTap: _organizing ? null : _organizeWithAi,
              child: Padding(
                padding: const EdgeInsets.only(bottom: 3),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (_organizing)
                      SizedBox(
                        width: 11,
                        height: 11,
                        child: CircularProgressIndicator(
                          strokeWidth: 1.8,
                          color: cs.secondary,
                        ),
                      )
                    else
                      Icon(
                        LucideIcons.sparkles,
                        size: 12,
                        color: cs.secondary,
                      ),
                    const SizedBox(width: 4),
                    Text(
                      _organizing ? 'Klasörleniyor...' : 'AI Klasörle',
                      style: GardropTypography.eyebrow(
                        context,
                        fontSize: 9.5,
                        color: cs.secondary,
                      ).copyWith(letterSpacing: 0.7),
                    ),
                    Builder(
                      builder: (ctx) {
                        final b = BillingProvider.maybeOf(ctx);
                        if (b == null || b.isPlus) {
                          return const SizedBox.shrink();
                        }
                        return const Padding(
                          padding: EdgeInsets.only(left: 5),
                          child: PlusPill(),
                        );
                      },
                    ),
                  ],
                ),
              ),
            )
          : null,
    );
  }

  Future<void> _organizeWithAi() async {
    setState(() => _organizing = true);
    try {
      final res = await ApiService.organizeFolders();
      if (!mounted) return;
      await context.read<OutfitProvider>().loadOutfits();
      if (!mounted) return;
      final updated = (res['updated'] as num?)?.toInt() ?? 0;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            updated > 0
                ? '$updated kombin klasörlere yerleştirildi (ad değiştirmek için basılı tut)'
                : 'Klasörlenecek yeni kombin bulunamadı',
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      if (!handleBillingException(context, e)) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Klasörleme hatası: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _organizing = false);
    }
  }

  Future<void> _renameFolderDialog(BuildContext context, String oldName) async {
    final controller = TextEditingController(text: oldName);
    final newName = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Klasörü Yeniden Adlandır'),
        content: TextField(
          controller: controller,
          decoration: const InputDecoration(labelText: 'Yeni klasör adı'),
          autofocus: true,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('İptal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, controller.text.trim()),
            child: const Text('Kaydet'),
          ),
        ],
      ),
    );
    WidgetsBinding.instance.addPostFrameCallback((_) => controller.dispose());
    if (newName != null &&
        newName.isNotEmpty &&
        newName != oldName &&
        context.mounted) {
      await context.read<OutfitProvider>().renameFolder(oldName, newName);
    }
  }
}

class _OutfitList extends StatelessWidget {
  const _OutfitList();

  @override
  Widget build(BuildContext context) {
    final wardrobeProvider = context.watch<WardrobeProvider>();
    final outfitProvider = context.watch<OutfitProvider>();
    if (outfitProvider.isLoading) {
      return const SkeletonGrid(
        itemCount: 6,
        crossAxisCount: 2,
        childAspectRatio: 0.56,
        padding: EdgeInsets.fromLTRB(16, 8, 16, 20),
      );
    }
    final outfits = outfitProvider.regularOutfits(
      wardrobeProvider.wishlistUids,
    );

    if (outfits.isEmpty) {
      final hasFilters = outfitProvider.hasActiveFilters;
      return RefreshIndicator(
        onRefresh: outfitProvider.loadOutfits,
        child: LayoutBuilder(
          builder: (context, constraints) => SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            child: SizedBox(
              height: constraints.maxHeight,
              child: GardropEmptyState(
                icon: hasFilters ? LucideIcons.filterX : LucideIcons.layers,
                title: hasFilters
                    ? 'Filtrelerle eşleşen kombin yok'
                    : 'Henüz kayıtlı kombinin yok',
                message: hasFilters
                    ? 'Filtreleri değiştirerek yeniden deneyebilirsin'
                    : 'İlk kombinini oluştur ya da bugünkü havaya göre birlikte birkaç fikir çıkaralım',
                primaryAction: hasFilters
                    ? OutlinedButton(
                        onPressed: outfitProvider.clearFilters,
                        child: const Text('Filtreleri Temizle'),
                      )
                    : FilledButton.icon(
                        onPressed: () {
                          Navigator.of(context, rootNavigator: true).push(
                            MaterialPageRoute(
                              builder: (_) => const CreateOutfitScreen(),
                            ),
                          );
                        },
                        icon: const Icon(LucideIcons.plus, size: 17),
                        label: const Text('İlk Kombinini Oluştur'),
                      ),
              ),
            ),
          ),
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: outfitProvider.loadOutfits,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final w = constraints.maxWidth;
          final crossAxisCount = w >= 1100
              ? 5
              : w >= 840
              ? 4
              : w >= 600
              ? 3
              : 2;
          return GridView.builder(
            padding: EdgeInsets.fromLTRB(
              16,
              8,
              16,
              96 + MediaQuery.paddingOf(context).bottom,
            ),
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: crossAxisCount,
              childAspectRatio: 0.56,
              crossAxisSpacing: 11,
              mainAxisSpacing: 16,
            ),
            itemCount: outfits.length,
            itemBuilder: (context, index) {
              final outfit = outfits[index];
              final items = wardrobeProvider.getItemsByUids(
                outfit.clothingItemUids,
              );
              return _OutfitCard(outfit: outfit, items: items);
            },
          );
        },
      ),
    );
  }
}

class _OutfitCard extends StatefulWidget {
  final Outfit outfit;
  final List<ClothingItem> items;

  const _OutfitCard({required this.outfit, required this.items});

  @override
  State<_OutfitCard> createState() => _OutfitCardState();
}

class _OutfitCardState extends State<_OutfitCard> {
  bool _preferLayout = false;

  Future<void> _regenerateMannequin() async {
    final ok = await confirmCreditAction(
      context,
      credits: 2,
      actionLabel: 'Bu kombinin manken fotoğrafı yeniden oluşturulacak.',
    );
    if (!ok || !mounted) return;
    final approved = await showMannequinPreviewDialog(
      context,
      pieces: widget.items,
      occasion: widget.outfit.occasion,
      season: widget.outfit.season,
    );
    if (approved != null && mounted) {
      await context.read<OutfitProvider>().setMannequinImage(
        widget.outfit,
        approved,
      );
      if (mounted) {
        setState(() => _preferLayout = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final outfit = widget.outfit;
    final items = widget.items;
    final hasMannequin =
        outfit.mannequinImagePath != null &&
        outfit.mannequinImagePath!.isNotEmpty;
    final showingMannequin = hasMannequin && !_preferLayout;

    final meta = [
      if (outfit.folder != null && outfit.folder!.isNotEmpty) outfit.folder!,
      if (outfit.occasion != null) outfit.occasion!,
      if (outfit.season != null) outfit.season!,
    ].join(' • ');

    return InkWell(
      borderRadius: BorderRadius.circular(GardropRadii.gallery),
      onTap: () {
        Navigator.of(context, rootNavigator: true).push(
          MaterialPageRoute(
            builder: (_) => OutfitDetailScreen(outfit: outfit),
          ),
        );
      },
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: Hero(
              tag: 'outfit-${outfit.id ?? outfit.uid}',
              child: ClipRRect(
                borderRadius: BorderRadius.circular(GardropRadii.gallery),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    AnimatedSwitcher(
                      duration: const Duration(milliseconds: 360),
                      switchInCurve: Curves.easeOutCubic,
                      switchOutCurve: Curves.easeInCubic,
                      transitionBuilder: (child, animation) {
                        return AnimatedBuilder(
                          animation: animation,
                          child: child,
                          builder: (context, child) {
                            final angle = (1.0 - animation.value) * 0.42;
                            return FadeTransition(
                              opacity: animation,
                              child: Transform(
                                alignment: Alignment.center,
                                transform: Matrix4.identity()
                                  ..setEntry(3, 2, 0.0012)
                                  ..rotateY(angle),
                                child: child,
                              ),
                            );
                          },
                        );
                      },
                      child: showingMannequin
                          ? KeyedSubtree(
                              key: const ValueKey('card-mannequin'),
                              child: Container(
                                color: GardropStudioWell.defaultColor(context),
                                child: ServerImage(
                                  imagePath: outfit.mannequinImagePath!,
                                  thumbnail: true,
                                  fit: BoxFit.cover,
                                ),
                              ),
                            )
                          : KeyedSubtree(
                              key: const ValueKey('card-collage'),
                              child: OutfitCollage(items: items, height: null),
                            ),
                    ),
                    if (hasMannequin)
                      Positioned(
                        top: 7,
                        left: 7,
                        child: GardropFrostedIconButton(
                          size: 30,
                          iconSize: 14,
                          icon: showingMannequin
                              ? LucideIcons.layoutGrid
                              : LucideIcons.shirt,
                          tooltip: showingMannequin
                              ? 'Kolaj görünümüne geç'
                              : 'Manken görünümüne geç',
                          onPressed: () {
                            HapticFeedback.selectionClick();
                            setState(() => _preferLayout = !_preferLayout);
                          },
                        ),
                      ),
                    if (showingMannequin)
                      Positioned(
                        top: 7,
                        right: 7,
                        child: GardropFrostedIconButton(
                          size: 30,
                          iconSize: 13,
                          icon: LucideIcons.refreshCw,
                          tooltip: 'Mankeni Yeniden Oluştur',
                          onPressed: _regenerateMannequin,
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(2, 7, 2, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        outfit.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          fontWeight: FontWeight.w600,
                          fontSize: 12.5,
                          color: cs.onSurface,
                        ),
                      ),
                    ),
                    if (outfit.isFavorite)
                      const Padding(
                        padding: EdgeInsets.only(left: 4),
                        child: Icon(
                          Icons.favorite_rounded,
                          color: Color(0xFFE06C6C),
                          size: 13,
                        ),
                      ),
                  ],
                ),
                if (meta.isNotEmpty || outfit.rating > 0) ...[
                  const SizedBox(height: 2),
                  Row(
                    children: [
                      if (meta.isNotEmpty)
                        Expanded(
                          child: Text(
                            meta,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.labelSmall
                                ?.copyWith(color: cs.onSurfaceVariant),
                          ),
                        )
                      else
                        const Spacer(),
                      if (outfit.rating > 0) ...[
                        const Icon(
                          Icons.star_rounded,
                          size: 12.5,
                          color: Color(0xFFC2A679),
                        ),
                        const SizedBox(width: 2),
                        Text(
                          '${outfit.rating}',
                          style: Theme.of(context).textTheme.labelSmall
                              ?.copyWith(
                                color: cs.onSurfaceVariant,
                                fontWeight: FontWeight.w600,
                              ),
                        ),
                      ],
                    ],
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
