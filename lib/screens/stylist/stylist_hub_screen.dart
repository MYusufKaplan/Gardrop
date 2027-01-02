import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../../design_system/gardrop_components.dart';
import '../../design_system/gardrop_theme.dart';
import '../../l10n/l10n_helper.dart';
import '../../models/clothing_item.dart';
import '../../models/outfit.dart';
import '../../providers/calendar_provider.dart';
import '../../providers/outfit_provider.dart';
import '../../providers/profile_provider.dart';
import '../../providers/wardrobe_provider.dart';
import '../../services/analytics_service.dart';
import '../../services/daily_looks_service.dart';
import '../../services/weather_service.dart';
import '../../widgets/outfit_collage.dart';
import '../../widgets/quick_wear_log_sheet.dart';
import '../../widgets/server_image.dart';
import '../outfits/outfit_reel_screen.dart';
import '../outfits/recreate_outfit_screen.dart';
import '../outfits/smart_suggest_screen.dart';
import '../outfits/suggestion_detail_screen.dart';
import '../outfits/trip_capsule_screen.dart';
import '../outfits/voice_stylist_screen.dart';
import '../wardrobe/evaluate_addition_screen.dart';

/// Shows a clean Surprise Outfit modal bottom sheet shared by Stylist Hub & Outfits.
void showSurpriseOutfitSheet(BuildContext context) {
  final outfitProvider = context.read<OutfitProvider>();
  final wardrobeProvider = context.read<WardrobeProvider>();

  final randomOutfit = outfitProvider.generateRandomOutfit(
    wardrobeProvider.ownedItems,
  );

  if (randomOutfit == null) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(context.l10n.stylistSurpriseNeedPieces),
      ),
    );
    return;
  }

  HapticFeedback.lightImpact();
  final items = wardrobeProvider.getItemsByUids(randomOutfit.clothingItemUids);
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (ctx) => _SurpriseOutfitSheet(
      outfit: randomOutfit,
      items: items,
      onSave: () async {
        await outfitProvider.createOutfit(
          name: context.l10n.stylistSurpriseTitle,
          clothingItemUids: randomOutfit.clothingItemUids,
        );
        if (context.mounted) {
          Navigator.pop(ctx);
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(context.l10n.stylistOutfitSaved)),
          );
        }
      },
      onShuffle: () {
        Navigator.pop(ctx);
        showSurpriseOutfitSheet(context);
      },
    ),
  );
}

class StylistHubScreen extends StatefulWidget {
  const StylistHubScreen({super.key});

  @override
  State<StylistHubScreen> createState() => _StylistHubScreenState();
}

class _StylistHubScreenState extends State<StylistHubScreen> {
  static const _monthsUpperTr = [
    'OCAK',
    'ŞUBAT',
    'MART',
    'NİSAN',
    'MAYIS',
    'HAZİRAN',
    'TEMMUZ',
    'AĞUSTOS',
    'EYLÜL',
    'EKİM',
    'KASIM',
    'ARALIK',
  ];

