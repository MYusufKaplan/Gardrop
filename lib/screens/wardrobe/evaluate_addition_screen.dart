import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../../constants/categories.dart';
import '../../design_system/gardrop_components.dart';
import '../../design_system/gardrop_theme.dart';
import '../../l10n/l10n_helper.dart';
import '../../models/clothing_item.dart';
import '../../providers/billing_provider.dart';
import '../../providers/custom_tags_provider.dart';
import '../../providers/outfit_provider.dart';
import '../../providers/profile_provider.dart';
import '../../providers/wardrobe_provider.dart';
import '../../services/analytics_service.dart';
import '../../services/api_service.dart';
import '../../services/image_service.dart';
import '../../services/outfit_scoring_service.dart';
import '../../services/outfit_suggestion_service.dart';
import '../../services/preference_learning_service.dart';
import '../../widgets/before_after_slider.dart';
import '../../widgets/billing/billing_prompt_helper.dart';
import '../../widgets/billing/credit_badge.dart';
import '../../widgets/mannequin_preview_dialog.dart';
import '../../widgets/outfit_collage.dart';
import '../../widgets/report_ai_content_button.dart';
import '../../widgets/server_image.dart';
import '../../widgets/share_cards/atelier_share_cards.dart';
import '../../widgets/share_cards/atelier_share_sheet.dart';
import '../add_item/add_item_screen.dart';
import '../outfits/suggestion_detail_screen.dart';
import 'clothing_detail_screen.dart';

class _EvaluatedOutfit {
  final String title;
  final String reason;
  List<ClothingItem> pieces;
  final String? occasion;
  final String? season;
  Uint8List? mannequinBytes;
  bool preferLayout = false;

  _EvaluatedOutfit({
    required this.title,
    required this.reason,
    required this.pieces,
    this.occasion,
    this.season,
  });
}

/// Geçici "Dolabıma Yakışır mı?" hızlı alım kontrolü ekranı.
/// Kullanıcı "Wishlist'e Kaydet" demedikçe SQLite veya GCS'ye hiçbir veri yazılmaz.
class EvaluateAdditionScreen extends StatefulWidget {
  final Uint8List? initialImageBytes;
  final String? initialFilename;
  final bool autoAnalyze;

  const EvaluateAdditionScreen({
    super.key,
    this.initialImageBytes,
    this.initialFilename,
    this.autoAnalyze = false,
  });

  @override
  State<EvaluateAdditionScreen> createState() => _EvaluateAdditionScreenState();
}

class _EvaluateAdditionScreenState extends State<EvaluateAdditionScreen> {
  final _priceController = TextEditingController();
  final _noteController = TextEditingController();

  Uint8List? _originalImageBytes;
  Uint8List? _displayImageBytes;
  String _filename = 'photo.jpg';

  bool _hijabiMode = false;
  bool _loading = false;
  bool _touchingUp = false;
  bool _promoting = false;
  bool _showAlgorithmOutfits = false;

