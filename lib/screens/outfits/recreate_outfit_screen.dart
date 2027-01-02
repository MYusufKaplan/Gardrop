import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../../design_system/gardrop_components.dart';
import '../../l10n/l10n_helper.dart';
import '../../models/clothing_item.dart';
import '../../providers/outfit_provider.dart';
import '../../providers/profile_provider.dart';
import '../../providers/wardrobe_provider.dart';
import '../../services/analytics_service.dart';
import '../../services/api_service.dart';
import '../../services/image_service.dart';
import '../../services/outfit_scoring_service.dart';
import '../../services/preference_learning_service.dart';
import '../../widgets/outfit_collage.dart';
import '../../widgets/server_image.dart';
import 'suggestion_detail_screen.dart';

class _RecreatedOutfit {
  final String title;
  final String reason;
  final int matchPercent;
  final List<ClothingItem> pieces;
  final String? occasion;
  final String? season;
  bool saved = false;

  _RecreatedOutfit({
    required this.title,
    required this.reason,
    required this.matchPercent,
    required this.pieces,
    this.occasion,
    this.season,
  });
}

/// #42 Herhangi bir kombin fotoğrafından kullanıcının kendi dolabıyla eşleştirme.
class RecreateOutfitScreen extends StatefulWidget {
  const RecreateOutfitScreen({super.key});

  @override
  State<RecreateOutfitScreen> createState() => _RecreateOutfitScreenState();
}

class _RecreateOutfitScreenState extends State<RecreateOutfitScreen> {
  String? _imagePath;
  bool _hijabiMode = false;
  bool _loading = false;
  String? _summary;
  List<_RecreatedOutfit> _results = [];

  Future<void> _pickAndAnalyze() async {
    final path = await ImageService.pickImageWithSource(context);
    if (path == null || !mounted) return;
    HapticFeedback.lightImpact();

    setState(() {
      _imagePath = path;
      _summary = null;
      _results = [];
    });
    await _analyze(path);
  }

  Future<void> _analyze(String path) async {
    final isMen = context.read<ProfileProvider>().isMen;
    setState(() => _loading = true);
    try {
      final res = await ApiService.recreateOutfitFromImage(
        imagePath: path,
        hijabiMode: isMen ? false : _hijabiMode,
      );
      if (!mounted) return;
      final wardrobe = context.read<WardrobeProvider>();
      final byUid = {for (final it in wardrobe.ownedItems) it.uid: it};

      final parsed = <_RecreatedOutfit>[];
      final list = res['outfits'] as List<dynamic>? ?? const [];
      for (final raw in list) {
        if (raw is! Map<String, dynamic>) continue;
        final uids = (raw['pieceUids'] as List<dynamic>? ?? const [])
            .map((e) => e.toString())
            .toList();
        final pieces = uids
            .map((u) => byUid[u])
            .whereType<ClothingItem>()
            .toList();
        if (pieces.length < 2) continue;
        parsed.add(
          _RecreatedOutfit(
            title:
                (raw['title'] as String?) ?? context.l10n.recreateDefaultTitle,
            reason: (raw['reason'] as String?) ?? '',
            matchPercent: (raw['matchPercent'] as num?)?.toInt() ?? 0,
            pieces: pieces,
            occasion: (raw['occasion'] as String?)?.isNotEmpty == true
                ? raw['occasion'] as String
                : null,
            season: (raw['season'] as String?)?.isNotEmpty == true
                ? raw['season'] as String
                : null,
          ),
        );
      }

      setState(() {
        _summary = res['summary'] as String?;
        _results = parsed;
      });
      AnalyticsService.logEvent(
        'recreate_outfit_analyzed',
        category: 'ai',
        params: {'result_count': parsed.length},
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.l10n.recreateError('$e'))),
      );
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _saveOutfit(_RecreatedOutfit r) async {
    HapticFeedback.mediumImpact();
    final provider = context.read<OutfitProvider>();
    final created = await provider.createOutfit(
      name: r.title,
      clothingItemUids: r.pieces.map((p) => p.uid).toList(),
      occasion: r.occasion,
      season: r.season,
    );
    if (!mounted) return;
    AnalyticsService.logEvent('recreate_outfit_saved', category: 'outfit');
    setState(() => r.saved = true);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(context.l10n.commonSavedNamed(created.name))),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final isMen = context.watch<ProfileProvider>().isMen;
    final wardrobe = context.watch<WardrobeProvider>();
    final outfits = context.read<OutfitProvider>().allOutfits;
    final taste = PreferenceLearningService.buildProfile(
      outfits,
      wardrobe.allItems,
    );

