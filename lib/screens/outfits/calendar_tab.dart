import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../../design_system/gardrop_components.dart';
import '../../design_system/gardrop_theme.dart';
import '../../l10n/l10n_helper.dart';
import '../../models/clothing_item.dart';
import '../../models/outfit.dart';
import '../../providers/calendar_provider.dart';
import '../../providers/outfit_provider.dart';
import '../../providers/wardrobe_provider.dart';
import '../../services/weather_service.dart';
import '../../widgets/outfit_collage.dart';
import '../../widgets/server_image.dart';
import '../../widgets/share_cards/atelier_share_cards.dart';
import '../../widgets/share_cards/atelier_share_sheet.dart';
import 'outfit_detail_screen.dart';
import 'smart_suggest_screen.dart';

enum _CalendarViewMode { weekly, monthly }

/// Haftalık (7 günlük şerit seçicili + hava durumlu) ve Aylık kombin takvimi.
class CalendarTab extends StatefulWidget {
  const CalendarTab({super.key});

  @override
  State<CalendarTab> createState() => _CalendarTabState();
}

class _CalendarTabState extends State<CalendarTab> {
  _CalendarViewMode _viewMode = _CalendarViewMode.weekly;
  DateTime _focusedMonth = DateTime(DateTime.now().year, DateTime.now().month);
  DateTime _selectedDate = DateTime(
    DateTime.now().year,
    DateTime.now().month,
    DateTime.now().day,
  );
  List<DailyForecast> _weeklyForecast = const [];

  static const _monthNamesTr = [
    'Ocak',
    'Şubat',
    'Mart',
    'Nisan',
    'Mayıs',
    'Haziran',
    'Temmuz',
    'Ağustos',
    'Eylül',
    'Ekim',
    'Kasım',
    'Aralık',
  ];

  static const _monthNamesEn = [
    'January',
    'February',
    'March',
    'April',
    'May',
    'June',
    'July',
    'August',
    'September',
    'October',
    'November',
    'December',
  ];

  static const _weekDaysTr = ['Pzt', 'Sal', 'Çar', 'Per', 'Cum', 'Cmt', 'Paz'];
  static const _weekDaysEn = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

  List<String> _months(BuildContext context) =>
      context.isEn ? _monthNamesEn : _monthNamesTr;
  List<String> _days(BuildContext context) =>
      context.isEn ? _weekDaysEn : _weekDaysTr;

  @override
  void initState() {
    super.initState();
    WeatherService.fetchWeeklyForecast().then((list) {
      if (mounted && list.isNotEmpty) {
        setState(() => _weeklyForecast = list);
      }
    });
  }

  DailyForecast? _forecastFor(DateTime date) {
    for (final f in _weeklyForecast) {
      if (f.date.year == date.year &&
          f.date.month == date.month &&
          f.date.day == date.day) {
        return f;
      }
    }
    return null;
  }