  @override
  void initState() {
    super.initState();
    _hijabiMode = context.read<ProfileProvider>().hijabiMode;
    final initialBytes = widget.initialImageBytes;
    if (initialBytes != null && initialBytes.isNotEmpty) {
      _originalImageBytes = initialBytes;
      _displayImageBytes = initialBytes;
      final name = widget.initialFilename?.trim() ?? '';
      if (name.isNotEmpty) {
        _filename = name;
      }
      if (widget.autoAnalyze) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _analyze();
        });
      }
    }
  }

  void _openVoteShareSheet() {
    if (_displayImageBytes == null) return;
    final activeOutfits = _showAlgorithmOutfits ? _localOutfits : _aiOutfits;
    final impactCount = math.max(_aiOutfits.length, _localOutfits.length);
    final companionUids = <String>{};
    final companions = <ClothingItem>[];
    for (final outfit in activeOutfits) {
      for (final p in outfit.pieces) {
        if (p.isEphemeral) continue;
        if (companionUids.add(p.uid)) {
          companions.add(p);
          if (companions.length >= 3) break;
        }
      }
      if (companions.length >= 3) break;
    }

    showAtelierShareSheet(
      context,
      title: context.l10n.evalShareTitle,
      filePrefix: 'ruella_alayim_mi',
      initialTheme: AtelierPosterTheme.espresso,
      cardBuilder: (theme, _) => FittingRoomVoteShareCard(
        candidateBytes: _displayImageBytes!,
        itemName: _candidateItem?.name ?? context.l10n.evalNewPieceDefault,
        verdict: _verdict,
        fitScore: _fitScore,
        outfitCount: impactCount,
        quote: _summary,
        companionItems: companions,
        theme: theme,
      ),
    );
  }

  bool _hasResult = false;
  bool _isClothingItem = true;
  String _warning = '';
  ClothingItem? _candidateItem;
  String _verdict = '';
  int _fitScore = 0;
  String _summary = '';
  List<String> _pros = [];
  List<String> _cons = [];
  String _duplicateWarning = '';
  List<ClothingItem> _similarOwned = [];
  List<_EvaluatedOutfit> _aiOutfits = [];
  List<_EvaluatedOutfit> _localOutfits = [];

  @override
  void dispose() {
    _priceController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  double? get _parsedPrice {
    final text = _priceController.text.trim().replaceAll(',', '.');
    if (text.isEmpty) return null;
    final val = double.tryParse(text);
    return (val != null && val > 0) ? val : null;
  }

  Future<void> _pickAndAnalyze() async {
    final picked = await ImageService.pickImageBytesWithSource(context);
    if (picked == null || !mounted) return;
    HapticFeedback.lightImpact();

    setState(() {
      _originalImageBytes = picked.bytes;
      _displayImageBytes = picked.bytes;
      _filename = picked.filename.isNotEmpty ? picked.filename : 'photo.jpg';
      _clearResult();
    });
    await _analyze();
  }

  void _clearResult() {
    _hasResult = false;
    _isClothingItem = true;
    _warning = '';
    _candidateItem = null;
    _verdict = '';
    _fitScore = 0;
    _summary = '';
    _pros = [];
    _cons = [];
    _duplicateWarning = '';
    _similarOwned = [];
    _aiOutfits = [];
    _localOutfits = [];
    _showAlgorithmOutfits = false;
  }

  Future<void> _analyze() async {
    final imgBytes = _originalImageBytes;
    if (imgBytes == null || imgBytes.isEmpty) return;

    final isMen = context.read<ProfileProvider>().isMen;
    final effectiveHijabi = isMen ? false : _hijabiMode;
    final note = _noteController.text.trim();
    final price = _parsedPrice;

    setState(() => _loading = true);
    AnalyticsService.logEvent(
      'fit_check_started',
      category: 'ai',
      params: {'has_price': price != null && price > 0, 'has_note': note.isNotEmpty},
    );
    try {
      final res = await ApiService.evaluateWardrobeAddition(
        imageBytes: imgBytes,
        filename: _filename,
        hijabiMode: effectiveHijabi,
        price: price,
        note: note.isNotEmpty ? note : null,
      );
      if (!mounted) return;

      final wardrobe = context.read<WardrobeProvider>();
      final outfitProvider = context.read<OutfitProvider>();
      final allCats = context.read<CustomTagsProvider>().allCategories;
      final ownedItems = wardrobe.ownedItems;
      final byUid = {for (final it in ownedItems) it.uid: it};

      final isClothing = (res['isClothingItem'] as bool?) ?? true;
      final warning = (res['warning'] as String?)?.trim() ?? '';
      final verdict = (res['verdict'] as String?)?.trim() ?? '';
      final fitScore = ((res['fitScore'] as num?)?.toInt() ?? 0).clamp(0, 100);
      AnalyticsService.logEvent(
        'fit_check_completed',
        category: 'ai',
        params: {
          'is_clothing': isClothing,
          'fit_score': fitScore,
          if (verdict.isNotEmpty) 'verdict': verdict,
        },
      );
      final summary = (res['summary'] as String?)?.trim() ?? '';
      final pros = (res['pros'] as List<dynamic>? ?? const [])
          .map((e) => e.toString().trim())
          .where((e) => e.isNotEmpty)
          .toList();
      final cons = (res['cons'] as List<dynamic>? ?? const [])
          .map((e) => e.toString().trim())
          .where((e) => e.isNotEmpty)
          .toList();
      final duplicateWarning =
          (res['duplicateWarning'] as String?)?.trim() ?? '';

      final similarUids =
          (res['similarOwnedUids'] as List<dynamic>? ?? const [])
              .map((e) => e.toString())
              .toList();
      final similarOwned = similarUids
          .map((u) => byUid[u])
          .whereType<ClothingItem>()
          .toList();

      final detected = res['detectedItem'] as Map<String, dynamic>?;
      final candidateBytes = _displayImageBytes ?? imgBytes;
      final candidate = _buildCandidateItem(
        detected: detected,
        bytes: candidateBytes,
        allCats: allCats,
        isMen: isMen,
        price: price,
      );

      final aiOutfits = <_EvaluatedOutfit>[];
      if (isClothing) {
        final rawOutfits =
            res['suggestedOutfits'] as List<dynamic>? ?? const [];
        for (final raw in rawOutfits) {
          if (raw is! Map<String, dynamic>) continue;
          final uids = (raw['pieceUids'] as List<dynamic>? ?? const [])
              .map((e) => e.toString())
              .toList();
          final ownedPieces = uids
              .map((u) => byUid[u])
              .whereType<ClothingItem>()
              .toList();
          if (ownedPieces.isEmpty) continue;
          aiOutfits.add(
            _EvaluatedOutfit(
              title: ((raw['title'] as String?)?.trim().isNotEmpty == true)
                  ? (raw['title'] as String).trim()
                  : context.l10n.evalSuggestedDefault,
              reason: (raw['reason'] as String?)?.trim() ?? '',
              pieces: [candidate, ...ownedPieces],
              occasion: (raw['occasion'] as String?)?.trim().isNotEmpty == true
                  ? (raw['occasion'] as String).trim()
                  : null,
              season: (raw['season'] as String?)?.trim().isNotEmpty == true
                  ? (raw['season'] as String).trim()
                  : null,
            ),
          );
        }
      }

      final localOutfits = <_EvaluatedOutfit>[];
      if (isClothing && ownedItems.length >= 2) {
        final scored = OutfitSuggestionService.suggestOutfits(
          allItems: ownedItems,
          pinnedItem: candidate,
          ratedOutfits: outfitProvider.allOutfits,
          hijabiMode: effectiveHijabi,
          count: 20,
        );
        for (int i = 0; i < scored.length; i++) {
          final s = scored[i];
          localOutfits.add(
            _EvaluatedOutfit(
              title: context.l10n.evalOutfitIndexed(i + 1),
              reason: s.breakdown.highlights.take(2).join(' • '),
              pieces: List<ClothingItem>.from(s.pieces),
              season: candidate.seasons.length == 1
                  ? candidate.seasons.first
                  : null,
              occasion: candidate.occasions.length == 1
                  ? candidate.occasions.first
                  : null,
            ),
          );
        }
      }

      setState(() {
        _hasResult = true;
        _isClothingItem = isClothing;
        _warning = warning;
        _candidateItem = candidate;
        _verdict = verdict;
        _fitScore = fitScore;
        _summary = summary;
        _pros = pros;
        _cons = cons;
        _duplicateWarning = duplicateWarning;
        _similarOwned = similarOwned;
        _aiOutfits = aiOutfits;
        _localOutfits = localOutfits;
        _showAlgorithmOutfits = aiOutfits.isEmpty && localOutfits.isNotEmpty;
      });
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.l10n.evalError('$e'))),
      );
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  ClothingItem _buildCandidateItem({
    required Map<String, dynamic>? detected,
    required Uint8List bytes,
    required List<String> allCats,
    required bool isMen,
    required double? price,
  }) {
    final rawCat = (detected?['category'] as String? ?? '').trim();
    final category = allCats.contains(rawCat)
        ? rawCat
        : (rawCat.isNotEmpty ? rawCat : Categories.all.first);

    final rawSub = (detected?['subCategory'] as String? ?? '').trim();
    final validSubs = Categories.subCategoriesFor(category, isMen: isMen);
    final subCategory =
        (rawSub.isNotEmpty && (validSubs == null || validSubs.contains(rawSub)))
        ? rawSub
        : null;

    final rawFit = (detected?['fit'] as String? ?? '').trim();
    final fit = Fits.all.contains(rawFit) ? rawFit : null;

    final rawFabric = (detected?['fabric'] as String? ?? '').trim();
    final fabric = Fabrics.all.contains(rawFabric) ? rawFabric : null;

    final colors = <ClothingColor>[];
    final rawColors = detected?['colors'] as List<dynamic>? ?? const [];
    for (final c in rawColors) {
      if (c is Map<String, dynamic>) {
        final cname = (c['name'] as String? ?? '').trim();
        final chex = (c['hex'] as String? ?? '808080')
            .replaceAll('#', '')
            .toUpperCase();
        final cpct = (c['percentage'] as num?)?.toInt();
        final crole = (c['role'] as String?)?.trim();
        if (cname.isNotEmpty) {
          colors.add(
            ClothingColor(
              name: cname,
              hex: chex,
              percentage: cpct,
              role: (crole != null && crole.isNotEmpty) ? crole : null,
            ),
          );
        }
      }
    }

    final patterns = (detected?['patterns'] as List<dynamic>? ?? const [])
        .map((e) => e.toString().trim())
        .where((p) => p.isNotEmpty)
        .toList();

    final seasons = (detected?['seasons'] as List<dynamic>? ?? const [])
        .map((e) => e.toString().trim())
        .where(Seasons.all.contains)
        .toList();

    final occasions = (detected?['occasions'] as List<dynamic>? ?? const [])
        .map((e) => e.toString().trim())
        .where(Occasions.all.contains)
        .toList();

    final name = (detected?['name'] as String? ?? '').trim();
    final notes = (detected?['notes'] as String? ?? '').trim();
    final now = DateTime.now();

    return ClothingItem(
      uid: '__ephemeral__candidate',
      name: name.isNotEmpty ? name : context.l10n.evalCandidateDefault,
      imagePath: '',
      category: category,
      subCategory: subCategory,
      fit: fit,
      fabric: fabric,
      colors: colors,
      patterns: patterns,
      seasons: seasons,
      occasions: occasions,
      price: price,
      notes: notes.isNotEmpty ? notes : null,
      isWishlist: true,
      createdAt: now,
      updatedAt: now,
      localImageBytes: bytes,
    );
  }

  ClothingItem _copyCandidateWithBytes(ClothingItem src, Uint8List bytes) {
    return ClothingItem(
      uid: src.uid,
      name: src.name,
      imagePath: src.imagePath,
      category: src.category,
      subCategory: src.subCategory,
      fit: src.fit,
      fabric: src.fabric,
      colors: src.colors,
      patterns: src.patterns,
      seasons: src.seasons,
      occasions: src.occasions,
      price: src.price,
      notes: src.notes,
      isWishlist: src.isWishlist,
      createdAt: src.createdAt,
      updatedAt: src.updatedAt,
      localImageBytes: bytes,
    );
  }

  void _applyDisplayBytes(Uint8List bytes) {
    setState(() {
      _displayImageBytes = bytes;
      final current = _candidateItem;
      if (current != null) {
        final updated = _copyCandidateWithBytes(current, bytes);
        _candidateItem = updated;
        for (final o in _aiOutfits) {
          o.pieces = o.pieces.map((p) => p.isEphemeral ? updated : p).toList();
          o.mannequinBytes = null;
          o.preferLayout = false;
        }
        for (final o in _localOutfits) {
          o.pieces = o.pieces.map((p) => p.isEphemeral ? updated : p).toList();
          o.mannequinBytes = null;
          o.preferLayout = false;
        }
      }
    });
  }

  Future<void> _runTouchUp() async {
    final src = _originalImageBytes;
    if (src == null || src.isEmpty) return;
    HapticFeedback.lightImpact();

    setState(() => _touchingUp = true);
    try {
      final touched = await ApiService.touchUpEphemeralImage(
        imageBytes: src,
        filename: _filename,
        category: _candidateItem?.category,
        subCategory: _candidateItem?.subCategory,
        name: _candidateItem?.name,
      );
      AnalyticsService.logEvent('fit_check_touch_up', category: 'ai');
      if (!mounted) return;
      _applyDisplayBytes(touched);
      BillingProvider.maybeOf(context, listen: false)?.load();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.l10n.evalStudioReady)),
      );
    } catch (e) {
      if (!mounted) return;
      if (!handleBillingException(context, e)) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.l10n.evalStudioError('$e'))),
        );
      }
    } finally {
      if (mounted) setState(() => _touchingUp = false);
    }
  }

  Future<void> _openMannequinForOutfit(_EvaluatedOutfit outfit) async {
    final candidate = outfit.pieces
        .cast<ClothingItem?>()
        .firstWhere((p) => p?.isEphemeral == true, orElse: () => _candidateItem);
    if (candidate == null) return;

    final ownedPieces = outfit.pieces.where((p) => !p.isEphemeral).toList();
    final bytes = await showEphemeralMannequinPreviewDialog(
      context,
      candidateItem: candidate,
      ownedPieces: ownedPieces,
      occasion: outfit.occasion,
      season: outfit.season,
    );
    if (bytes != null && mounted) {
      AnalyticsService.logEvent('fit_check_mannequin', category: 'ai');
      setState(() {
        outfit.mannequinBytes = bytes;
        outfit.preferLayout = false;
      });
    }
  }

  Future<void> _promoteToWishlist() async {
    final bytes = _displayImageBytes;
    if (bytes == null || bytes.isEmpty || _promoting) return;
    HapticFeedback.mediumImpact();

    setState(() => _promoting = true);
    try {
      String ext = 'jpg';
      if (_displayImageBytes == _originalImageBytes) {
        final dotIdx = _filename.lastIndexOf('.');
        if (dotIdx >= 0 && dotIdx < _filename.length - 1) {
          ext = _filename.substring(dotIdx + 1).toLowerCase();
        }
      }

      final uploadedPath = await ImageService.uploadBytes(bytes, extension: ext);
      if (!mounted || uploadedPath == null) return;
      AnalyticsService.logEvent('fit_check_saved_wishlist', category: 'wardrobe');

      final c = _candidateItem;
      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => AddItemScreen(
            initialIsWishlist: true,
            initialImagePath: uploadedPath,
            initialName: c?.name,
            initialCategory: c?.category,
            initialSubCategory: c?.subCategory,
            initialFit: c?.fit,
            initialFabric: c?.fabric,
            initialColors: c?.colors,
            initialPatterns: c?.patterns,
            initialSeasons: c?.seasons,
            initialOccasions: c?.occasions,
            initialPrice: c?.price ?? _parsedPrice,
            initialNotes: c?.notes,
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.l10n.evalPromoteError('$e'))),
      );
    } finally {
      if (mounted) setState(() => _promoting = false);
    }
  }

  Color _scoreColor(BuildContext context, int score) {
    if (score >= 75) return GardropColors.success(context);
    if (score >= 55) return Theme.of(context).colorScheme.tertiary;
    if (score >= 35) return GardropColors.warning(context);
    return Theme.of(context).colorScheme.error;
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
        icon: Icon(icon, size: 15, color: Colors.white),
        constraints: const BoxConstraints(minWidth: 30, minHeight: 30),
        padding: EdgeInsets.zero,
        visualDensity: VisualDensity.compact,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final isMen = context.watch<ProfileProvider>().isMen;
    final wardrobe = context.watch<WardrobeProvider>();
    final allOutfits = context.read<OutfitProvider>().allOutfits;
    final taste = PreferenceLearningService.buildProfile(
      allOutfits,
      wardrobe.allItems,
    );

    final activeOutfits =
        _showAlgorithmOutfits ? _localOutfits : _aiOutfits;
    final impactCount = math.max(_aiOutfits.length, _localOutfits.length);
    final scoreColor = _scoreColor(context, _fitScore);
    final isTouchedUp =
        _originalImageBytes != null &&
        _displayImageBytes != null &&
        _displayImageBytes != _originalImageBytes;

    return Scaffold(
      appBar: AppBar(
        title: Text(context.l10n.evalTitle),
        actions: [
          if (_hasResult && _displayImageBytes != null)
            IconButton(
              icon: const Icon(LucideIcons.share2, size: 19),
              tooltip: context.l10n.evalAskFriend,
              onPressed: _openVoteShareSheet,
            ),
          if (!isMen)
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: FilterChip(
                label: Text(context.l10n.commonHijabi),
                selected: _hijabiMode,
                onSelected: _loading
                    ? null
                    : (v) {
                        setState(() => _hijabiMode = v);
                        if (_originalImageBytes != null) {
                          _analyze();
                        }
                      },
              ),
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Fotoğraf seçme / önizleme alanı
          SizedBox(
            height: _displayImageBytes == null ? 210 : 270,
            child:
                (isTouchedUp &&
                    _originalImageBytes != null &&
                    _displayImageBytes != null)
                ? Stack(
                    fit: StackFit.expand,
                    children: [
                      GardropStudioWell(
                        border: Border.all(color: cs.outlineVariant),
                        padding: EdgeInsets.zero,
                        child: BeforeAfterRevealSlider(
                          before: Padding(
                            padding: const EdgeInsets.all(10),
                            child: Image.memory(
                              _originalImageBytes!,
                              fit: BoxFit.contain,
                            ),
                          ),
                          after: Padding(
                            padding: const EdgeInsets.all(10),
                            child: Image.memory(
                              _displayImageBytes!,
                              fit: BoxFit.contain,
                            ),
                          ),
                        ),
                      ),
                      Positioned(
                        bottom: 10,
                        right: 10,
                        child: GardropFrostedIconButton(
                          icon: LucideIcons.camera,
                          tooltip: context.l10n.commonChange,
                          onPressed: (_loading || _touchingUp)
                              ? null
                              : _pickAndAnalyze,
                        ),
                      ),
                    ],
                  )
                : GestureDetector(
                    onTap: (_loading || _touchingUp) ? null : _pickAndAnalyze,
                    child: GardropStudioWell(
                      border: Border.all(color: cs.outlineVariant),
                      padding: _displayImageBytes != null
                          ? const EdgeInsets.all(10)
                          : const EdgeInsets.symmetric(horizontal: 20),
                      child: _displayImageBytes != null
                          ? Stack(
                              fit: StackFit.expand,
                              children: [
                                Image.memory(
                                  _displayImageBytes!,
                                  fit: BoxFit.contain,
                                ),
                                Positioned(
                                  bottom: 4,
                                  right: 4,
                                  child: GardropFrostedIconButton(
                                    icon: LucideIcons.camera,
                                    tooltip: context.l10n.commonChange,
                                    onPressed: (_loading || _touchingUp)
                                        ? null
                                        : _pickAndAnalyze,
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
                                    LucideIcons.searchCheck,
                                    size: 26,
                                    color: cs.secondary,
                                  ),
                                ),
                                const SizedBox(height: 12),
                                Text(
                                  context.l10n.evalEmptyTitle,
                                  style: Theme.of(context).textTheme.titleSmall,
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  context.l10n.evalEmptySub,
                                  textAlign: TextAlign.center,
                                  style: Theme.of(context).textTheme.bodySmall
                                      ?.copyWith(color: cs.onSurfaceVariant),
                                ),
                              ],
                            ),
                    ),
                  ),
          ),

          // Opt-in geçici stüdyo temizleme aksiyonları
          if (_displayImageBytes != null) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: (_loading || _touchingUp) ? null : _runTouchUp,
                    icon: _touchingUp
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(LucideIcons.wand2, size: 18),
                    label: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          _touchingUp
                              ? context.l10n.evalCleaning
                              : context.l10n.evalStudioClean,
                        ),
                        if (!_touchingUp &&
                            !(BillingProvider.maybeOf(context)?.isUnlimited ??
                                false)) ...[
                          const SizedBox(width: 6),
                          const CreditCostPill(credits: 1),
                        ],
                      ],
                    ),
                  ),
                ),
                if (isTouchedUp) ...[
                  const SizedBox(width: 8),
                  TextButton.icon(
                    onPressed: (_loading || _touchingUp)
                        ? null
                        : () => _applyDisplayBytes(_originalImageBytes!),
                    icon: const Icon(LucideIcons.undo2, size: 16),
                    label: Text(context.l10n.evalRevertOriginal),
                  ),
                ],
              ],
            ),
          ],

          const SizedBox(height: 10),

          // İsteğe bağlı fiyat & not girişi
          Card(
            margin: EdgeInsets.zero,
            clipBehavior: Clip.antiAlias,
            child: ExpansionTile(
              title: Text(context.l10n.evalOptionalTitle),
              leading: const Icon(LucideIcons.slidersHorizontal, size: 18),
              childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              children: [
                TextField(
                  controller: _priceController,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: InputDecoration(
                    labelText: context.l10n.evalPriceLabel(
                      context.isEn ? '\$' : '₺',
                    ),
                    prefixText: context.isEn ? '\$ ' : '₺ ',
                    border: const OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _noteController,
                  maxLength: 300,
                  maxLines: 2,
                  decoration: InputDecoration(
                    labelText: context.l10n.evalNoteLabel,
                    hintText: context.l10n.evalNoteHint,
                    border: const OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
                if (_originalImageBytes != null) ...[
                  const SizedBox(height: 6),
                  Align(
                    alignment: Alignment.centerRight,
                    child: FilledButton.tonalIcon(
                      onPressed: _loading ? null : _analyze,
                      icon: const Icon(LucideIcons.refreshCw, size: 16),
                      label: Text(context.l10n.evalReanalyze),
                    ),
                  ),
                ],
              ],
            ),
          ),

          if (_loading) ...[
            const SizedBox(height: 28),
            const Center(child: CircularProgressIndicator()),
            const SizedBox(height: 10),
            Center(child: Text(context.l10n.evalMatching)),
          ],

          if (!_loading && _hasResult) ...[
            const SizedBox(height: 16),

            // Uyarı kartları
            if (!_isClothingItem)
              Card(
                color: cs.errorContainer,
                margin: const EdgeInsets.only(bottom: 12),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        LucideIcons.alertCircle,
                        color: cs.onErrorContainer,
                        size: 20,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          _warning.isNotEmpty
                              ? _warning
                              : context.l10n.evalNotClothing,
                          style: TextStyle(color: cs.onErrorContainer),
                        ),
                      ),
                    ],
                  ),
                ),
              )
            else if (_warning.isNotEmpty)
              Card(
                color: GardropColors.warning(context).withValues(alpha: 0.14),
                margin: const EdgeInsets.only(bottom: 12),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        LucideIcons.info,
                        color: GardropColors.warning(context),
                        size: 18,
                      ),
                      const SizedBox(width: 10),
                      Expanded(child: Text(_warning)),
                    ],
                  ),
                ),
              ),

            // Karar & gerekçe kartı
            Card(
              margin: EdgeInsets.zero,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _candidateItem?.name ??
                                    context.l10n.evalHeadingFallback,
                                style: GardropTypography.editorial(
                                  context,
                                  fontSize: 20,
                                ),
                              ),
                              if (_candidateItem != null) ...[
                                const SizedBox(height: 2),
                                Text(
                                  [
                                    context.locTaxonomy(_candidateItem!.category),
                                    if (_candidateItem!.subCategory != null)
                                      context.locTaxonomy(
                                        _candidateItem!.subCategory!,
                                      ),
                                  ].join(' • '),
                                  style: Theme.of(context).textTheme.bodySmall
                                      ?.copyWith(color: cs.onSurfaceVariant),
                                ),
                              ],
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: scoreColor.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: scoreColor.withValues(alpha: 0.45),
                            ),
                          ),
                          child: Text(
                            '$_fitScore/100',
                            style: TextStyle(
                              color: scoreColor,
                              fontWeight: FontWeight.bold,
                              fontSize: 15,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        if (_verdict.isNotEmpty)
                          Chip(
                            label: Text(
                              _verdict,
                              style: TextStyle(
                                color: scoreColor,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            backgroundColor: scoreColor.withValues(alpha: 0.12),
                            side: BorderSide(
                              color: scoreColor.withValues(alpha: 0.35),
                            ),
                            visualDensity: VisualDensity.compact,
                          ),
                        if (impactCount > 0)
                          Chip(
                            avatar: Icon(
                              LucideIcons.sparkles,
                              size: 14,
                              color: cs.secondary,
                            ),
                            label: Text(
                              context.l10n.evalUnlocksOutfits(impactCount),
                            ),
                            visualDensity: VisualDensity.compact,
                          ),
                        if (_candidateItem != null &&
                            _candidateItem!.colors.isNotEmpty)
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: _candidateItem!.colors.take(3).map((c) {
                              final v = int.tryParse(
                                'FF${c.hex.replaceAll('#', '')}',
                                radix: 16,
                              );
                              return Container(
                                margin: const EdgeInsets.only(right: 4),
                                width: 12,
                                height: 12,
                                decoration: BoxDecoration(
                                  color: v != null ? Color(v) : Colors.grey,
                                  shape: BoxShape.circle,
                                  border: Border.all(color: cs.outlineVariant),
                                ),
                              );
                            }).toList(),
                          ),
                      ],
                    ),
                    if (_summary.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      Text(_summary),
                    ],
                    if (_displayImageBytes != null) ...[
                      const SizedBox(height: 12),
                      OutlinedButton.icon(
                        onPressed: _openVoteShareSheet,
                        icon: const Icon(LucideIcons.share2, size: 15),
                        label: Text(context.l10n.evalAskFriendCard),
                      ),
                    ],
                    if (_pros.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      Text(
                        context.l10n.evalPros,
                        style: Theme.of(context).textTheme.titleSmall,
                      ),
                      const SizedBox(height: 6),
                      ..._pros.map(
                        (p) => Padding(
                          padding: const EdgeInsets.only(bottom: 4),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Icon(
                                LucideIcons.checkCircle2,
                                size: 16,
                                color: GardropColors.success(context),
                              ),
                              const SizedBox(width: 8),
                              Expanded(child: Text(p)),
                            ],
                          ),
                        ),
                      ),
                    ],
                    if (_cons.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      Text(
                        context.l10n.evalCons,
                        style: Theme.of(context).textTheme.titleSmall,
                      ),
                      const SizedBox(height: 6),
                      ..._cons.map(
                        (c) => Padding(
                          padding: const EdgeInsets.only(bottom: 4),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Icon(
                                LucideIcons.alertTriangle,
                                size: 16,
                                color: GardropColors.warning(context),
                              ),
                              const SizedBox(width: 8),
                              Expanded(child: Text(c)),
                            ],
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 6),
                    Align(
                      alignment: Alignment.centerRight,
                      child: ReportAiContentButton(
                        feature: 'evaluate_addition',
                        contentSnippet: _summary,
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // "Dolabında Benzeri Var" anti-duplicate şeridi
            if (_similarOwned.isNotEmpty) ...[
              const SizedBox(height: 18),
              Text(
                context.l10n.evalSimilarTitle(_similarOwned.length),
                style: Theme.of(context).textTheme.titleSmall,
              ),
              if (_duplicateWarning.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(
                  _duplicateWarning,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: cs.onSurfaceVariant,
                  ),
                ),
              ],
              const SizedBox(height: 10),
              SizedBox(
                height: 168,
                child: ListView.builder(
                  scrollDirection: Axis.horizontal,
                  itemCount: _similarOwned.length,
                  itemBuilder: (context, index) {
                    final it = _similarOwned[index];
                    return SizedBox(
                      width: 118,
                      child: Card(
                        margin: const EdgeInsets.only(right: 10),
                        clipBehavior: Clip.antiAlias,
                        child: InkWell(
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => ClothingDetailScreen(item: it),
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Expanded(
                                child: ServerImage(
                                  imagePath: it.imagePath,
                                  thumbnail: true,
                                  fit: BoxFit.cover,
                                ),
                              ),
                              Padding(
                                padding: const EdgeInsets.fromLTRB(8, 6, 8, 6),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      it.name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: Theme.of(
                                        context,
                                      ).textTheme.labelSmall,
                                    ),
                                    Text(
                                      context.l10n.commonWornTimes(it.timesWorn),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: Theme.of(context)
                                          .textTheme
                                          .labelSmall
                                          ?.copyWith(
                                            fontSize: 10,
                                            color: cs.onSurfaceVariant,
                                          ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],

            // Önerilen kombin ızgarası
            if (_aiOutfits.isNotEmpty || _localOutfits.isNotEmpty) ...[
              const SizedBox(height: 20),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    context.l10n.evalSuggestedOutfits,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  if (_localOutfits.isNotEmpty && _aiOutfits.isNotEmpty)
                    SegmentedButton<bool>(
                      showSelectedIcon: false,
                      segments: [
                        ButtonSegment(
                          value: false,
                          label: Text('AI (${_aiOutfits.length})'),
                        ),
                        ButtonSegment(
                          value: true,
                          label: Text(
                            context.l10n.evalAlgorithmTab(_localOutfits.length),
                          ),
                        ),
                      ],
                      selected: {_showAlgorithmOutfits},
                      onSelectionChanged: (s) =>
                          setState(() => _showAlgorithmOutfits = s.first),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              LayoutBuilder(
                builder: (context, constraints) {
                  final w = constraints.maxWidth;
                  final crossAxisCount = w >= 900
                      ? 4
                      : w >= 600
                      ? 3
                      : 2;
                  return GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: crossAxisCount,
                      childAspectRatio: 0.46,
                      crossAxisSpacing: 12,
                      mainAxisSpacing: 12,
                    ),
                    itemCount: activeOutfits.length,
                    itemBuilder: (context, index) {
                      final o = activeOutfits[index];
                      final breakdown = OutfitScoringService.evaluate(
                        pieces: o.pieces,
                        season: o.season,
                        occasion: o.occasion,
                        tasteProfile: taste,
                      );
                      final hasMannequin = o.mannequinBytes != null;
                      final showingMannequin = hasMannequin && !o.preferLayout;
                      final meta = [
                        if (o.occasion != null)
                          context.locTaxonomy(o.occasion!),
                        if (o.season != null) context.locTaxonomy(o.season!),
                      ].join(' • ');

                      return Card(
                        margin: EdgeInsets.zero,
                        clipBehavior: Clip.antiAlias,
                        child: InkWell(
                          onTap: () {
                            Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => SuggestionDetailScreen(
                                  pieces: o.pieces,
                                  displayScore: breakdown.displayScore,
                                  breakdown: breakdown,
                                  wishlistMode: true,
                                  occasion: o.occasion,
                                  season: o.season,
                                  initialMannequinBytes: o.mannequinBytes,
                                  onMannequinGenerated: (bytes) {
                                    if (!mounted) return;
                                    setState(() {
                                      o.mannequinBytes = bytes;
                                      o.preferLayout = false;
                                    });
                                  },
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
                                    showingMannequin
                                        ? Image.memory(
                                            o.mannequinBytes!,
                                            fit: BoxFit.cover,
                                          )
                                        : OutfitCollage(
                                            items: o.pieces,
                                            height: null,
                                          ),
                                    Positioned(
                                      top: 6,
                                      left: 6,
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 7,
                                          vertical: 3,
                                        ),
                                        decoration: BoxDecoration(
                                          color: Colors.black.withValues(
                                            alpha: 0.65,
                                          ),
                                          borderRadius: BorderRadius.circular(
                                            10,
                                          ),
                                        ),
                                        child: Text(
                                          '${breakdown.displayScore}/100',
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontSize: 10,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                    ),
                                    Positioned(
                                      top: 6,
                                      right: 6,
                                      child: (!hasMannequin &&
                                              !(BillingProvider.maybeOf(
                                                    context,
                                                  )?.isUnlimited ??
                                                  false))
                                          ? Material(
                                              color: Colors.black.withValues(
                                                alpha: 0.65,
                                              ),
                                              borderRadius:
                                                  BorderRadius.circular(10),
                                              child: InkWell(
                                                borderRadius:
                                                    BorderRadius.circular(10),
                                                onTap: () =>
                                                    _openMannequinForOutfit(o),
                                                child: Padding(
                                                  padding: const EdgeInsets.symmetric(
                                                    horizontal: 7,
                                                    vertical: 3,
                                                  ),
                                                  child: Row(
                                                    mainAxisSize:
                                                        MainAxisSize.min,
                                                    children: [
                                                      const Icon(
                                                        LucideIcons.shirt,
                                                        size: 11,
                                                        color: Colors.white,
                                                      ),
                                                      const SizedBox(width: 4),
                                                      Text(
                                                        context.l10n.commonCredits(2),
                                                        style: const TextStyle(
                                                          color: Colors.white,
                                                          fontSize: 10,
                                                          fontWeight:
                                                              FontWeight.w600,
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                              ),
                                            )
                                          : _overlayIconButton(
                                              icon: showingMannequin
                                                  ? LucideIcons.layoutGrid
                                                  : LucideIcons.shirt,
                                              tooltip: hasMannequin
                                                  ? (showingMannequin
                                                      ? context.l10n.outfitsToCollage
                                                      : context.l10n.outfitsToMannequin)
                                                  : context.l10n.evalViewOnMannequin,
                                              onPressed: () {
                                                if (hasMannequin) {
                                                  setState(
                                                    () => o.preferLayout =
                                                        !o.preferLayout,
                                                  );
                                                } else {
                                                  _openMannequinForOutfit(o);
                                                }
                                              },
                                            ),
                                    ),
                                  ],
                                ),
                              ),
                              Padding(
                                padding: const EdgeInsets.fromLTRB(
                                  10,
                                  8,
                                  10,
                                  10,
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      o.title,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: Theme.of(
                                        context,
                                      ).textTheme.titleSmall,
                                    ),
                                    if (o.reason.isNotEmpty) ...[
                                      const SizedBox(height: 2),
                                      Text(
                                        o.reason,
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: Theme.of(context)
                                            .textTheme
                                            .bodySmall
                                            ?.copyWith(
                                              fontSize: 11,
                                              color: cs.onSurfaceVariant,
                                            ),
                                      ),
                                    ],
                                    if (meta.isNotEmpty) ...[
                                      const SizedBox(height: 4),
                                      Text(
                                        meta,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: Theme.of(context)
                                            .textTheme
                                            .labelSmall
                                            ?.copyWith(
                                              fontSize: 10,
                                              color: cs.outline,
                                            ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  );
                },
              ),
            ],

            const SizedBox(height: 12),
          ],
        ],
      ),
      bottomNavigationBar: (!_loading && _hasResult)
          ? GardropBottomActionBar(
              secondary: OutlinedButton.icon(
                onPressed: (_loading || _promoting) ? null : _pickAndAnalyze,
                icon: const Icon(LucideIcons.camera, size: 17),
                label: Text(context.l10n.evalNewPhoto),
              ),
              primary: FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: cs.secondary,
                  foregroundColor: cs.onSecondary,
                ),
                onPressed: (_loading || _promoting || _touchingUp)
                    ? null
                    : _promoteToWishlist,
                icon: _promoting
                    ? SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: cs.onSecondary,
                        ),
                      )
                    : const Icon(LucideIcons.shoppingBag, size: 17),
                label: Text(
                  _promoting
                      ? context.l10n.commonSaving
                      : context.l10n.evalSaveToWishlist,
                ),
              ),
            )
          : null,
    );
  }
}