    return Scaffold(
      appBar: AppBar(
        title: Text(context.l10n.recreateTitle),
        actions: [
          if (!isMen)
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: FilterChip(
                label: Text(context.l10n.commonHijabi),
                selected: _hijabiMode,
                onSelected: (v) {
                  setState(() => _hijabiMode = v);
                  if (_imagePath != null && !_loading) {
                    _analyze(_imagePath!);
                  }
                },
              ),
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (_imagePath != null && _results.isNotEmpty)
            GardropSectionCard(
              padding: const EdgeInsets.all(10),
              child: Row(
                children: [
                  SizedBox(
                    width: 56,
                    height: 70,
                    child: GardropStudioWell(
                      radius: 10,
                      padding: const EdgeInsets.all(3),
                      child: ServerImage(
                        imagePath: _imagePath!,
                        fit: BoxFit.contain,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          context.l10n.recreateInspoTitle,
                          style: Theme.of(context).textTheme.titleSmall,
                        ),
                        if (_summary != null && _summary!.isNotEmpty) ...[
                          const SizedBox(height: 2),
                          Text(
                            _summary!,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.bodySmall
                                ?.copyWith(color: cs.onSurfaceVariant),
                          ),
                        ],
                      ],
                    ),
                  ),
                  TextButton(
                    onPressed: _loading ? null : _pickAndAnalyze,
                    child: Text(context.l10n.commonChange),
                  ),
                ],
              ),
            )
          else
            GestureDetector(
              onTap: _loading ? null : _pickAndAnalyze,
              child: SizedBox(
                height: _imagePath == null ? 210 : 250,
                child: GardropStudioWell(
                  border: Border.all(color: cs.outlineVariant),
                  padding: _imagePath != null
                      ? const EdgeInsets.all(10)
                      : const EdgeInsets.symmetric(horizontal: 20),
                  child: _imagePath != null
                      ? Stack(
                          fit: StackFit.expand,
                          children: [
                            ServerImage(
                              imagePath: _imagePath!,
                              fit: BoxFit.contain,
                            ),
                            Positioned(
                              bottom: 4,
                              right: 4,
                              child: GardropFrostedIconButton(
                                icon: LucideIcons.camera,
                                tooltip: context.l10n.commonChange,
                                onPressed: _loading ? null : _pickAndAnalyze,
                              ),
                            ),
                          ],
                        )
                      : Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Container(
                              width: 56,
                              height: 56,
                              decoration: BoxDecoration(
                                color: cs.secondary.withValues(alpha: 0.14),
                                shape: BoxShape.circle,
                              ),
                              child: Icon(
                                LucideIcons.imagePlus,
                                size: 26,
                                color: cs.secondary,
                              ),
                            ),
                            const SizedBox(height: 12),
                            Text(
                              context.l10n.recreateEmptyTitle,
                              style: Theme.of(context).textTheme.titleSmall,
                            ),
                            const SizedBox(height: 4),
                            Text(
                              context.l10n.recreateEmptySub,
                              textAlign: TextAlign.center,
                              style: Theme.of(context).textTheme.bodySmall
                                  ?.copyWith(color: cs.onSurfaceVariant),
                            ),
                          ],
                        ),
                ),
              ),
            ),
          if (_loading) ...[
            const SizedBox(height: 24),
            const Center(child: CircularProgressIndicator()),
            const SizedBox(height: 10),
            Center(child: Text(context.l10n.recreateMatching)),
          ],
          if (_summary != null && _summary!.isNotEmpty && _results.isEmpty) ...[
            const SizedBox(height: 16),
            Card(
              color: cs.secondaryContainer.withValues(alpha: 0.45),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Row(
                  children: [
                    Icon(LucideIcons.sparkles, color: cs.secondary, size: 18),
                    const SizedBox(width: 10),
                    Expanded(child: Text(_summary!)),
                  ],
                ),
              ),
            ),
          ],
          if (!_loading && _results.isNotEmpty) ...[
            const SizedBox(height: 16),
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                childAspectRatio: 0.46,
                crossAxisSpacing: 12,
                mainAxisSpacing: 12,
              ),
              itemCount: _results.length,
              itemBuilder: (context, index) {
                final r = _results[index];
                final breakdown = OutfitScoringService.evaluate(
                  pieces: r.pieces,
                  season: r.season,
                  occasion: r.occasion,
                  tasteProfile: taste,
                );
                return Card(
                  margin: EdgeInsets.zero,
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: () {
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => SuggestionDetailScreen(
                            pieces: r.pieces,
                            displayScore: breakdown.displayScore,
                            breakdown: breakdown,
                            occasion: r.occasion,
                            season: r.season,
                          ),
                        ),
                      );
                    },
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              OutfitCollage(items: r.pieces, height: null),
                              Positioned(
                                top: 6,
                                left: 6,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 7,
                                    vertical: 3,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.black.withValues(alpha: 0.65),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Text(
                                    context.l10n.recreateMatchPct(
                                      r.matchPercent,
                                    ),
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 10,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                r.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(context).textTheme.titleSmall,
                              ),
                              if (r.reason.isNotEmpty) ...[
                                const SizedBox(height: 2),
                                Text(
                                  r.reason,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: Theme.of(context).textTheme.bodySmall
                                      ?.copyWith(
                                        fontSize: 11,
                                        color: cs.onSurfaceVariant,
                                      ),
                                ),
                              ],
                              const SizedBox(height: 6),
                              SizedBox(
                                width: double.infinity,
                                child: FilledButton.tonalIcon(
                                  style: FilledButton.styleFrom(
                                    visualDensity: VisualDensity.compact,
                                  ),
                                  onPressed: r.saved
                                      ? null
                                      : () => _saveOutfit(r),
                                  icon: Icon(
                                    r.saved
                                        ? LucideIcons.check
                                        : LucideIcons.save,
                                    size: 14,
                                  ),
                                  label: Text(
                                    r.saved
                                        ? context.l10n.commonSaved
                                        : context.l10n.commonSave,
                                    style: const TextStyle(fontSize: 12),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ],
        ],
      ),
    );
  }
}