  bool _isSameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  Widget _miniOutfitThumb(
    Outfit outfit,
    WardrobeProvider wardrobe, {
    double? width = 56,
    double? height = 74,
  }) {
    final pieces = wardrobe.getItemsByUids(outfit.clothingItemUids);
    final collageHeight = (height != null && height.isFinite) ? height : null;
    final image = (outfit.mannequinImagePath != null &&
            outfit.mannequinImagePath!.isNotEmpty)
        ? ServerImage(
            imagePath: outfit.mannequinImagePath!,
            thumbnail: true,
            fit: BoxFit.cover,
          )
        : OutfitCollage(items: pieces, height: collageHeight);
    return ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: (width == null || height == null)
          ? SizedBox.expand(child: image)
          : SizedBox(width: width, height: height, child: image),
    );
  }

  @override
  Widget build(BuildContext context) {
    final calendarProvider = context.watch<CalendarProvider>();
    final outfitProvider = context.watch<OutfitProvider>();
    final wardrobeProvider = context.watch<WardrobeProvider>();
    final outfitMap = <String, Outfit>{
      for (final o in outfitProvider.allOutfits) o.uid: o,
    };

    return Column(
      children: [
        AtelierTabRow<_CalendarViewMode>(
          selected: _viewMode,
          onChanged: (v) => setState(() => _viewMode = v),
          segments: [
            (
              value: _CalendarViewMode.weekly,
              label: context.l10n.calWeekly,
              count: null,
            ),
            (
              value: _CalendarViewMode.monthly,
              label: context.l10n.calMonthly,
              count: null,
            ),
          ],
        ),
        Expanded(
          child: _viewMode == _CalendarViewMode.weekly
              ? _buildWeeklyView(
                  calendarProvider,
                  outfitProvider,
                  wardrobeProvider,
                  outfitMap,
                )
              : _buildMonthlyView(
                  calendarProvider,
                  outfitProvider,
                  wardrobeProvider,
                  outfitMap,
                ),
        ),
      ],
    );
  }

  Widget _buildWeeklyView(
    CalendarProvider calendarProvider,
    OutfitProvider outfitProvider,
    WardrobeProvider wardrobeProvider,
    Map<String, Outfit> outfitMap,
  ) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final days = List.generate(7, (i) => today.add(Duration(days: i)));

    // Keep selected date inside the 7-day window if user switched from monthly.
    final activeDate = days.any((d) => _isSameDay(d, _selectedDate))
        ? _selectedDate
        : today;
    final forecast = _forecastFor(activeDate);
    final entries = calendarProvider.entriesForDate(activeDate);
    final isToday = _isSameDay(activeDate, today);

    return ListView(
      padding: EdgeInsets.fromLTRB(
        16,
        10,
        16,
        96 + MediaQuery.paddingOf(context).bottom,
      ),
      children: [
        // 7-day selector strip
        SizedBox(
          height: 92,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: days.length,
            separatorBuilder: (_, _) => const SizedBox(width: 8),
            itemBuilder: (context, index) {
              final d = days[index];
              final selected = _isSameDay(d, activeDate);
              final f = _forecastFor(d);
              final hasPlanned = calendarProvider.entriesForDate(d).isNotEmpty;

              return GestureDetector(
                onTap: () {
                  HapticFeedback.selectionClick();
                  setState(() => _selectedDate = d);
                },
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  width: 58,
                  padding: const EdgeInsets.symmetric(
                    vertical: 8,
                    horizontal: 4,
                  ),
                  decoration: BoxDecoration(
                    color: selected
                        ? cs.primary
                        : GardropStudioWell.defaultColor(context),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: selected ? cs.primary : cs.outlineVariant,
                    ),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        _days(context)[d.weekday - 1],
                        style: tt.labelSmall?.copyWith(
                          color: selected
                              ? cs.onPrimary.withValues(alpha: 0.8)
                              : cs.onSurfaceVariant,
                          fontSize: 10.5,
                        ),
                      ),
                      Text(
                        '${d.day}',
                        style: tt.titleMedium?.copyWith(
                          color: selected ? cs.onPrimary : cs.onSurface,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      if (f != null)
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              f.isRainy
                                  ? LucideIcons.cloudRain
                                  : LucideIcons.sun,
                              size: 11,
                              color: selected
                                  ? cs.onPrimary
                                  : (f.isRainy ? cs.secondary : cs.tertiary),
                            ),
                            const SizedBox(width: 2),
                            Text(
                              '${f.maxTempC.round()}°',
                              style: TextStyle(
                                fontSize: 10,
                                color: selected
                                    ? cs.onPrimary
                                    : cs.onSurfaceVariant,
                              ),
                            ),
                          ],
                        )
                      else
                        const SizedBox(height: 12),
                      Container(
                        width: 5,
                        height: 5,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: hasPlanned
                              ? (selected ? cs.onPrimary : cs.secondary)
                              : Colors.transparent,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),

        const SizedBox(height: 14),

        // Selected Day Hero Card
        GardropSectionCard(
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
                        if (isToday)
                          Text(
                            context.l10n.commonTodayUpper,
                            style: tt.labelSmall?.copyWith(
                              color: cs.secondary,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.9,
                            ),
                          ),
                        Text(
                          context.isEn
                              ? '${_days(context)[activeDate.weekday - 1]}, ${_months(context)[activeDate.month - 1]} ${activeDate.day}'
                              : '${activeDate.day} ${_months(context)[activeDate.month - 1]}, ${_days(context)[activeDate.weekday - 1]}',
                          style: GardropTypography.editorial(
                            context,
                            fontSize: 20,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (forecast != null)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: cs.secondaryContainer.withValues(alpha: 0.45),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: cs.secondary.withValues(alpha: 0.25),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            forecast.isRainy
                                ? LucideIcons.cloudRain
                                : LucideIcons.sun,
                            size: 13,
                            color: cs.secondary,
                          ),
                          const SizedBox(width: 5),
                          Text(
                            '${forecast.minTempC.round()}° / ${forecast.maxTempC.round()}°',
                            style: tt.labelSmall?.copyWith(
                              color: cs.onSurface,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
              if (forecast != null) ...[
                const SizedBox(height: 4),
                Text(
                  forecast.conditionText,
                  style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant),
                ),
              ],
              const SizedBox(height: 16),
              if (entries.isEmpty)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: GardropStudioWell.defaultColor(context),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Column(
                    children: [
                      Icon(
                        LucideIcons.sparkles,
                        size: 26,
                        color: cs.secondary,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        context.l10n.calEmptyDayTitle,
                        style: tt.titleSmall,
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        context.l10n.calEmptyDaySub,
                        style: tt.bodySmall?.copyWith(
                          color: cs.onSurfaceVariant,
                        ),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: () =>
                                  _pickOutfitForDate(context, activeDate),
                              icon: const Icon(LucideIcons.plus, size: 16),
                              label: Text(context.l10n.calPlan),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: FilledButton.icon(
                              style: FilledButton.styleFrom(
                                backgroundColor: cs.secondary,
                                foregroundColor: cs.onSecondary,
                              ),
                              onPressed: () {
                                WeatherSnapshot? wx;
                                if (forecast != null) {
                                  final avg =
                                      (forecast.maxTempC + forecast.minTempC) /
                                      2;
                                  wx = WeatherSnapshot(
                                    city: WeatherService.getSavedCity(),
                                    tempC: avg,
                                    maxTempC: forecast.maxTempC,
                                    minTempC: forecast.minTempC,
                                    weatherCode: forecast.weatherCode,
                                    conditionText: forecast.conditionText,
                                    isRainy: forecast.isRainy,
                                    recommendedSeason:
                                        WeatherService.recommendSeasonForTemp(
                                          avg,
                                        ),
                                    needsOuterwear: avg < 19 || forecast.isRainy,
                                  );
                                }
                                Navigator.of(context, rootNavigator: true).push(
                                  MaterialPageRoute(
                                    builder: (_) =>
                                        SmartSuggestScreen(weather: wx),
                                  ),
                                );
                              },
                              icon: const Icon(LucideIcons.sparkles, size: 15),
                              label: Text(
                                context.l10n.calGetSuggestion,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                )
              else ...[
                ...entries.map((entry) {
                  final o = outfitMap[entry.outfitUid];
                  if (o == null) return const SizedBox.shrink();
                  final pieces = wardrobeProvider.getItemsByUids(
                    o.clothingItemUids,
                  );
                  final repeated = calendarProvider.recentlyWornMainPieces(
                    pieces,
                    outfitProvider.allOutfits,
                    referenceDate: activeDate,
                  );
                  return Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: GardropStudioWell.defaultColor(context),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: cs.outlineVariant),
                    ),
                    child: InkWell(
                      onTap: () {
                        Navigator.of(context, rootNavigator: true).push(
                          MaterialPageRoute(
                            builder: (_) => OutfitDetailScreen(outfit: o),
                          ),
                        );
                      },
                      child: Row(
                        children: [
                          _miniOutfitThumb(
                            o,
                            wardrobeProvider,
                            width: 68,
                            height: 92,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  o.name,
                                  style: tt.titleSmall,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  [
                                    if (o.occasion != null)
                                      context.locTaxonomy(o.occasion!),
                                    context.l10n.commonPiecesCount(pieces.length),
                                  ].join(' • '),
                                  style: tt.bodySmall?.copyWith(
                                    color: cs.onSurfaceVariant,
                                  ),
                                ),
                                if (repeated.isNotEmpty) ...[
                                  const SizedBox(height: 6),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 3,
                                    ),
                                    decoration: BoxDecoration(
                                      color: GardropColors.warning(
                                        context,
                                      ).withValues(alpha: 0.16),
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Text(
                                      context.l10n.calRecentWarn(
                                        repeated.first.name,
                                      ),
                                      style: TextStyle(
                                        fontSize: 10.5,
                                        color: GardropColors.warning(context),
                                        fontWeight: FontWeight.w600,
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                          IconButton(
                            tooltip: context.l10n.calRemovePlan,
                            icon: Icon(
                              LucideIcons.trash2,
                              size: 17,
                              color: cs.onSurfaceVariant,
                            ),
                            onPressed: () =>
                                calendarProvider.deleteEntry(entry),
                          ),
                        ],
                      ),
                    ),
                  );
                }),
                const SizedBox(height: 4),
                Align(
                  alignment: Alignment.centerLeft,
                  child: OutlinedButton.icon(
                    onPressed: () => _pickOutfitForDate(context, activeDate),
                    icon: const Icon(LucideIcons.plus, size: 15),
                    label: Text(context.l10n.calPlanAnother),
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildMonthlyView(
    CalendarProvider calendarProvider,
    OutfitProvider outfitProvider,
    WardrobeProvider wardrobeProvider,
    Map<String, Outfit> outfitMap,
  ) {
    final cs = Theme.of(context).colorScheme;
    final daysInMonth = DateUtils.getDaysInMonth(
      _focusedMonth.year,
      _focusedMonth.month,
    );
    final firstWeekdayOffset =
        DateTime(_focusedMonth.year, _focusedMonth.month, 1).weekday - 1;
    final selectedEntries = calendarProvider.entriesForDate(_selectedDate);
    final totalCells = firstWeekdayOffset + daysInMonth;
    final rowCount = (totalCells / 7).ceil();

    return LayoutBuilder(
      builder: (context, constraints) {
        const reservedHeight = 220.0;
        const mainSpacing = 3.0;
        final availableForGrid = constraints.maxHeight - reservedHeight;
        final rawRowHeight =
            (availableForGrid - (rowCount - 1) * mainSpacing) / rowCount;
        final cellHeight = rawRowHeight.clamp(36.0, 58.0);

        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 2, 12, 2),
              child: Row(
                children: [
                  IconButton(
                    icon: const Icon(LucideIcons.chevronLeft),
                    visualDensity: VisualDensity.compact,
                    onPressed: () {
                      setState(() {
                        _focusedMonth = DateTime(
                          _focusedMonth.year,
                          _focusedMonth.month - 1,
                        );
                      });
                    },
                  ),
                  Expanded(
                    child: Text(
                      '${_months(context)[_focusedMonth.month - 1]} ${_focusedMonth.year}',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ),
                  IconButton(
                    icon: const Icon(LucideIcons.share2, size: 17),
                    visualDensity: VisualDensity.compact,
                    tooltip: context.l10n.calShareMonthly,
                    onPressed: () {
                      final monthEntries = <({int day, Outfit outfit, List<ClothingItem> pieces})>[];
                      for (var d = 1; d <= daysInMonth; d++) {
                        final list = calendarProvider.entriesForDate(
                          DateTime(_focusedMonth.year, _focusedMonth.month, d),
                        );
                        if (list.isEmpty) continue;
                        final outfit = outfitMap[list.first.outfitUid];
                        if (outfit == null) continue;
                        monthEntries.add((
                          day: d,
                          outfit: outfit,
                          pieces: wardrobeProvider.getItemsByUids(
                            outfit.clothingItemUids,
                          ),
                        ));
                      }
                      if (monthEntries.isEmpty) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(context.l10n.calNoMonthOutfits),
                          ),
                        );
                        return;
                      }
                      showAtelierShareSheet(
                        context,
                        title: context.l10n.calShareMonthly,
                        filePrefix: 'ruella_aylik',
                        initialTheme: AtelierPosterTheme.parchment,
                        cardBuilder: (theme, _) => MonthlyOotdShareCard(
                          monthLabel:
                              '${_months(context)[_focusedMonth.month - 1]} ${_focusedMonth.year}',
                          entries: monthEntries,
                          theme: theme,
                        ),
                      );
                    },
                  ),
                  IconButton(
                    icon: const Icon(LucideIcons.chevronRight),
                    visualDensity: VisualDensity.compact,
                    onPressed: () {
                      setState(() {
                        _focusedMonth = DateTime(
                          _focusedMonth.year,
                          _focusedMonth.month + 1,
                        );
                      });
                    },
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Row(
                children: _days(context)
                    .map(
                      (d) => Expanded(
                        child: Center(
                          child: Text(
                            d,
                            style: Theme.of(context).textTheme.labelSmall
                                ?.copyWith(color: cs.onSurfaceVariant),
                          ),
                        ),
                      ),
                    )
                    .toList(),
              ),
            ),
            const SizedBox(height: 4),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 7,
                  mainAxisSpacing: mainSpacing,
                  crossAxisSpacing: 4,
                  mainAxisExtent: cellHeight,
                ),
                itemCount: totalCells,
                itemBuilder: (context, index) {
                  if (index < firstWeekdayOffset) {
                    return const SizedBox.shrink();
                  }
                  final day = index - firstWeekdayOffset + 1;
                  final date = DateTime(
                    _focusedMonth.year,
                    _focusedMonth.month,
                    day,
                  );
                  final isSelected = _isSameDay(date, _selectedDate);
                  final now = DateTime.now();
                  final isToday = _isSameDay(date, now);
                  final dayEntries = calendarProvider.entriesForDate(date);
                  final firstOutfit = dayEntries.isNotEmpty
                      ? outfitMap[dayEntries.first.outfitUid]
                      : null;

                  return InkWell(
                    borderRadius: BorderRadius.circular(10),
                    onTap: () {
                      HapticFeedback.selectionClick();
                      setState(() => _selectedDate = date);
                    },
                    child: Container(
                      padding: const EdgeInsets.all(2),
                      decoration: BoxDecoration(
                        color: isSelected
                            ? cs.secondary.withValues(alpha: 0.16)
                            : isToday
                            ? GardropStudioWell.defaultColor(context)
                            : null,
                        border: isSelected
                            ? Border.all(color: cs.secondary, width: 1.5)
                            : null,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Column(
                        children: [
                          Text(
                            '$day',
                            style: TextStyle(
                              fontSize: 11,
                              height: 1.1,
                              fontWeight: isSelected || isToday
                                  ? FontWeight.bold
                                  : FontWeight.normal,
                              color: isSelected ? cs.secondary : cs.onSurface,
                            ),
                          ),
                          const SizedBox(height: 1),
                          if (firstOutfit != null)
                            Expanded(
                              child: _miniOutfitThumb(
                                firstOutfit,
                                wardrobeProvider,
                                width: null,
                                height: null,
                              ),
                            ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
            const Divider(height: 12),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  Text(
                    context.isEn
                        ? '${_months(context)[_selectedDate.month - 1]} ${_selectedDate.day}'
                        : '${_selectedDate.day} ${_months(context)[_selectedDate.month - 1]}',
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                  const Spacer(),
                  TextButton.icon(
                    onPressed: () =>
                        _pickOutfitForDate(context, _selectedDate),
                    icon: const Icon(LucideIcons.plus, size: 17),
                    label: Text(context.l10n.calPlanOutfit),
                  ),
                ],
              ),
            ),
            Expanded(
              child: selectedEntries.isEmpty
                  ? Center(
                      child: Text(
                        context.l10n.calNoPlannedDay,
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: cs.onSurfaceVariant,
                        ),
                      ),
                    )
                  : ListView.builder(
                      padding: EdgeInsets.fromLTRB(
                        16,
                        0,
                        16,
                        96 + MediaQuery.paddingOf(context).bottom,
                      ),
                      itemCount: selectedEntries.length,
                      itemBuilder: (context, index) {
                        final entry = selectedEntries[index];
                        final outfit = outfitMap[entry.outfitUid];
                        if (outfit == null) {
                          return ListTile(
                            title: Text(context.l10n.calDeletedOutfit),
                            trailing: IconButton(
                              icon: const Icon(LucideIcons.trash2, size: 18),
                              onPressed: () =>
                                  calendarProvider.deleteEntry(entry),
                            ),
                          );
                        }
                        return GardropSectionCard(
                          margin: const EdgeInsets.only(bottom: 10),
                          padding: const EdgeInsets.all(8),
                          onTap: () {
                            Navigator.of(context, rootNavigator: true).push(
                              MaterialPageRoute(
                                builder: (_) =>
                                    OutfitDetailScreen(outfit: outfit),
                              ),
                            );
                          },
                          child: Row(
                            children: [
                              _miniOutfitThumb(
                                outfit,
                                wardrobeProvider,
                                width: 48,
                                height: 60,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      outfit.name,
                                      style: Theme.of(context)
                                          .textTheme
                                          .titleSmall,
                                    ),
                                    Text(
                                      [
                                        if (outfit.occasion != null)
                                          context.locTaxonomy(outfit.occasion!),
                                        if (outfit.rating > 0)
                                          '${outfit.rating}/5 ★',
                                      ].join(' • '),
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodySmall
                                          ?.copyWith(
                                            color: cs.onSurfaceVariant,
                                          ),
                                    ),
                                  ],
                                ),
                              ),
                              IconButton(
                                icon: Icon(
                                  LucideIcons.trash2,
                                  size: 17,
                                  color: cs.onSurfaceVariant,
                                ),
                                onPressed: () =>
                                    calendarProvider.deleteEntry(entry),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
            ),
          ],
        );
      },
    );
  }

  Future<void> _pickOutfitForDate(BuildContext context, DateTime date) async {
    final wardrobeProvider = context.read<WardrobeProvider>();
    final outfitProvider = context.read<OutfitProvider>();
    final calendarProvider = context.read<CalendarProvider>();

    final outfits = outfitProvider.allRegularOutfits(
      wardrobeProvider.wishlistUids,
    );
    if (outfits.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.l10n.calNeedOutfitFirst)),
      );
      return;
    }

    final dateLabel = context.isEn
        ? '${_months(context)[date.month - 1]} ${date.day}'
        : '${date.day} ${_months(context)[date.month - 1]}';

    final picked = await showModalBottomSheet<Outfit>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: DraggableScrollableSheet(
          initialChildSize: 0.65,
          minChildSize: 0.4,
          maxChildSize: 0.9,
          expand: false,
          builder: (_, controller) => Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                child: Text(
                  ctx.l10n.calPickForDate(dateLabel),
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              Expanded(
                child: ListView.builder(
                  controller: controller,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  itemCount: outfits.length,
                  itemBuilder: (_, i) {
                    final o = outfits[i];
                    final pieces = wardrobeProvider.getItemsByUids(
                      o.clothingItemUids,
                    );
                    final repeated = calendarProvider.recentlyWornMainPieces(
                      pieces,
                      outfitProvider.allOutfits,
                      referenceDate: date,
                    );
                    return GardropSectionCard(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.all(8),
                      onTap: () => Navigator.pop(ctx, o),
                      child: Row(
                        children: [
                          _miniOutfitThumb(
                            o,
                            wardrobeProvider,
                            width: 44,
                            height: 56,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  o.name,
                                  style: Theme.of(context).textTheme.titleSmall,
                                ),
                                if (repeated.isNotEmpty)
                                  Text(
                                    ctx.l10n.calWornInDays(
                                      calendarProvider.noRepeatDays,
                                      repeated.first.name,
                                    ),
                                    style: TextStyle(
                                      color: GardropColors.warning(context),
                                      fontSize: 11,
                                    ),
                                  )
                                else if (o.occasion != null)
                                  Text(
                                    ctx.locTaxonomy(o.occasion!),
                                    style: Theme.of(context)
                                        .textTheme
                                        .bodySmall,
                                  ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );

    if (picked != null && context.mounted) {
      HapticFeedback.lightImpact();
      await calendarProvider.logOutfitForDate(date, picked.uid);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.l10n.calAddedToCalendar)),
        );
      }
    }
  }
}
