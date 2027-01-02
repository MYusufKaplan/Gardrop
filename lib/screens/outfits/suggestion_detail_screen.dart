import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../../design_system/gardrop_components.dart';
import '../../design_system/gardrop_theme.dart';
import '../../l10n/l10n_helper.dart';
import '../../models/clothing_item.dart';
import '../../providers/billing_provider.dart';
import '../../providers/outfit_provider.dart';
import '../../providers/wardrobe_provider.dart';
import '../../services/analytics_service.dart';
import '../../services/api_service.dart';
import '../../services/color_harmony_service.dart';
import '../../services/outfit_scoring_service.dart';
import '../../services/preference_learning_service.dart';
import '../../widgets/billing/billing_prompt_helper.dart';
import '../../widgets/mannequin_preview_dialog.dart';
import '../../widgets/outfit_collage.dart';
import '../../widgets/piece_swap_sheet.dart';
import '../../widgets/server_image.dart';
import '../wardrobe/clothing_detail_screen.dart';

/// Kaydedilmemiş bir kombin önerisinin detay ekranı.
class SuggestionDetailScreen extends StatefulWidget {
  final List<ClothingItem> pieces;
  final int displayScore;
  final OutfitScoreBreakdown? breakdown;
  final bool wishlistMode;
  final String? occasion;
  final String? season;
  final Uint8List? initialMannequinBytes;
  final ValueChanged<Uint8List>? onMannequinGenerated;

  const SuggestionDetailScreen({
    super.key,
    required this.pieces,
    required this.displayScore,
    this.breakdown,
    this.wishlistMode = false,
    this.occasion,
    this.season,
    this.initialMannequinBytes,
    this.onMannequinGenerated,
  });

  @override
  State<SuggestionDetailScreen> createState() => _SuggestionDetailScreenState();
}

class _SuggestionDetailScreenState extends State<SuggestionDetailScreen> {
  late List<ClothingItem> _pieces;
  OutfitScoreBreakdown? _breakdown;
  late int _displayScore;
  OutfitCollageLayout _collageLayout = OutfitCollageLayout.headToToe;
  String? _mannequinImagePath;
  Uint8List? _ephemeralMannequinBytes;
  bool _preferLayout = false;
  Map<String, dynamic>? _critique;
  bool _isCritiquing = false;

  ClothingItem? get _ephemeralCandidate => _pieces
      .cast<ClothingItem?>()
      .firstWhere((p) => p?.isEphemeral == true, orElse: () => null);

  Future<void> _openMannequinDialog() async {
    final candidate = _ephemeralCandidate;
    if (candidate != null) {
      final ownedPieces = _pieces.where((p) => !p.isEphemeral).toList();
      final bytes = await showEphemeralMannequinPreviewDialog(
        context,
        candidateItem: candidate,
        ownedPieces: ownedPieces,
        occasion: widget.occasion,
        season: widget.season,
      );
      if (bytes != null && mounted) {
        AnalyticsService.logEvent('ai_mannequin_generated', category: 'ai', params: {'ephemeral': true});
        setState(() {
          _ephemeralMannequinBytes = bytes;
          _preferLayout = false;
        });
        widget.onMannequinGenerated?.call(bytes);
      }
      return;
    }

    final approved = await showMannequinPreviewDialog(
      context,
      pieces: _pieces,
      occasion: widget.occasion,
      season: widget.season,
    );
    if (approved != null && mounted) {
      AnalyticsService.logEvent('ai_mannequin_generated', category: 'ai');
      setState(() {
        _mannequinImagePath = approved;
        _preferLayout = false;
      });
    }
  }

  @override
  void initState() {
    super.initState();
    _pieces = List.from(widget.pieces);
    _breakdown = widget.breakdown;
    _displayScore = widget.displayScore;
    _ephemeralMannequinBytes = widget.initialMannequinBytes;
  }

