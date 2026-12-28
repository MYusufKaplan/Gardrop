import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../../models/clothing_item.dart';
import '../../providers/outfit_provider.dart';
import '../../providers/wardrobe_provider.dart';
import '../../services/api_service.dart';
import '../../services/color_harmony_service.dart';
import '../../services/outfit_scoring_service.dart';
import '../../services/preference_learning_service.dart';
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
      setState(() {
        _mannequinImagePath = approved;
        _preferLayout = false;
      });
    }
  }

  Widget _overlayIconButton({
    required IconData icon,
    required String tooltip,
    required VoidCallback onPressed,
  }) {
    return Material(
      color: Colors.black.withValues(alpha: 0.58),
      shape: const CircleBorder(),
      child: IconButton(
        tooltip: tooltip,
        onPressed: onPressed,
        icon: Icon(icon, size: 18, color: Colors.white),
      ),
    );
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
    final harmonyText = ColorHarmonyService.describeHarmony(_displayScore);
    final wardrobeProvider = context.watch<WardrobeProvider>();

    return Scaffold(
      appBar: AppBar(title: const Text('Kombin Önerisi')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Builder(
              builder: (context) {
                final hasMannequin =
                    (_mannequinImagePath != null &&
                        _mannequinImagePath!.isNotEmpty) ||
                    _ephemeralMannequinBytes != null;
                final showingMannequin = hasMannequin && !_preferLayout;

                return Column(
                  children: [
                    Row(
                      children: [
                        if (!hasMannequin)
                          OutlinedButton.icon(
                            onPressed: _openMannequinDialog,
                            icon: const Icon(LucideIcons.shirt, size: 16),
                            label: const Text('Mankende Gör'),
                          )
                        else
                          Text(
                            showingMannequin ? 'Manken Görünümü' : 'Görünüm',
                            style: Theme.of(context).textTheme.labelMedium
                                ?.copyWith(
                                  color: Theme.of(
                                    context,
                                  ).colorScheme.onSurfaceVariant,
                                ),
                          ),
                        const Spacer(),
                        if (!showingMannequin)
                          SegmentedButton<OutfitCollageLayout>(
                            showSelectedIcon: false,
                            segments: const [
                              ButtonSegment(
                                value: OutfitCollageLayout.headToToe,
                                label: Text('Baştan Ayağa'),
                              ),
                              ButtonSegment(
                                value: OutfitCollageLayout.grid,
                                label: Text('Izgara'),
                              ),
                            ],
                            selected: {_collageLayout},
                            onSelectionChanged: (s) {
                              setState(() => _collageLayout = s.first);
                            },
                          ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    showingMannequin
                        ? Center(
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 320),
                              child: SizedBox(
                                height: 480,
                                width: double.infinity,
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(12),
                                  child: Stack(
                                    fit: StackFit.expand,
                                    children: [
                                      _ephemeralMannequinBytes != null
                                          ? Image.memory(
                                              _ephemeralMannequinBytes!,
                                              fit: BoxFit.cover,
                                            )
                                          : ServerImage(
                                              imagePath: _mannequinImagePath!,
                                              fit: BoxFit.cover,
                                            ),
                                      Positioned(
                                        top: 8,
                                        left: 8,
                                        child: _overlayIconButton(
                                          icon: LucideIcons.layoutGrid,
                                          tooltip: 'Kolaj görünümüne geç',
                                          onPressed: () => setState(
                                            () => _preferLayout = true,
                                          ),
                                        ),
                                      ),
                                      Positioned(
                                        top: 8,
                                        right: 8,
                                        child: _overlayIconButton(
                                          icon: LucideIcons.refreshCw,
                                          tooltip: 'Mankeni Yeniden Oluştur',
                                          onPressed: _openMannequinDialog,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          )
                        : Stack(
                            children: [
                              _collageLayout == OutfitCollageLayout.headToToe
                                  ? Center(
                                      child: ConstrainedBox(
                                        constraints: const BoxConstraints(
                                          maxWidth: 320,
                                        ),
                                        child: OutfitCollage(
                                          items: _pieces,
                                          height: 480,
                                          layout: OutfitCollageLayout.headToToe,
                                          showLabels: true,
                                        ),
                                      ),
                                    )
                                  : OutfitCollage(
                                      items: _pieces,
                                      height: 320,
                                      layout: OutfitCollageLayout.grid,
                                      showLabels: false,
                                    ),
                              if (hasMannequin)
                                Positioned(
                                  top: 8,
                                  left: 8,
                                  child: _overlayIconButton(
                                    icon: LucideIcons.shirt,
                                    tooltip: 'Manken görünümüne geç',
                                    onPressed: () =>
                                        setState(() => _preferLayout = false),
                                  ),
                                ),
                            ],
                          ),
                  ],
                );
              },
            ),
            const SizedBox(height: 16),

            Row(
              children: [
                Text(
                  harmonyText,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const Spacer(),
                _ScoreBadge(score: _displayScore),
              ],
            ),

            if (_breakdown != null) ...[
              const SizedBox(height: 16),
              Text('Puan Dağılımı', style: Theme.of(context).textTheme.titleSmall),
              const SizedBox(height: 8),
              _BreakdownCard(breakdown: _breakdown!),
            ],

            const SizedBox(height: 16),

            Row(
              children: [
                Text('Parçalar', style: Theme.of(context).textTheme.titleSmall),
                const Spacer(),
                Text(
                  'Değiştir ikonuyla alternatif seç',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Theme.of(context).colorScheme.outline,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            ..._pieces.map(
              (item) => _ItemTile(
                item: item,
                onSwap: (item.isWishlist || item.isEphemeral)
                    ? null
                    : () => _swapPiece(item),
              ),
            ),

            const SizedBox(height: 16),

            if (widget.occasion != null || widget.season != null)
              Wrap(
                spacing: 8,
                children: [
                  if (widget.occasion != null)
                    Chip(
                      avatar: const Icon(LucideIcons.calendar, size: 18),
                      label: Text(widget.occasion!),
                    ),
                  if (widget.season != null)
                    Chip(
                      avatar: const Icon(LucideIcons.sun, size: 18),
                      label: Text(widget.season!),
                    ),
                ],
              ),

            const SizedBox(height: 16),

            Text('Renk Paleti', style: Theme.of(context).textTheme.titleSmall),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: _pieces.expand((p) => p.colors).map((c) {
                final colorValue = int.tryParse('FF${c.hex}', radix: 16);
                final color = colorValue != null
                    ? Color(colorValue)
                    : Colors.grey;
                return Chip(
                  avatar: CircleAvatar(backgroundColor: color, radius: 10),
                  label: Text(c.name),
                  visualDensity: VisualDensity.compact,
                );
              }).toList(),
            ),

            const SizedBox(height: 20),

            if (_ephemeralCandidate == null) ...[
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: _isCritiquing ? null : _runCritique,
                  icon: _isCritiquing
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(LucideIcons.sparkles),
                  label: Text(
                    _isCritiquing
                        ? 'Stilist inceliyor...'
                        : 'AI Stilist Yorumu',
                  ),
                ),
              ),
              if (_critique != null) ...[
                const SizedBox(height: 12),
                _buildCritiqueCard(wardrobeProvider),
              ],
            ],

            const SizedBox(height: 14),

            if (!widget.wishlistMode)
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: () => _save(context),
                  icon: const Icon(LucideIcons.save),
                  label: const Text('Kombini Kaydet'),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildCritiqueCard(WardrobeProvider wardrobeProvider) {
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

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  LucideIcons.sparkles,
                  size: 18,
                  color: Theme.of(context).colorScheme.primary,
                ),
                const SizedBox(width: 8),
                Text(
                  'AI Stilist Değerlendirmesi',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
              ],
            ),
            const SizedBox(height: 8),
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
                  color: Theme.of(context).colorScheme.outline,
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
                icon: const Icon(LucideIcons.repeat, size: 16),
                label: Text('${replaceItem.name} → ${withItem.name} Değiştir'),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Future<void> _runCritique() async {
    setState(() => _isCritiquing = true);
    try {
      final res = await ApiService.critiqueOutfit(
        outfitItemUids: _pieces.map((p) => p.uid).toList(),
        occasion: widget.occasion,
        season: widget.season,
      );
      if (mounted) {
        setState(() => _critique = res);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('AI yorumu alınamadı: $e')),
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
      setState(() {
        _pieces = _pieces
            .map((p) => p.uid == target.uid ? replacement : p)
            .toList();
      });
      _recalculateScore();
    }
  }

  Future<void> _save(BuildContext context) async {
    final provider = context.read<OutfitProvider>();
    final created = await provider.createOutfit(
      name: 'Akıllı Öneri',
      clothingItemUids: _pieces.map((p) => p.uid).toList(),
      occasion: widget.occasion,
      season: widget.season,
      mannequinImagePath: _mannequinImagePath,
    );
    provider.autoNameIfDefault(created, userProvidedName: false);

    if (context.mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Kombin kaydedildi ✓')));
      Navigator.pop(context);
    }
  }
}

class _ItemTile extends StatelessWidget {
  final ClothingItem item;
  final VoidCallback? onSwap;

  const _ItemTile({required this.item, this.onSwap});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        leading: ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: ServerImage(
            imagePath: item.imagePath,
            memoryBytes: item.localImageBytes,
            width: 56,
            height: 56,
            fit: BoxFit.cover,
          ),
        ),
        title: Row(
          children: [
            Flexible(child: Text(item.name)),
            if (item.isEphemeral) ...[
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: cs.primaryContainer,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  'Aday',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                    color: cs.onPrimaryContainer,
                  ),
                ),
              ),
            ],
          ],
        ),
        subtitle: Text(item.category),
        onTap: item.isEphemeral
            ? null
            : () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => ClothingDetailScreen(item: item),
                ),
              ),
        trailing: item.isEphemeral
            ? null
            : onSwap != null
            ? IconButton(
                icon: const Icon(LucideIcons.repeat, size: 18),
                tooltip: 'Alternatif seç',
                onPressed: onSwap,
              )
            : const Icon(LucideIcons.chevronRight, size: 16),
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
        ? Colors.green
        : score >= 50
        ? Colors.orange
        : Colors.red;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withValues(alpha: 0.5)),
      ),
      child: Text(
        '$score/100',
        style: TextStyle(
          color: color,
          fontWeight: FontWeight.bold,
          fontSize: 16,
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
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          children: [
            _BreakdownRow(label: 'Renk Uyumu (OKLCH)', value: breakdown.colorHarmony),
            _BreakdownRow(label: '60-30-10 Alan Oranı', value: breakdown.proportion),
            _BreakdownRow(label: 'Desen Dengesi', value: breakdown.pattern),
            _BreakdownRow(label: 'Resmiyet & Ortam', value: breakdown.formality),
            _BreakdownRow(label: 'Silüet / Kesim', value: breakdown.silhouette),
            _BreakdownRow(label: 'Kumaş & Doku', value: breakdown.fabric),
            _BreakdownRow(label: 'Dikey Çizgi Uyumu', value: breakdown.elongation),
            _BreakdownRow(label: 'Mevsim Uyumu', value: breakdown.seasonAffinity),
            if (breakdown.tasteScore != null && breakdown.tasteAlpha > 0)
              _BreakdownRow(
                label:
                    'Zevkinize Uyum (%${(breakdown.tasteAlpha * 100).round()} etki)',
                value: breakdown.tasteScore!,
              ),
          ],
        ),
      ),
    );
  }
}

class _BreakdownRow extends StatelessWidget {
  final String label;
  final double value;

  const _BreakdownRow({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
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
              minHeight: 5,
            ),
          ),
        ],
      ),
    );
  }
}
