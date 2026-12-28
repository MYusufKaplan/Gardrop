import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../../models/outfit.dart';
import '../../providers/calendar_provider.dart';
import '../../providers/outfit_provider.dart';
import '../../providers/wardrobe_provider.dart';
import '../../services/weather_service.dart';
import '../../widgets/outfit_collage.dart';
import '../../widgets/server_image.dart';
import 'outfit_detail_screen.dart';

enum _CalendarViewMode { weekly, monthly }

/// Haftalık (7 günlük hava durumlu) ve Aylık (minik görsel önizlemeli) kombin takvimi (#21, #24, #26).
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

  static const _monthNames = [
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

  static const _weekDays = ['Pzt', 'Sal', 'Çar', 'Per', 'Cum', 'Cmt', 'Paz'];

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

  Widget _miniOutfitThumb(
    Outfit outfit,
    WardrobeProvider wardrobe, {
    double? width = 44,
    double? height = 54,
  }) {
    final pieces = wardrobe.getItemsByUids(outfit.clothingItemUids);
    final collageHeight = (height != null && height.isFinite) ? height : null;
    final image = (outfit.mannequinImagePath != null &&
            outfit.mannequinImagePath!.isNotEmpty)
        ? ServerImage(
            imagePath: outfit.mannequinImagePath!,
            fit: BoxFit.cover,
          )
        : OutfitCollage(items: pieces, height: collageHeight);
    return ClipRRect(
      borderRadius: BorderRadius.circular(6),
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
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
          child: SegmentedButton<_CalendarViewMode>(
            showSelectedIcon: false,
            segments: const [
              ButtonSegment(
                value: _CalendarViewMode.weekly,
                icon: Icon(LucideIcons.calendarDays, size: 15),
                label: Text('Haftalık Plan'),
              ),
              ButtonSegment(
                value: _CalendarViewMode.monthly,
                icon: Icon(LucideIcons.calendar, size: 15),
                label: Text('Aylık Takvim'),
              ),
            ],
            selected: {_viewMode},
            onSelectionChanged: (s) {
              HapticFeedback.selectionClick();
              setState(() => _viewMode = s.first);
            },
          ),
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
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final days = List.generate(7, (i) => today.add(Duration(days: i)));

    return ListView.builder(
      padding: const EdgeInsets.all(12),
      itemCount: days.length,
      itemBuilder: (context, index) {
        final date = days[index];
        final isToday = index == 0;
        final forecast = _forecastFor(date);
        final entries = calendarProvider.entriesForDate(date);
        final dayLabel = isToday
            ? 'Bugün'
            : '${_weekDays[date.weekday - 1]} ${date.day} ${_monthNames[date.month - 1]}';

        return Card(
          margin: const EdgeInsets.only(bottom: 10),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      dayLabel,
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: isToday ? cs.primary : null,
                      ),
                    ),
                    const SizedBox(width: 8),
                    if (forecast != null)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: cs.surfaceContainerHighest,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              forecast.isRainy
                                  ? LucideIcons.cloudRain
                                  : LucideIcons.sun,
                              size: 13,
                              color: forecast.isRainy
                                  ? Colors.blue
                                  : Colors.amber,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              '${forecast.minTempC.round()}° / ${forecast.maxTempC.round()}°',
                              style: const TextStyle(fontSize: 11),
                            ),
                          ],
                        ),
                      ),
                    const Spacer(),
                    TextButton.icon(
                      onPressed: () {
                        setState(() => _selectedDate = date);
                        _pickOutfitForDate(context, date);
                      },
                      icon: const Icon(LucideIcons.plus, size: 16),
                      label: const Text('Planla'),
                      style: TextButton.styleFrom(
                        visualDensity: VisualDensity.compact,
                      ),
                    ),
                  ],
                ),
                if (entries.isEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      'Henüz kombin atanmadı',
                      style: Theme.of(
                        context,
                      ).textTheme.bodySmall?.copyWith(color: cs.outline),
                    ),
                  )
                else
                  ...entries.map((entry) {
                    final o = outfitMap[entry.outfitUid];
                    if (o == null) return const SizedBox.shrink();
                    final pieces = wardrobeProvider.getItemsByUids(
                      o.clothingItemUids,
                    );
                    final repeated = calendarProvider.recentlyWornMainPieces(
                      pieces,
                      outfitProvider.allOutfits,
                      referenceDate: date,
                    );
                    return Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(10),
                        onTap: () {
                          Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => OutfitDetailScreen(outfit: o),
                            ),
                          );
                        },
                        child: Row(
                          children: [
                            _miniOutfitThumb(o, wardrobeProvider),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    o.name,
                                    style: Theme.of(
                                      context,
                                    ).textTheme.titleSmall,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  if (repeated.isNotEmpty)
                                    Text(
                                      'Tekrar uyarısı: ${repeated.first.name}',
                                      style: const TextStyle(
                                        color: Colors.orange,
                                        fontSize: 11,
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    )
                                  else if (o.occasion != null)
                                    Text(
                                      o.occasion!,
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodySmall
                                          ?.copyWith(color: cs.outline),
                                    ),
                                ],
                              ),
                            ),
                            IconButton(
                              icon: const Icon(LucideIcons.trash2, size: 17),
                              onPressed: () =>
                                  calendarProvider.deleteEntry(entry),
                            ),
                          ],
                        ),
                      ),
                    );
                  }),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildMonthlyView(
    CalendarProvider calendarProvider,
    OutfitProvider outfitProvider,
    WardrobeProvider wardrobeProvider,
    Map<String, Outfit> outfitMap,
  ) {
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
                      '${_monthNames[_focusedMonth.month - 1]} ${_focusedMonth.year}',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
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
                children: _weekDays
                    .map(
                      (d) => Expanded(
                        child: Center(
                          child: Text(
                            d,
                            style: Theme.of(context).textTheme.labelSmall
                                ?.copyWith(
                                  color: Theme.of(context).colorScheme.outline,
                                ),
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
                  final isSelected =
                      date.year == _selectedDate.year &&
                      date.month == _selectedDate.month &&
                      date.day == _selectedDate.day;
                  final now = DateTime.now();
                  final isToday =
                      date.year == now.year &&
                      date.month == now.month &&
                      date.day == now.day;
                  final dayEntries = calendarProvider.entriesForDate(date);
                  final firstOutfit = dayEntries.isNotEmpty
                      ? outfitMap[dayEntries.first.outfitUid]
                      : null;

                  return InkWell(
                    borderRadius: BorderRadius.circular(10),
                    onTap: () => setState(() => _selectedDate = date),
                    child: Container(
                      padding: const EdgeInsets.all(2),
                      decoration: BoxDecoration(
                        color: isSelected
                            ? Theme.of(
                                context,
                              ).colorScheme.primary.withValues(alpha: 0.22)
                            : isToday
                            ? Theme.of(context).colorScheme.primaryContainer
                                  .withValues(alpha: 0.45)
                            : null,
                        border: isSelected
                            ? Border.all(
                                color: Theme.of(context).colorScheme.primary,
                                width: 1.5,
                              )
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
            const Divider(height: 10),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  Text(
                    '${_selectedDate.day} ${_monthNames[_selectedDate.month - 1]}',
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                  const Spacer(),
                  TextButton.icon(
                    onPressed: () =>
                        _pickOutfitForDate(context, _selectedDate),
                    icon: const Icon(LucideIcons.plus, size: 18),
                    label: const Text('Kombin Planla'),
                  ),
                ],
              ),
            ),
            Expanded(
              child: selectedEntries.isEmpty
                  ? Center(
                      child: Text(
                        'Bu gün için planlanmış kombin yok',
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: Theme.of(context).colorScheme.outline,
                        ),
                      ),
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      itemCount: selectedEntries.length,
                      itemBuilder: (context, index) {
                        final entry = selectedEntries[index];
                        final outfit = outfitMap[entry.outfitUid];
                        if (outfit == null) {
                          return ListTile(
                            title: const Text('Silinmiş kombin'),
                            trailing: IconButton(
                              icon: const Icon(LucideIcons.trash2, size: 18),
                              onPressed: () =>
                                  calendarProvider.deleteEntry(entry),
                            ),
                          );
                        }
                        return Card(
                          margin: const EdgeInsets.only(bottom: 10),
                          child: ListTile(
                            contentPadding: const EdgeInsets.all(8),
                            leading: _miniOutfitThumb(
                              outfit,
                              wardrobeProvider,
                              width: 48,
                              height: 60,
                            ),
                            title: Text(outfit.name),
                            subtitle: Text(
                              [
                                if (outfit.occasion != null) outfit.occasion!,
                                if (outfit.rating > 0) '${outfit.rating}/5 ★',
                              ].join(' • '),
                            ),
                            trailing: IconButton(
                              icon: const Icon(LucideIcons.trash2, size: 18),
                              onPressed: () =>
                                  calendarProvider.deleteEntry(entry),
                            ),
                            onTap: () {
                              Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) =>
                                      OutfitDetailScreen(outfit: outfit),
                                ),
                              );
                            },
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
        const SnackBar(content: Text('Önce bir kombin oluşturmalısın')),
      );
      return;
    }

    final picked = await showModalBottomSheet<Outfit>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => SafeArea(
        child: DraggableScrollableSheet(
          initialChildSize: 0.65,
          minChildSize: 0.4,
          maxChildSize: 0.9,
          expand: false,
          builder: (_, controller) => Column(
            children: [
              Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                  '${date.day} ${_monthNames[date.month - 1]} için kombin seç',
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
                    return Card(
                      margin: const EdgeInsets.only(bottom: 8),
                      child: ListTile(
                        leading: _miniOutfitThumb(
                          o,
                          wardrobeProvider,
                          width: 44,
                          height: 54,
                        ),
                        title: Text(o.name),
                        subtitle: repeated.isNotEmpty
                            ? Text(
                                'Son ${calendarProvider.noRepeatDays} günde giyildi: ${repeated.first.name}',
                                style: const TextStyle(
                                  color: Colors.orange,
                                  fontSize: 11,
                                ),
                              )
                            : (o.occasion != null ? Text(o.occasion!) : null),
                        onTap: () => Navigator.pop(ctx, o),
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
          const SnackBar(content: Text('Takvime eklendi ✓')),
        );
      }
    }
  }
}
