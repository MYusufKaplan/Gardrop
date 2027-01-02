import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../../design_system/gardrop_components.dart';
import '../../design_system/gardrop_theme.dart';
import '../../l10n/l10n_helper.dart';
import '../../models/clothing_item.dart';
import '../../providers/calendar_provider.dart';
import '../../providers/outfit_provider.dart';
import '../../providers/profile_provider.dart';
import '../../providers/wardrobe_provider.dart';
import '../../services/analytics_service.dart';
import '../../services/api_service.dart';
import '../../services/outfit_scoring_service.dart';
import '../../services/preference_learning_service.dart';
import '../../services/speech_service.dart';
import '../../services/weather_service.dart';
import '../../widgets/billing/billing_prompt_helper.dart';
import '../../widgets/outfit_collage.dart';
import '../../widgets/report_ai_content_button.dart';
import '../../widgets/server_image.dart';
import '../wardrobe/clothing_detail_screen.dart';
import 'smart_suggest_screen.dart';
import 'suggestion_detail_screen.dart';

class _WarpingOutfit {
  final String title;
  final String reason;
  List<ClothingItem> pieces;
  final String? occasion;
  final String? season;
  bool saved = false;

  _WarpingOutfit({
    required this.title,
    required this.reason,
    required this.pieces,
    this.occasion,
    this.season,
  });
}

/// Türkçe sesli komutlarla ekrandaki kombin veya kıyafet kataloğunu
/// anlık olarak şekillendiren (warping) akıllı gardırop asistanı.
class VoiceStylistScreen extends StatefulWidget {
  final WeatherSnapshot? initialWeather;

  const VoiceStylistScreen({super.key, this.initialWeather});

  @override
  State<VoiceStylistScreen> createState() => _VoiceStylistScreenState();
}

class _VoiceStylistScreenState extends State<VoiceStylistScreen> {
  final _textController = TextEditingController();
  final List<Map<String, String>> _history = [];

  bool _listening = false;
  bool _processing = false;
  bool _hijabiMode = false;
  String _liveTranscript = '';
  String? _summary;
  String _mode = 'outfits'; // 'outfits' | 'items'
  List<String> _activeChips = [];
  List<_WarpingOutfit> _outfits = [];
  List<ClothingItem> _items = [];
  WeatherSnapshot? _weather;

  List<String> _quickVoiceHints(BuildContext context) => [
    context.l10n.voiceHint1,
    context.l10n.voiceHint2,
    context.l10n.voiceHint3,
    context.l10n.voiceHint4,
    context.l10n.voiceHint5,
  ];

  @override
  void initState() {
    super.initState();
    _hijabiMode = context.read<ProfileProvider>().hijabiMode;
    _weather = widget.initialWeather;
    if (_weather == null) {
      WeatherService.fetchCurrentWeather().then((w) {
        if (mounted && w != null) setState(() => _weather = w);
      });
    }
  }