  static const _monthsUpperEn = [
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

  WeatherSnapshot? _weather;
  bool _forceRefreshDaily = false;

  @override
  void initState() {
    super.initState();
    WeatherService.fetchCurrentWeather().then((w) {
      if (mounted && w != null) setState(() => _weather = w);
    });
  }

  String _greeting(BuildContext context) {
    final hour = DateTime.now().hour;
    if (hour < 12) return context.l10n.stylistGreetingMorning;
    if (hour < 18) return context.l10n.stylistGreetingAfternoon;
    return context.l10n.stylistGreetingEvening;
  }

  String _eyebrowText(BuildContext context) {
    final now = DateTime.now();
    final datePart = context.isEn
        ? '${_monthsUpperEn[now.month - 1]} ${now.day}'
        : '${now.day} ${_monthsUpperTr[now.month - 1]}';
    if (_weather == null) return datePart;
    final city = context.isEn
        ? _weather!.city.toUpperCase()
        : GardropTypography.toUpperTr(_weather!.city);
    final temp = '${_weather!.tempC.toStringAsFixed(0)}°C';
    return '$datePart  ·  $city  ·  $temp';
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final owned = context.watch<WardrobeProvider>().ownedItems;
    final allOutfits = context.watch<OutfitProvider>().allOutfits;
    final hijabiMode = context.watch<ProfileProvider>().hijabiMode;
    final cal = context.watch<CalendarProvider>();
    final recentUids = <String>{
      for (final p in cal.recentlyWornMainPieces(owned, allOutfits)) p.uid,
    };
    final dailyLooks = DailyLooksService.forToday(
      ownedItems: owned,
      ratedOutfits: allOutfits,
      recentlyWornUids: recentUids,
      weather: _weather,
      hijabiMode: hijabiMode,
      forceRefresh: _forceRefreshDaily,
    );
    if (_forceRefreshDaily) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _forceRefreshDaily = false;
      });
    }
    final unworn = owned.where((i) => i.timesWorn == 0).take(8).toList();

    return Scaffold(
      appBar: AppBar(
        title: Text(
          context.l10n.navStylist,
          style: GardropTypography.editorial(
            context,
            fontSize: 24,
            fontWeight: FontWeight.w500,
          ),
        ),
        actions: const [GardropSettingsAvatarButton()],
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          final w = await WeatherService.fetchCurrentWeather();
          if (mounted && w != null) setState(() => _weather = w);
        },
        child: ListView(
          padding: EdgeInsets.fromLTRB(
            16,
            6,
            16,
            96 + MediaQuery.paddingOf(context).bottom,
          ),
          children: [
            // Borderless Editorial Masthead
            Text(_eyebrowText(context), style: GardropTypography.eyebrow(context)),
            const SizedBox(height: 6),
            Text(
              _greeting(context),
              style: GardropTypography.italicEditorial(
                context,
                fontSize: 40,
                fontWeight: FontWeight.w400,
              ).copyWith(height: 1.05),
            ),
            const SizedBox(height: 8),
            Text(
              _weather?.stylistNote ?? context.l10n.stylistDefaultSub,
              style: tt.bodyMedium?.copyWith(
                color: cs.onSurfaceVariant,
                height: 1.42,
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  flex: 3,
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: cs.secondary,
                      foregroundColor: cs.onSecondary,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(
                          GardropRadii.button,
                        ),
                      ),
                    ),
                    onPressed: () {
                      Navigator.of(context, rootNavigator: true).push(
                        MaterialPageRoute(
                          settings: const RouteSettings(name: 'smart_suggest'),
                          builder: (_) =>
                              SmartSuggestScreen(weather: _weather),
                        ),
                      );
                    },
                    icon: const Icon(LucideIcons.sparkles, size: 16),
                    label: Text(
                      context.l10n.stylistWhatToWear,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  flex: 2,
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(
                          GardropRadii.button,
                        ),
                      ),
                    ),
                    onPressed: () => showQuickWearLogSheet(context),
                    icon: const Icon(LucideIcons.calendarCheck, size: 15),
                    label: Text(
                      context.l10n.stylistWoreToday,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 22),

            // Daily 8 AM 3-Outfit Weather Carousel (zero AI cost)
            if (dailyLooks.isNotEmpty) ...[
              Row(
                children: [
                  Expanded(
                    child: Text(
                      context.l10n.stylistDailyHeader(dailyLooks.length),
                      style: GardropTypography.eyebrow(context),
                    ),
                  ),
                  InkWell(
                    onTap: () {
                      HapticFeedback.selectionClick();
                      setState(() {
                        DailyLooksService.clearCache();
                        _forceRefreshDaily = true;
                      });
                    },
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 2),
                      child: Text(
                        context.l10n.stylistRefresh,
                        style: tt.labelSmall?.copyWith(
                          color: cs.secondary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              SizedBox(
                height: 252,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: dailyLooks.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 12),
                  itemBuilder: (context, idx) {
                    final pick = dailyLooks[idx];
                    final s = pick.outfit;
                    final scoreColor = s.displayScore >= 70
                        ? GardropColors.success(context)
                        : s.displayScore >= 50
                        ? GardropColors.warning(context)
                        : cs.error;
                    return SizedBox(
                      width: 248,
                      child: InkWell(
                        borderRadius: BorderRadius.circular(GardropRadii.folio),
                        onTap: () {
                          Navigator.of(context, rootNavigator: true).push(
                            MaterialPageRoute(
                              settings: const RouteSettings(name: 'suggestion_detail'),
                              builder: (_) => SuggestionDetailScreen(
                                pieces: s.pieces,
                                displayScore: s.displayScore,
                                breakdown: s.breakdown,
                                season: _weather?.recommendedSeason,
                              ),
                            ),
                          );
                        },
                        child: Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: Theme.of(context).cardTheme.color,
                            borderRadius: BorderRadius.circular(
                              GardropRadii.folio,
                            ),
                            border: Border.all(color: cs.outlineVariant),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      pick.badge,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: GardropTypography.eyebrow(
                                        context,
                                        fontSize: 8.8,
                                      ),
                                    ),
                                  ),
                                  Text(
                                    '${s.displayScore}',
                                    style: GardropTypography.numericEditorial(
                                      context,
                                      fontSize: 18,
                                      color: scoreColor,
                                    ).copyWith(height: 1.0),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Expanded(
                                child: GardropStudioWell(
                                  radius: GardropRadii.gallery,
                                  padding: const EdgeInsets.all(4),
                                  child: OutfitCollage(
                                    items: s.pieces,
                                    height: null,
                                    showLabels: false,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 8),
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      s.pieces
                                          .map((e) => e.name)
                                          .take(2)
                                          .join(' · '),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: tt.bodySmall?.copyWith(
                                        color: cs.onSurfaceVariant,
                                      ),
                                    ),
                                  ),
                                  Icon(
                                    LucideIcons.arrowRight,
                                    size: 13,
                                    color: cs.secondary,
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 20),
            ],

            // Dramatic Matte Espresso Voice Stylist Folio Band
            AtelierEspressoFolio(
              onTap: () {
                Navigator.of(context, rootNavigator: true).push(
                  MaterialPageRoute(
                    settings: const RouteSettings(name: 'voice_stylist'),
                    builder: (_) =>
                        VoiceStylistScreen(initialWeather: _weather),
                  ),
                );
              },
              showAccentRule: false,
              padding: const EdgeInsets.all(18),
              child: Row(
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: GardropColors.lightAccent,
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: GardropColors.lightAccent.withValues(
                            alpha: 0.28,
                          ),
                          spreadRadius: 5,
                          blurRadius: 0,
                        ),
                      ],
                    ),
                    child: const Icon(
                      LucideIcons.mic,
                      color: GardropColors.espressoInk,
                      size: 21,
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          context.l10n.stylistVoiceTitle,
                          style: GardropTypography.italicEditorial(
                            context,
                            fontSize: 21,
                            fontWeight: FontWeight.w400,
                            color: GardropColors.espressoInk,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          context.l10n.stylistVoiceSub,
                          style: tt.bodySmall?.copyWith(
                            color: GardropColors.espressoMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  const Icon(
                    LucideIcons.arrowRight,
                    size: 18,
                    color: GardropColors.darkAccent,
                  ),
                ],
              ),
            ),

            const SizedBox(height: 26),

            // Numbered Editorial Atelier Index
            Text(context.l10n.stylistToolsEyebrow, style: GardropTypography.eyebrow(context)),
            const SizedBox(height: 4),
            AtelierIndexRow(
              number: '01',
              title: context.l10n.stylistToolEvalTitle,
              subtitle: context.l10n.stylistToolEvalSub,
              onTap: () {
                AnalyticsService.logEvent(
                  'stylist_tool_opened',
                  category: 'stylist',
                  params: {'tool': 'evaluate_addition'},
                );
                Navigator.of(context, rootNavigator: true).push(
                  MaterialPageRoute(
                    settings: const RouteSettings(name: 'evaluate_addition'),
                    builder: (_) => const EvaluateAdditionScreen(),
                  ),
                );
              },
            ),
            AtelierIndexRow(
              number: '02',
              title: context.l10n.stylistToolMixTitle,
              subtitle: context.l10n.stylistToolMixSub,
              onTap: () {
                AnalyticsService.logEvent(
                  'stylist_tool_opened',
                  category: 'stylist',
                  params: {'tool': 'outfit_reel'},
                );
                Navigator.of(context, rootNavigator: true).push(
                  MaterialPageRoute(
                    settings: const RouteSettings(name: 'outfit_reel'),
                    builder: (_) => const OutfitReelScreen(),
                  ),
                );
              },
            ),
            AtelierIndexRow(
              number: '03',
              title: context.l10n.stylistToolRecreateTitle,
              subtitle: context.l10n.stylistToolRecreateSub,
              onTap: () {
                AnalyticsService.logEvent(
                  'stylist_tool_opened',
                  category: 'stylist',
                  params: {'tool': 'recreate_outfit'},
                );
                Navigator.of(context, rootNavigator: true).push(
                  MaterialPageRoute(
                    settings: const RouteSettings(name: 'recreate_outfit'),
                    builder: (_) => const RecreateOutfitScreen(),
                  ),
                );
              },
            ),
            AtelierIndexRow(
              number: '04',
              title: context.l10n.stylistToolDnaTitle,
              subtitle: context.l10n.stylistToolDnaSub,
              onTap: () {
                AnalyticsService.logEvent(
                  'stylist_tool_opened',
                  category: 'stylist',
                  params: {'tool': 'style_dna_stats'},
                );
                context.go('/stats');
              },
            ),
            AtelierIndexRow(
              number: '05',
              title: context.l10n.stylistToolTripTitle,
              subtitle: context.l10n.stylistToolTripSub,
              showDivider: false,
              onTap: () {
                AnalyticsService.logEvent(
                  'stylist_tool_opened',
                  category: 'stylist',
                  params: {'tool': 'trip_capsule'},
                );
                Navigator.of(context, rootNavigator: true).push(
                  MaterialPageRoute(
                    settings: const RouteSettings(name: 'trip_capsule'),
                    builder: (_) => const TripCapsuleScreen(),
                  ),
                );
              },
            ),

            // Zero-Guilt "Sırasını Bekleyenler" Strip
            if (unworn.isNotEmpty) ...[
              const AtelierHairlineRule(margin: EdgeInsets.only(top: 16, bottom: 20)),
              Text(
                context.l10n.stylistUnwornEyebrow,
                style: GardropTypography.eyebrow(context),
              ),
              const SizedBox(height: 4),
              Text(
                context.l10n.stylistUnwornSub,
                style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant),
              ),
              const SizedBox(height: 12),
              SizedBox(
                height: 162,
                child: ListView.builder(
                  scrollDirection: Axis.horizontal,
                  itemCount: unworn.length,
                  itemBuilder: (context, index) {
                    final item = unworn[index];
                    return SizedBox(
                      width: 112,
                      child: Padding(
                        padding: const EdgeInsets.only(right: 10),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(
                            GardropRadii.gallery,
                          ),
                          onTap: () {
                            Navigator.of(context, rootNavigator: true).push(
                              MaterialPageRoute(
                                settings: const RouteSettings(name: 'smart_suggest'),
                                builder: (_) =>
                                    SmartSuggestScreen(pinnedItem: item),
                              ),
                            );
                          },
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Expanded(
                                child: GardropStudioWell(
                                  radius: GardropRadii.gallery,
                                  child: ServerImage(
                                    imagePath: item.imagePath,
                                    thumbnail: true,
                                    fit: BoxFit.contain,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                item.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: tt.labelSmall?.copyWith(
                                  color: cs.onSurface,
                                  fontWeight: FontWeight.w600,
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
          ],
        ),
      ),
    );
  }
}

class _SurpriseOutfitSheet extends StatelessWidget {
  final Outfit outfit;
  final List<ClothingItem> items;
  final VoidCallback onSave;
  final VoidCallback onShuffle;

  const _SurpriseOutfitSheet({
    required this.outfit,
    required this.items,
    required this.onSave,
    required this.onShuffle,
  });

  @override
  Widget build(BuildContext context) {
    return DraggableScrollableSheet(
      initialChildSize: 0.62,
      minChildSize: 0.42,
      maxChildSize: 0.9,
      expand: false,
      builder: (context, scrollController) {
        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              child: Text(
                context.l10n.stylistSurpriseTitle,
                style: GardropTypography.editorial(context, fontSize: 22),
              ),
            ),
            Expanded(
              child: GridView.builder(
                controller: scrollController,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  crossAxisSpacing: 12,
                  mainAxisSpacing: 12,
                  childAspectRatio: 0.85,
                ),
                itemCount: items.length,
                itemBuilder: (context, index) {
                  final item = items[index];
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(
                        child: GardropStudioWell(
                          radius: GardropRadii.gallery,
                          child: ServerImage(
                            imagePath: item.imagePath,
                            thumbnail: true,
                            fit: BoxFit.contain,
                          ),
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        item.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: Theme.of(context).colorScheme.onSurface,
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
            GardropBottomActionBar(
              secondary: OutlinedButton.icon(
                onPressed: onShuffle,
                icon: const Icon(LucideIcons.shuffle, size: 16),
                label: Text(context.l10n.commonShuffle),
              ),
              primary: FilledButton.icon(
                onPressed: onSave,
                icon: const Icon(LucideIcons.save, size: 16),
                label: Text(context.l10n.commonSave),
              ),
            ),
          ],
        );
      },
    );
  }
}