  void _recalculateScore() {
    final wardrobe = context.read<WardrobeProvider>();
    final outfits = context.read<OutfitProvider>().allOutfits;
    final taste = PreferenceLearningService.buildProfile(
      outfits,
      wardrobe.allItems,
    );
    final b = OutfitScoringService.evaluate(
      pieces: _pieces,
      season: widget.season,
      occasion: widget.occasion,
      tasteProfile: taste,
    );
    setState(() {
      _breakdown = b;
      _displayScore = b.displayScore;
      _critique = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final harmonyText = ColorHarmonyService.describeHarmony(_displayScore);
    final wardrobeProvider = context.watch<WardrobeProvider>();
    final hasMannequin =
        (_mannequinImagePath != null && _mannequinImagePath!.isNotEmpty) ||
        _ephemeralMannequinBytes != null;
    final showingMannequin = hasMannequin && !_preferLayout;
    final showCritiqueAction = _ephemeralCandidate == null;
    final showSaveAction = !widget.wishlistMode;

    return Scaffold(
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            expandedHeight: 420,
            pinned: true,
            automaticallyImplyLeading: false,
            backgroundColor: GardropStudioWell.defaultColor(context),
            surfaceTintColor: Colors.transparent,
            leadingWidth: 60,
            leading: Padding(
              padding: const EdgeInsets.only(left: 12),
              child: Center(
                child: GardropFrostedIconButton(
                  icon: LucideIcons.arrowLeft,
                  tooltip: context.l10n.commonBack,
                  onPressed: () => Navigator.maybePop(context),
                ),
              ),
            ),
            actions: [
              if (hasMannequin)
                Padding(
                  padding: const EdgeInsets.only(right: 12),
                  child: Center(
                    child: GardropFrostedIconButton(
                      icon: LucideIcons.refreshCw,
                      tooltip: context.l10n.outfitsRegenMannequin,
                      onPressed: () async {
                        final ok = await confirmCreditAction(
                          context,
                          credits: 2,
                          actionLabel: context.l10n.outfitsRegenConfirm,
                        );
                        if (ok && mounted) _openMannequinDialog();
                      },
                    ),
                  ),
                ),
            ],
            flexibleSpace: FlexibleSpaceBar(
              background: Stack(
                fit: StackFit.expand,
                children: [
                  Container(
                    color: GardropStudioWell.defaultColor(context),
                    padding: EdgeInsets.only(
                      top: MediaQuery.of(context).padding.top + 52,
                      bottom: 52,
                    ),
                    child: showingMannequin
                        ? (_ephemeralMannequinBytes != null
                              ? Image.memory(
                                  _ephemeralMannequinBytes!,
                                  fit: BoxFit.contain,
                                )
                              : ServerImage(
                                  imagePath: _mannequinImagePath!,
                                  fit: BoxFit.contain,
                                ))
                        : Center(
                            child: ConstrainedBox(
                              constraints: BoxConstraints(
                                maxWidth: _collageLayout ==
                                        OutfitCollageLayout.headToToe
                                    ? 310
                                    : 420,
                              ),
                              child: OutfitCollage(
                                items: _pieces,
                                height: null,
                                layout: _collageLayout,
                                showLabels: _collageLayout ==
                                    OutfitCollageLayout.headToToe,
                              ),
                            ),
                          ),
                  ),
                  Positioned(
                    bottom: 12,
                    left: 0,
                    right: 0,
                    child: Center(
                      child: Container(
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.56),
                          borderRadius: BorderRadius.circular(24),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (hasMannequin)
                              _HeroPill(
                                label: context.l10n.commonMannequin,
                                active: showingMannequin,
                                onTap: () =>
                                    setState(() => _preferLayout = false),
                              )
                            else
                              _HeroPill(
                                label:
                                    BillingProvider.maybeOf(
                                              context,
                                            )?.isUnlimited ==
                                            true
                                        ? context.l10n.commonMannequinView
                                        : context
                                              .l10n
                                              .commonMannequinViewCredits,
                                icon: LucideIcons.shirt,
                                active: false,
                                onTap: _openMannequinDialog,
                              ),
                            _HeroPill(
                              label: context.l10n.commonHeadToToe,
                              active: !showingMannequin &&
                                  _collageLayout ==
                                      OutfitCollageLayout.headToToe,
                              onTap: () => setState(() {
                                _preferLayout = true;
                                _collageLayout = OutfitCollageLayout.headToToe;
                              }),
                            ),
                            _HeroPill(
                              label: context.l10n.commonGrid,
                              active: !showingMannequin &&
                                  _collageLayout == OutfitCollageLayout.grid,
                              onTap: () => setState(() {
                                _preferLayout = true;
                                _collageLayout = OutfitCollageLayout.grid;
                              }),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 20, 16, 28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Expanded(
                        child: Text(
                          harmonyText,
                          style: GardropTypography.editorial(
                            context,
                            fontSize: 22,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      _ScoreBadge(score: _displayScore),
                    ],
                  ),
                  if (widget.occasion != null || widget.season != null) ...[
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      children: [
                        if (widget.occasion != null)
                          Chip(
                            avatar: const Icon(LucideIcons.calendar, size: 14),
                            label: Text(
                              context.locTaxonomy(widget.occasion!),
                            ),
                            visualDensity: VisualDensity.compact,
                          ),
                        if (widget.season != null)
                          Chip(
                            avatar: const Icon(LucideIcons.sun, size: 14),
                            label: Text(
                              context.locTaxonomy(widget.season!),
                            ),
                            visualDensity: VisualDensity.compact,
                          ),
                      ],
                    ),
                  ],

                  if (_critique != null) ...[
                    const SizedBox(height: 16),
                    _buildCritiqueCard(wardrobeProvider),
                  ],

                  const SizedBox(height: 18),
                  Text(
                    context.l10n.outfitPiecesHeader(_pieces.length),
                    style: tt.titleMedium,
                  ),
                  const SizedBox(height: 10),
                  ..._pieces.map(
                    (item) => _ItemTile(
                      item: item,
                      onSwap: (item.isWishlist || item.isEphemeral)
                          ? null
                          : () => _swapPiece(item),
                    ),
                  ),

                  if (_breakdown != null) ...[
                    const SizedBox(height: 16),
                    GardropSectionCard(
                      title: context.l10n.detailScoreBreakdown,
                      child: _BreakdownCard(breakdown: _breakdown!),
                    ),
                  ],

                  const SizedBox(height: 12),
                  GardropSectionCard(
                    title: context.l10n.detailColorPalette,
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: _pieces.expand((p) => p.colors).map((c) {
                        final v = int.tryParse(
                          'FF${c.hex.replaceAll('#', '')}',
                          radix: 16,
                        );
                        return Chip(
                          avatar: CircleAvatar(
                            backgroundColor: v != null ? Color(v) : Colors.grey,
                            radius: 10,
                          ),
                          label: Text(context.locColor(c.name)),
                          visualDensity: VisualDensity.compact,
                        );
                      }).toList(),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: (showCritiqueAction || showSaveAction)
          ? GardropBottomActionBar(
              secondary: (showCritiqueAction && showSaveAction)
                  ? FilledButton.tonalIcon(
                      style: FilledButton.styleFrom(
                        backgroundColor: cs.secondaryContainer.withValues(
                          alpha: 0.6,
                        ),
                        foregroundColor: cs.onSecondaryContainer,
                      ),
                      onPressed: _isCritiquing ? null : _runCritique,
                      icon: _isCritiquing
                          ? SizedBox(
                              width: 15,
                              height: 15,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: cs.secondary,
                              ),
                            )
                          : Icon(
                              LucideIcons.sparkles,
                              size: 16,
                              color: cs.secondary,
                            ),
                      label: Text(
                        _isCritiquing
                            ? context.l10n.commonReviewing
                            : context.l10n.commonAiStylist,
                      ),
                    )
                  : null,
              primary: showSaveAction
                  ? FilledButton.icon(
                      onPressed: () => _save(context),
                      icon: const Icon(LucideIcons.save, size: 17),
                      label: Text(context.l10n.outfitSaveTitle),
                    )
                  : FilledButton.tonalIcon(
                      style: FilledButton.styleFrom(
                        backgroundColor: cs.secondaryContainer.withValues(
                          alpha: 0.6,
                        ),
                        foregroundColor: cs.onSecondaryContainer,
                      ),
                      onPressed: _isCritiquing ? null : _runCritique,
                      icon: _isCritiquing
                          ? SizedBox(
                              width: 15,
                              height: 15,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: cs.secondary,
                              ),
                            )
                          : Icon(
                              LucideIcons.sparkles,
                              size: 16,
                              color: cs.secondary,
                            ),
                      label: Text(
                        _isCritiquing
                            ? context.l10n.detailAiReviewing
                            : context.l10n.detailAiComment,
                      ),
                    ),
            )
          : null,
    );
  }

  Widget _buildCritiqueCard(WardrobeProvider wardrobeProvider) {
    final cs = Theme.of(context).colorScheme;
    final c = _critique!;
    final verdict = c['verdict'] as String? ?? '';
    final strengths = (c['strengths'] as List<dynamic>? ?? const [])
        .map((e) => e.toString())
        .toList();
    final suggestion = c['suggestion'] as String? ?? '';
    final swap = c['swapRecommendation'] as Map<String, dynamic>?;

    ClothingItem? replaceItem;
    ClothingItem? withItem;
    if (swap != null) {
      final rUid = swap['replaceUid'] as String? ?? '';
      final wUid = swap['withUid'] as String? ?? '';
      replaceItem = _pieces.cast<ClothingItem?>().firstWhere(
        (i) => i?.uid == rUid,
        orElse: () => null,
      );
      withItem = wardrobeProvider.allItems.cast<ClothingItem?>().firstWhere(
        (i) => i?.uid == wUid,
        orElse: () => null,
      );
    }

    return GardropSectionCard(
      color: cs.secondaryContainer.withValues(alpha: 0.35),
      borderColor: cs.secondary.withValues(alpha: 0.30),
      leading: Icon(LucideIcons.sparkles, size: 18, color: cs.secondary),
      title: context.l10n.detailAiEvalTitle,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(verdict),
          if (strengths.isNotEmpty) ...[
            const SizedBox(height: 8),
            ...strengths.map(
              (s) => Padding(
                padding: const EdgeInsets.only(bottom: 2),
                child: Text(
                  '• $s',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
            ),
          ],
          if (suggestion.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              suggestion,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: cs.onSurfaceVariant,
              ),
            ),
          ],
          if (replaceItem != null && withItem != null) ...[
            const SizedBox(height: 10),
            FilledButton.tonalIcon(
              onPressed: () {
                setState(() {
                  _pieces = _pieces
                      .map((p) => p.uid == replaceItem!.uid ? withItem! : p)
                      .toList();
                });
                _recalculateScore();
              },
              icon: Icon(LucideIcons.repeat, size: 15, color: cs.secondary),
              label: Text(
                '${replaceItem.name} → ${withItem.name}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _runCritique() async {
    AnalyticsService.logEvent('ai_outfit_critique', category: 'ai');
    setState(() => _isCritiquing = true);
    try {
      final res = await ApiService.critiqueOutfit(
        outfitItemUids: _pieces.map((p) => p.uid).toList(),
        occasion: widget.occasion,
        season: widget.season,
      );
      if (mounted) setState(() => _critique = res);
    } catch (e) {
      if (mounted && !handleBillingException(context, e)) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.l10n.outfitCritiqueError('$e'))),
        );
      }
    } finally {
      if (mounted) setState(() => _isCritiquing = false);
    }
  }

  Future<void> _swapPiece(ClothingItem target) async {
    final replacement = await showPieceSwapSheet(
      context,
      currentPieces: _pieces,
      pieceToReplace: target,
      season: widget.season,
      occasion: widget.occasion,
    );
    if (replacement != null && mounted) {
      AnalyticsService.logEvent('piece_swapped', category: 'outfit');
      setState(() {
        _pieces = _pieces
            .map((p) => p.uid == target.uid ? replacement : p)
            .toList();
      });
      _recalculateScore();
    }
  }

  Future<void> _save(BuildContext context) async {
    HapticFeedback.mediumImpact();
    final provider = context.read<OutfitProvider>();
    final created = await provider.createOutfit(
      name: context.l10n.suggestDefaultOutfit,
      clothingItemUids: _pieces.map((p) => p.uid).toList(),
      occasion: widget.occasion,
      season: widget.season,
      mannequinImagePath: _mannequinImagePath,
    );
    provider.autoNameIfDefault(created, userProvidedName: false);

    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.l10n.stylistOutfitSaved)),
      );
      Navigator.pop(context);
    }
  }
}

class _HeroPill extends StatelessWidget {
  final String label;
  final IconData? icon;
  final bool active;
  final VoidCallback onTap;

  const _HeroPill({
    required this.label,
    required this.active,
    required this.onTap,
    this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () {
        HapticFeedback.selectionClick();
        onTap();
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
        decoration: BoxDecoration(
          color: active ? Colors.white : Colors.transparent,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(
                icon,
                size: 12,
                color: active ? Colors.black87 : Colors.white,
              ),
              const SizedBox(width: 4),
            ],
            Text(
              label,
              style: TextStyle(
                color: active ? Colors.black87 : Colors.white,
                fontSize: 11.5,
                fontWeight: active ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ItemTile extends StatelessWidget {
  final ClothingItem item;
  final VoidCallback? onSwap;

  const _ItemTile({required this.item, this.onSwap});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return GardropSectionCard(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      onTap: item.isEphemeral
          ? null
          : () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => ClothingDetailScreen(item: item),
              ),
            ),
      child: Row(
        children: [
          SizedBox(
            width: 48,
            height: 48,
            child: GardropStudioWell(
              radius: 10,
              padding: const EdgeInsets.all(3),
              child: ServerImage(
                imagePath: item.imagePath,
                memoryBytes: item.localImageBytes,
                thumbnail: true,
                fit: BoxFit.contain,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        item.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.titleSmall,
                      ),
                    ),
                    if (item.isEphemeral) ...[
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 1.5,
                        ),
                        decoration: BoxDecoration(
                          color: cs.secondaryContainer,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          context.l10n.detailCandidatePill,
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w600,
                            color: cs.onSecondaryContainer,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                Text(
                  context.locTaxonomy(item.subCategory ?? item.category),
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: cs.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          if (!item.isEphemeral)
            onSwap != null
                ? IconButton(
                    icon: Icon(
                      LucideIcons.repeat,
                      size: 17,
                      color: cs.onSurfaceVariant,
                    ),
                    tooltip: context.l10n.detailPickAlternative,
                    onPressed: onSwap,
                  )
                : Icon(
                    LucideIcons.chevronRight,
                    size: 16,
                    color: cs.onSurfaceVariant,
                  ),
        ],
      ),
    );
  }
}

class _ScoreBadge extends StatelessWidget {
  final int score;

  const _ScoreBadge({required this.score});

  @override
  Widget build(BuildContext context) {
    final color = score >= 70
        ? GardropColors.success(context)
        : score >= 50
        ? GardropColors.warning(context)
        : Theme.of(context).colorScheme.error;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withValues(alpha: 0.45)),
      ),
      child: Text(
        '$score/100',
        style: TextStyle(
          color: color,
          fontWeight: FontWeight.bold,
          fontSize: 15,
        ),
      ),
    );
  }
}

class _BreakdownCard extends StatelessWidget {
  final OutfitScoreBreakdown breakdown;

  const _BreakdownCard({required this.breakdown});

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return Column(
      children: [
        _BreakdownRow(label: l.scoreColorHarmony, value: breakdown.colorHarmony),
        _BreakdownRow(label: l.scoreProportion, value: breakdown.proportion),
        _BreakdownRow(label: l.scorePattern, value: breakdown.pattern),
        _BreakdownRow(label: l.scoreFormality, value: breakdown.formality),
        _BreakdownRow(label: l.scoreSilhouette, value: breakdown.silhouette),
        _BreakdownRow(label: l.scoreFabric, value: breakdown.fabric),
        _BreakdownRow(label: l.scoreElongation, value: breakdown.elongation),
        _BreakdownRow(label: l.scoreSeason, value: breakdown.seasonAffinity),
        if (breakdown.tasteScore != null && breakdown.tasteAlpha > 0)
          _BreakdownRow(
            label: l.scoreTaste((breakdown.tasteAlpha * 100).round()),
            value: breakdown.tasteScore!,
          ),
      ],
    );
  }
}

class _BreakdownRow extends StatelessWidget {
  final String label;
  final double value;

  const _BreakdownRow({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final pct = (value * 100).clamp(0, 100).round();
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(label, style: Theme.of(context).textTheme.bodySmall),
              ),
              Text(
                '$pct',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          const SizedBox(height: 3),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: value.clamp(0.0, 1.0),
              minHeight: 4.5,
              color: cs.secondary,
              backgroundColor: cs.outlineVariant.withValues(alpha: 0.45),
            ),
          ),
        ],
      ),
    );
  }
}