  @override
  void dispose() {
    SpeechService.stopListening();
    _textController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final isMen = context.watch<ProfileProvider>().isMen;

    return Scaffold(
      appBar: AppBar(
        title: Text(context.l10n.voiceTitle),
        actions: [
          if (!isMen) ...[
            FilterChip(
              label: Text(context.l10n.commonHijabi),
              selected: _hijabiMode,
              onSelected: (v) => setState(() => _hijabiMode = v),
            ),
            const SizedBox(width: 8),
          ],
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: FilledButton.tonalIcon(
              onPressed: _endConversation,
              style: FilledButton.styleFrom(
                backgroundColor: cs.errorContainer,
                foregroundColor: cs.onErrorContainer,
              ),
              icon: const Icon(LucideIcons.phoneOff, size: 16),
              label: Text(context.l10n.voiceEnd),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          // Aktif filtre etiketleri (üst şerit)
          AnimatedSize(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            child: _activeChips.isEmpty
                ? const SizedBox.shrink()
                : SizedBox(
                    height: 44,
                    child: ListView(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.fromLTRB(16, 4, 12, 4),
                      children: _activeChips
                          .map(
                            (c) => Padding(
                              padding: const EdgeInsets.only(right: 6),
                              child: Chip(
                                label: Text(
                                  c,
                                  style: const TextStyle(fontSize: 11.5),
                                ),
                                backgroundColor: cs.secondaryContainer
                                    .withValues(alpha: 0.55),
                                side: BorderSide(
                                  color: cs.secondary.withValues(alpha: 0.28),
                                ),
                                visualDensity: VisualDensity.compact,
                              ),
                            ),
                          )
                          .toList(),
                    ),
                  ),
          ),

          // Canlı Şekillenen Katalog Alanı
          Expanded(
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 320),
              switchInCurve: Curves.easeOutCubic,
              switchOutCurve: Curves.easeInCubic,
              child: _outfits.isEmpty && _items.isEmpty
                  ? _buildEmptyHints(cs)
                  : _mode == 'items'
                  ? _buildItemsCatalog(cs)
                  : _buildOutfitsCatalog(cs),
            ),
          ),

          // Başparmak bölgesine sabitlenmiş Warm Terracotta Sesli Kontrol Barı
          Container(
            decoration: BoxDecoration(
              color: Theme.of(context).brightness == Brightness.dark
                  ? GardropColors.darkCard
                  : GardropColors.lightCard,
              border: Border(
                top: BorderSide(
                  color: _listening
                      ? cs.secondary
                      : cs.secondary.withValues(alpha: 0.30),
                  width: _listening ? 1.5 : 1,
                ),
              ),
            ),
            child: SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        GestureDetector(
                          onTap: _processing ? null : _toggleMic,
                          child: AnimatedScale(
                            scale: _listening ? 1.08 : 1.0,
                            duration: const Duration(milliseconds: 220),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 220),
                              width: 52,
                              height: 52,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: _listening ? cs.error : cs.secondary,
                                boxShadow: _listening
                                    ? [
                                        BoxShadow(
                                          color: cs.error.withValues(
                                            alpha: 0.38,
                                          ),
                                          blurRadius: 16,
                                          spreadRadius: 2,
                                        ),
                                      ]
                                    : null,
                              ),
                              child: _processing
                                  ? Padding(
                                      padding: const EdgeInsets.all(14),
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2.5,
                                        color: cs.onSecondary,
                                      ),
                                    )
                                  : Icon(
                                      _listening
                                          ? LucideIcons.square
                                          : LucideIcons.mic,
                                      color: _listening
                                          ? cs.onError
                                          : cs.onSecondary,
                                      size: 22,
                                    ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _listening
                                    ? (_liveTranscript.isEmpty
                                          ? context.l10n.voiceListening
                                          : _liveTranscript)
                                    : (_summary ??
                                          context.l10n.voiceDefaultSummary),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(context).textTheme.bodyMedium
                                    ?.copyWith(
                                      color: cs.onSurface,
                                      fontWeight: FontWeight.w600,
                                    ),
                              ),
                              if (_weather != null) ...[
                                const SizedBox(height: 2),
                                Text(
                                  '${_weather!.city} • ${_weather!.tempC.toStringAsFixed(0)}°C • ${_weather!.stylistNote}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: Theme.of(context).textTheme.bodySmall
                                      ?.copyWith(color: cs.onSurfaceVariant),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ),
                    if (_outfits.isNotEmpty || _items.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Align(
                        alignment: Alignment.centerRight,
                        child: ReportAiContentButton(
                          feature: 'voice_session',
                          contentSnippet: _summary,
                        ),
                      ),
                    ],
                    const SizedBox(height: 10),
                    TextField(
                      controller: _textController,
                      textInputAction: TextInputAction.send,
                      onSubmitted: _submitUtterance,
                      decoration: InputDecoration(
                        hintText: context.l10n.voiceTextHint,
                        isDense: true,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                        suffixIcon: IconButton(
                          icon: Icon(
                            LucideIcons.send,
                            size: 18,
                            color: cs.secondary,
                          ),
                          onPressed: _processing
                              ? null
                              : () => _submitUtterance(_textController.text),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyHints(ColorScheme cs) {
    return Center(
      key: const ValueKey('empty'),
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(LucideIcons.mic, size: 52, color: cs.secondary),
            const SizedBox(height: 12),
            Text(
              context.l10n.voiceEmptyTitle,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 6),
            Text(
              context.l10n.voiceEmptySub,
              textAlign: TextAlign.center,
              style: Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(color: cs.onSurfaceVariant),
            ),
            const SizedBox(height: 18),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              alignment: WrapAlignment.center,
              children: _quickVoiceHints(context)
                  .map(
                    (hint) => ActionChip(
                      avatar: const Icon(LucideIcons.mic, size: 14),
                      label: Text(hint),
                      onPressed: () => _submitUtterance(hint),
                    ),
                  )
                  .toList(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildItemsCatalog(ColorScheme cs) {
    return GridView.builder(
      key: ValueKey('items_${_items.map((e) => e.uid).join(',')}'),
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: 200,
        crossAxisSpacing: 12,
        mainAxisSpacing: 12,
        childAspectRatio: 0.68,
      ),
      itemCount: _items.length,
      itemBuilder: (context, index) {
        final item = _items[index];
        return Card(
          margin: EdgeInsets.zero,
          child: InkWell(
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => ClothingDetailScreen(item: item)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: GardropStudioWell(
                    padding: const EdgeInsets.all(6),
                    child: ServerImage(
                      imagePath: item.imagePath,
                      thumbnail: true,
                      fit: BoxFit.contain,
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.name,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 4),
                      SizedBox(
                        width: double.infinity,
                        child: TextButton(
                          style: TextButton.styleFrom(
                            padding: EdgeInsets.zero,
                            visualDensity: VisualDensity.compact,
                          ),
                          onPressed: () {
                            Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) =>
                                    SmartSuggestScreen(pinnedItem: item),
                              ),
                            );
                          },
                          child: Text(context.l10n.voiceBuildOutfit),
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
    );
  }

  Widget _buildOutfitsCatalog(ColorScheme cs) {
    final wardrobe = context.read<WardrobeProvider>();
    final outfitProvider = context.read<OutfitProvider>();
    final taste = PreferenceLearningService.buildProfile(
      outfitProvider.allOutfits,
      wardrobe.allItems,
    );

    return LayoutBuilder(
      key: ValueKey(
        'outfits_${_outfits.map((o) => o.pieces.map((p) => p.uid).join('-')).join('|')}',
      ),
      builder: (context, constraints) {
        final w = constraints.maxWidth;
        final crossAxisCount = w >= 1100
            ? 4
            : w >= 760
            ? 3
            : 2;
        return GridView.builder(
          padding: const EdgeInsets.fromLTRB(12, 4, 12, 20),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: crossAxisCount,
            childAspectRatio: 0.46,
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
          ),
          itemCount: _outfits.length,
          itemBuilder: (context, index) =>
              _buildOutfitCard(_outfits[index], index, taste),
        );
      },
    );
  }

  Widget _buildOutfitCard(
    _WarpingOutfit sug,
    int index,
    UserTasteProfile taste,
  ) {
    final breakdown = OutfitScoringService.evaluate(
      pieces: sug.pieces,
      season: sug.season,
      occasion: sug.occasion,
      tasteProfile: taste,
    );
    final score = breakdown.displayScore;
    final scoreColor = score >= 70
        ? GardropColors.success(context)
        : score >= 50
        ? GardropColors.warning(context)
        : Theme.of(context).colorScheme.error;

    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () {
          Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => SuggestionDetailScreen(
                pieces: sug.pieces,
                displayScore: score,
                breakdown: breakdown,
                occasion: sug.occasion,
                season: sug.season,
              ),
            ),
          );
        },
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: OutfitCollage(
                items: sug.pieces,
                height: null,
                layout: OutfitCollageLayout.headToToe,
                showLabels: false,
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          '${index + 1}. ${sug.title}',
                          style: Theme.of(context).textTheme.titleSmall,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 4),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: scoreColor.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          '$score',
                          style: TextStyle(
                            color: scoreColor,
                            fontWeight: FontWeight.bold,
                            fontSize: 11,
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (sug.reason.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      sug.reason,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        fontSize: 11,
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Expanded(
                        child: FilledButton.tonalIcon(
                          style: FilledButton.styleFrom(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                            visualDensity: VisualDensity.compact,
                          ),
                          onPressed: sug.saved ? null : () => _saveOutfit(sug),
                          icon: Icon(
                            sug.saved
                                ? LucideIcons.check
                                : LucideIcons.save,
                            size: 14,
                          ),
                          label: Text(
                            sug.saved
                                ? context.l10n.commonSaved
                                : context.l10n.commonSave,
                            style: const TextStyle(fontSize: 12),
                          ),
                        ),
                      ),
                      const SizedBox(width: 4),
                      IconButton.outlined(
                        visualDensity: VisualDensity.compact,
                        tooltip: context.l10n.voicePlanToday,
                        onPressed: () => _logToday(sug),
                        icon: const Icon(LucideIcons.calendarPlus, size: 15),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _toggleMic() {
    if (_listening) {
      SpeechService.stopListening();
      setState(() => _listening = false);
      return;
    }

    if (!SpeechService.isSupported) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(context.l10n.voiceWebUnsupported),
        ),
      );
      return;
    }

    setState(() {
      _listening = true;
      _liveTranscript = '';
    });

    SpeechService.startListening(
      onInterim: (text) {
        if (mounted) setState(() => _liveTranscript = text);
      },
      onFinal: (finalText) {
        if (!mounted) return;
        setState(() {
          _listening = false;
          _liveTranscript = finalText;
        });
        _submitUtterance(finalText);
      },
      onError: (err) {
        if (!mounted) return;
        setState(() => _listening = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(err)),
        );
      },
      onEnd: () {
        if (mounted && _listening) {
          setState(() => _listening = false);
        }
      },
    );
  }

  Future<void> _submitUtterance(String rawText) async {
    final utterance = rawText.trim();
    if (utterance.isEmpty || _processing) return;

    _textController.clear();
    setState(() => _processing = true);
    AnalyticsService.logEvent('voice_stylist_turn', category: 'ai');

    try {
      final currentState = {
        'mode': _mode,
        'activeChips': _activeChips,
        'displayedItemUids': _items.map((i) => i.uid).toList(),
        'displayedOutfits': _outfits
            .map(
              (o) => {
                'title': o.title,
                'reason': o.reason,
                'pieceUids': o.pieces.map((p) => p.uid).toList(),
                'occasion': o.occasion ?? '',
                'season': o.season ?? '',
              },
            )
            .toList(),
      };

      final isMen = context.read<ProfileProvider>().isMen;
      final res = await ApiService.voiceSession(
        utterance: utterance,
        history: _history,
        currentState: currentState,
        hijabiMode: isMen ? false : _hijabiMode,
        weather: _weather?.toJson(),
      );

      if (!mounted) return;
      final wardrobe = context.read<WardrobeProvider>();
      final byUid = <String, ClothingItem>{
        for (final item in wardrobe.ownedItems) item.uid: item,
      };

      final shouldEnd = res['shouldEnd'] == true;
      final summary = (res['summary'] as String?) ?? '';
      final mode = (res['mode'] as String?) ?? 'outfits';
      final chips = (res['activeChips'] as List<dynamic>? ?? const [])
          .map((e) => e.toString())
          .where((e) => e.isNotEmpty)
          .toList();

      final newItems = (res['itemUids'] as List<dynamic>? ?? const [])
          .map((u) => byUid[u.toString()])
          .whereType<ClothingItem>()
          .toList();

      final rawOutfits =
          (res['suggestedOutfits'] as List<dynamic>?) ?? const [];
      final newOutfits = <_WarpingOutfit>[];
      for (final raw in rawOutfits) {
        if (raw is! Map<String, dynamic>) continue;
        final pieces = (raw['pieceUids'] as List<dynamic>? ?? const [])
            .map((u) => byUid[u.toString()])
            .whereType<ClothingItem>()
            .toList();
        if (pieces.length < 2) continue;
        newOutfits.add(
          _WarpingOutfit(
            title:
                raw['title'] as String? ??
                context.l10n.voiceDefaultOutfitTitle,
            reason: raw['reason'] as String? ?? '',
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

      _history.add({'role': 'user', 'text': utterance});
      _history.add({'role': 'assistant', 'text': summary});

      setState(() {
        _processing = false;
        if (summary.isNotEmpty) _summary = summary;
        if (!shouldEnd) {
          _mode = mode;
          _activeChips = chips;
          _items = newItems;
          _outfits = newOutfits;
        }
      });

      if (shouldEnd) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              summary.isNotEmpty ? summary : context.l10n.voiceSessionEnded,
            ),
          ),
        );
        Navigator.pop(context);
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _processing = false);
      if (!handleBillingException(context, e)) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.l10n.voiceError('$e'))),
        );
      }
    }
  }

  void _endConversation() {
    SpeechService.stopListening();
    Navigator.pop(context);
  }

  Future<void> _saveOutfit(_WarpingOutfit sug) async {
    final provider = context.read<OutfitProvider>();
    final created = await provider.createOutfit(
      name: sug.title,
      clothingItemUids: sug.pieces.map((p) => p.uid).toList(),
      occasion: sug.occasion,
      season: sug.season,
    );
    if (mounted) {
      AnalyticsService.logEvent('voice_stylist_outfit_saved', category: 'outfit');
      setState(() => sug.saved = true);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.l10n.commonSavedNamed(created.name))),
      );
    }
  }

  Future<void> _logToday(_WarpingOutfit sug) async {
    final provider = context.read<OutfitProvider>();
    final calendar = context.read<CalendarProvider>();
    final created = await provider.createOutfit(
      name: sug.title,
      clothingItemUids: sug.pieces.map((p) => p.uid).toList(),
      occasion: sug.occasion,
      season: sug.season,
    );
    await calendar.logOutfitForDate(DateTime.now(), created.uid);
    if (mounted) {
      AnalyticsService.logEvent('voice_stylist_logged_today', category: 'engagement');
      setState(() => sug.saved = true);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.l10n.voiceLoggedToday)),
      );
    }
  }
}
