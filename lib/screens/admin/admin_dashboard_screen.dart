import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../../design_system/gardrop_components.dart';
import '../../design_system/gardrop_theme.dart';
import '../../providers/auth_provider.dart';
import '../../services/api_service.dart';

/// Standalone Atelier Archive admin dashboard for `yusufadmin`.
/// Displays only AI usage & per-user cost telemetry—no wardrobe chrome.
class AdminDashboardScreen extends StatefulWidget {
  @visibleForTesting
  final Future<Map<String, dynamic>> Function({String range, String? month})?
  usageLoader;

  const AdminDashboardScreen({super.key, this.usageLoader});

  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen> {
  String _range = 'month';
  String? _month;
  bool _loading = true;
  String? _error;
  Map<String, dynamic>? _data;
  final Set<String> _expandedUsers = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final loader = widget.usageLoader ?? ApiService.getAdminAiUsage;
      final res = await loader(range: _range, month: _month);
      if (!mounted) return;
      setState(() {
        _data = res;
        _month = (res['month'] as String?) ?? _month;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString().replaceFirst('Exception: ', '');
        _loading = false;
      });
    }
  }

  static String _fmtUsd(num value) {
    final d = value.toDouble();
    if (d > 0 && d < 1.0) return '\$${d.toStringAsFixed(4)}';
    return '\$${d.toStringAsFixed(2)}';
  }

  void _shiftMonth(List<String> availableMonths, int delta) {
    if (availableMonths.isEmpty) return;
    final cur = _month ?? availableMonths.first;
    final idx = availableMonths.indexOf(cur);
    if (idx < 0) return;
    // availableMonths is sorted descending (newest at index 0)
    final nextIdx = idx + delta;
    if (nextIdx < 0 || nextIdx >= availableMonths.length) return;
    setState(() => _month = availableMonths[nextIdx]);
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final auth = context.read<AuthProvider>();
    final availableMonths =
        ((_data?['availableMonths'] as List<dynamic>?) ?? const [])
            .map((e) => e.toString())
            .toList();
    final curMonthIdx =
        _month != null ? availableMonths.indexOf(_month!) : -1;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          'Ruella · Maliyet',
          style: GardropTypography.editorial(
            context,
            fontSize: 22,
            fontWeight: FontWeight.w500,
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'Yenile',
            icon: const Icon(LucideIcons.refreshCw, size: 18),
            onPressed: _loading ? null : _load,
          ),
          if (!Navigator.of(context).canPop())
            TextButton.icon(
              onPressed: () => auth.logout(),
              icon: const Icon(LucideIcons.logOut, size: 16),
              label: const Text('Çıkış'),
            ),
          const SizedBox(width: 4),
        ],
      ),
      body: Column(
        children: [
          // Period switcher
          AtelierTabRow<String>(
            selected: _range,
            onChanged: (value) {
              setState(() => _range = value);
              _load();
            },
            segments: const [
              (value: 'month', label: 'Bu Ay', count: null),
              (value: '30d', label: '30 Gün', count: null),
              (value: '7d', label: '7 Gün', count: null),
              (value: 'all', label: 'Tümü', count: null),
            ],
          ),
          if (_range == 'month' && availableMonths.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 6),
              child: Row(
                children: [
                  IconButton(
                    tooltip: 'Önceki ay',
                    visualDensity: VisualDensity.compact,
                    icon: const Icon(LucideIcons.chevronLeft, size: 18),
                    onPressed: (curMonthIdx >= 0 &&
                            curMonthIdx < availableMonths.length - 1)
                        ? () => _shiftMonth(availableMonths, 1)
                        : null,
                  ),
                  Expanded(
                    child: Text(
                      _month ?? availableMonths.first,
                      textAlign: TextAlign.center,
                      style: GardropTypography.eyebrow(
                        context,
                        fontSize: 11,
                        color: cs.onSurface,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Sonraki ay',
                    visualDensity: VisualDensity.compact,
                    icon: const Icon(LucideIcons.chevronRight, size: 18),
                    onPressed: curMonthIdx > 0
                        ? () => _shiftMonth(availableMonths, -1)
                        : null,
                  ),
                ],
              ),
            ),
          Expanded(
            child: _loading && _data == null
                ? const Center(child: CircularProgressIndicator())
                : _error != null && _data == null
                ? GardropEmptyState(
                    icon: LucideIcons.alertCircle,
                    iconColor: cs.error,
                    title: 'Veriler yüklenemedi',
                    message: _error!,
                    primaryAction: FilledButton.icon(
                      onPressed: _load,
                      icon: const Icon(LucideIcons.refreshCw, size: 16),
                      label: const Text('Tekrar Dene'),
                    ),
                  )
                : RefreshIndicator(
                    onRefresh: _load,
                    child: _buildBody(context, _data ?? const {}),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildBody(BuildContext context, Map<String, dynamic> data) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final summary = (data['summary'] as Map<String, dynamic>?) ?? const {};
    final byUser = ((data['byUser'] as List<dynamic>?) ?? const [])
        .whereType<Map<String, dynamic>>()
        .toList();
    final byFeature = ((data['byFeature'] as List<dynamic>?) ?? const [])
        .whereType<Map<String, dynamic>>()
        .toList();
    final daily = ((data['daily'] as List<dynamic>?) ?? const [])
        .whereType<Map<String, dynamic>>()
        .toList();
    final recent = ((data['recent'] as List<dynamic>?) ?? const [])
        .whereType<Map<String, dynamic>>()
        .toList();

    final totalCostUsd = (summary['totalCostUsd'] as num?) ?? 0;
    final totalCalls = (summary['totalCalls'] as num?)?.toInt() ?? 0;
    final errorCalls = (summary['errorCalls'] as num?)?.toInt() ?? 0;
    final activeUsers = (summary['activeUsers'] as num?)?.toInt() ?? 0;
    final totalImages = (summary['totalImages'] as num?)?.toInt() ?? 0;
    final periodLabel = (data['periodLabel'] as String?) ?? 'Dönem';
    final pricingVer = (data['pricingVersion'] as String?) ?? '';

    final maxDailyMicros = daily.fold<int>(
      1,
      (m, p) => math.max(m, (p['costMicros'] as num?)?.toInt() ?? 0),
    );
    final maxFeatMicros = byFeature.fold<int>(
      1,
      (m, f) => math.max(m, (f['costMicros'] as num?)?.toInt() ?? 0),
    );
    final totalCostMicros = math.max(
      1,
      (summary['totalCostMicros'] as num?)?.toInt() ?? 0,
    );

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 36),
      children: [
        // Espresso Hero Folio
        AtelierEspressoFolio(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      GardropTypography.toUpperTr(
                        'MALİYET ÖZETİ  ·  $periodLabel',
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GardropTypography.eyebrow(
                        context,
                        fontSize: 9.5,
                        color: GardropColors.espressoMuted,
                      ),
                    ),
                  ),
                  if (pricingVer.isNotEmpty)
                    Text(
                      pricingVer,
                      style: GardropTypography.eyebrow(
                        context,
                        fontSize: 9,
                        color: GardropColors.darkGold,
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                _fmtUsd(totalCostUsd),
                style: GardropTypography.numericEditorial(
                  context,
                  fontSize: 40,
                  color: GardropColors.espressoInk,
                ),
              ),
              const SizedBox(height: 14),
              Container(height: 1, color: const Color(0xFF322E29)),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: _FolioStat(
                      value: '$totalCalls',
                      label: errorCalls > 0 ? 'ÇAĞRI ($errorCalls HATA)' : 'ÇAĞRI',
                    ),
                  ),
                  Container(width: 1, height: 32, color: const Color(0xFF322E29)),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(left: 12),
                      child: _FolioStat(
                        value: '$activeUsers',
                        label: 'KULLANICI',
                      ),
                    ),
                  ),
                  Container(width: 1, height: 32, color: const Color(0xFF322E29)),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(left: 12),
                      child: _FolioStat(
                        value: '$totalImages',
                        label: 'GÖRSEL',
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),

        const SizedBox(height: 22),

        if (data['billing'] is Map<String, dynamic>) ...[
          _buildBillingCard(context, data['billing'] as Map<String, dynamic>),
          const SizedBox(height: 22),
        ],

        // Daily Spend Chart
        Row(
          children: [
            Expanded(
              child: Text(
                'GÜNLÜK HARCAMA',
                style: GardropTypography.eyebrow(context, fontSize: 10),
              ),
            ),
            if (daily.isNotEmpty)
              Text(
                'Maks ${_fmtUsd(maxDailyMicros / 1e6)}',
                style: tt.labelSmall?.copyWith(color: cs.onSurfaceVariant),
              ),
          ],
        ),
        const SizedBox(height: 10),
        if (daily.isEmpty)
          _EmptyPanel(text: 'Bu dönemde henüz AI harcaması yok.')
        else
          Container(
            height: 126,
            padding: const EdgeInsets.fromLTRB(12, 16, 12, 10),
            decoration: BoxDecoration(
              color: Theme.of(context).cardTheme.color ?? cs.surface,
              borderRadius: BorderRadius.circular(GardropRadii.folio),
              border: Border.all(color: cs.outlineVariant),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (final point in daily.length > 14 ? daily.sublist(daily.length - 14) : daily)
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 2),
                      child: Tooltip(
                        message:
                            '${point['date']} · ${_fmtUsd((point['costUsd'] as num?) ?? 0)}',
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            Container(
                              height: math.max(
                                4.0,
                                (((point['costMicros'] as num?)?.toInt() ?? 0) /
                                        maxDailyMicros) *
                                    72.0,
                              ),
                              width: 16,
                              decoration: BoxDecoration(
                                color: cs.tertiary,
                                borderRadius: const BorderRadius.vertical(
                                  top: Radius.circular(2),
                                ),
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              ((point['date'] as String?) ?? '').length >= 10
                                  ? (point['date'] as String).substring(8, 10)
                                  : '',
                              style: GardropTypography.eyebrow(
                                context,
                                fontSize: 8.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),

        const SizedBox(height: 24),

        // Per-User Breakdown
        Row(
          children: [
            Expanded(
              child: Text(
                'KULLANICI BAŞI MALİYET',
                style: GardropTypography.eyebrow(context, fontSize: 10),
              ),
            ),
            if (byUser.isNotEmpty)
              Text(
                'Detay için dokun',
                style: tt.labelSmall?.copyWith(color: cs.onSurfaceVariant),
              ),
          ],
        ),
        const SizedBox(height: 10),
        if (byUser.isEmpty)
          _EmptyPanel(text: 'Henüz kullanıcı bazlı AI kaydı yok.')
        else
          Container(
            decoration: BoxDecoration(
              color: Theme.of(context).cardTheme.color ?? cs.surface,
              borderRadius: BorderRadius.circular(GardropRadii.folio),
              border: Border.all(color: cs.outlineVariant),
            ),
            child: Column(
              children: [
                for (var i = 0; i < byUser.length; i++) ...[
                  if (i > 0) const AtelierHairlineRule(),
                  _UserCostRow(
                    index: i + 1,
                    data: byUser[i],
                    expanded: _expandedUsers.contains(
                      (byUser[i]['owner'] as String?) ?? '',
                    ),
                    onToggle: () {
                      final owner = (byUser[i]['owner'] as String?) ?? '';
                      setState(() {
                        if (!_expandedUsers.add(owner)) {
                          _expandedUsers.remove(owner);
                        }
                      });
                    },
                  ),
                ],
              ],
            ),
          ),

        const SizedBox(height: 24),

        // Feature Breakdown
        Text(
          'ÖZELLİK DAĞILIMI',
          style: GardropTypography.eyebrow(context, fontSize: 10),
        ),
        const SizedBox(height: 10),
        if (byFeature.isEmpty)
          _EmptyPanel(text: 'Henüz özellik bazlı kayıt yok.')
        else
          Container(
            decoration: BoxDecoration(
              color: Theme.of(context).cardTheme.color ?? cs.surface,
              borderRadius: BorderRadius.circular(GardropRadii.folio),
              border: Border.all(color: cs.outlineVariant),
            ),
            child: Column(
              children: [
                for (var i = 0; i < byFeature.length; i++) ...[
                  if (i > 0) const AtelierHairlineRule(),
                  Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                (byFeature[i]['feature'] as String?) ?? '—',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: tt.bodyMedium?.copyWith(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            Text(
                              _fmtUsd((byFeature[i]['costUsd'] as num?) ?? 0),
                              style: GardropTypography.numericEditorial(
                                context,
                                fontSize: 16,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 3),
                        Text(
                          '${(byFeature[i]['calls'] as num?)?.toInt() ?? 0} çağrı · '
                          '${((((byFeature[i]['costMicros'] as num?)?.toInt() ?? 0) / totalCostMicros) * 100).round()}% · '
                          'Ort. ${_fmtUsd(((byFeature[i]['avgCostMicros'] as num?)?.toInt() ?? 0) / 1e6)} · '
                          '${(byFeature[i]['avgLatencyMs'] as num?)?.toInt() ?? 0} ms',
                          style: tt.labelSmall?.copyWith(
                            color: cs.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: 8),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(3),
                          child: LinearProgressIndicator(
                            value: (((byFeature[i]['costMicros'] as num?)
                                            ?.toInt() ??
                                        0) /
                                    maxFeatMicros)
                                .clamp(0.02, 1.0),
                            minHeight: 5,
                            color: cs.secondary,
                            backgroundColor: GardropStudioWell.defaultColor(
                              context,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),

        const SizedBox(height: 24),

        // Recent Calls
        Text(
          'SON ÇAĞRILAR',
          style: GardropTypography.eyebrow(context, fontSize: 10),
        ),
        const SizedBox(height: 10),
        if (recent.isEmpty)
          _EmptyPanel(text: 'Henüz kaydedilmiş çağrı yok.')
        else
          Container(
            decoration: BoxDecoration(
              color: Theme.of(context).cardTheme.color ?? cs.surface,
              borderRadius: BorderRadius.circular(GardropRadii.folio),
              border: Border.all(color: cs.outlineVariant),
            ),
            child: Column(
              children: [
                for (var i = 0; i < recent.length; i++) ...[
                  if (i > 0) const AtelierHairlineRule(),
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 11,
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 7,
                          height: 7,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: (recent[i]['status'] == 'ok')
                                ? GardropColors.success(context)
                                : cs.error,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${(() {
                                  final lbl = (recent[i]['ownerLabel'] as String?)?.trim() ?? '';
                                  return lbl.isNotEmpty ? lbl : (recent[i]['owner'] ?? 'unknown');
                                })()} · ${recent[i]['feature']}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: tt.bodySmall?.copyWith(
                                  fontWeight: FontWeight.w600,
                                  color: cs.onSurface,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '${recent[i]['model']} · '
                                '${(recent[i]['tokens'] as num?)?.toInt() ?? 0} tok · '
                                '${(recent[i]['latencyMs'] as num?)?.toInt() ?? 0} ms',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: tt.labelSmall?.copyWith(
                                  color: cs.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          _fmtUsd((recent[i]['costUsd'] as num?) ?? 0),
                          style: GardropTypography.numericEditorial(
                            context,
                            fontSize: 14,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
      ],
    );
  }

  Widget _buildBillingCard(BuildContext context, Map<String, dynamic> billing) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final mode = (billing['enforcementMode'] as String?) ?? 'off';
    final activePlus = (billing['activePlusUsers'] as num?)?.toInt() ?? 0;
    final compPlus = (billing['complimentaryPlusUsers'] as num?)?.toInt() ?? 0;
    final unlimitedUsers = (billing['unlimitedUsers'] as num?)?.toInt() ?? 0;
    final liabilityUnits =
        (billing['totalCreditLiabilityCount'] as num?)?.toInt() ?? 0;
    final liabilityUsd = (billing['creditLiabilityUsd'] as num?) ?? 0;
    final budgetUsd = (billing['dailyBudgetUsd'] as num?) ?? 0;
    final todaySpendUsd = (billing['todaySpendUsd'] as num?) ?? 0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'ABONELİK & KREDİ YÜKÜMLÜLÜĞÜ',
                style: GardropTypography.eyebrow(context, fontSize: 10),
              ),
            ),
            Text(
              mode.toUpperCase(),
              style: tt.labelSmall?.copyWith(color: cs.secondary),
            ),
          ],
        ),
        const SizedBox(height: 8),
        GardropSectionCard(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '$activePlus Plus (+$compPlus hediye)${unlimitedUsers > 0 ? ' · $unlimitedUsers Unlimited' : ''}',
                      style: tt.titleSmall,
                    ),
                    Text(
                      'Aktif aboneler',
                      style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
              Container(width: 1, height: 30, color: cs.outlineVariant),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(left: 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '$liabilityUnits Kredi · ${_fmtUsd(liabilityUsd)}',
                        style: tt.titleSmall,
                      ),
                      Text(
                        'Kredi yükümlülüğü',
                        style: tt.bodySmall?.copyWith(
                          color: cs.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        if (budgetUsd > 0) ...[
          const SizedBox(height: 6),
          Text(
            'Bugünkü harcama: ${_fmtUsd(todaySpendUsd)} / günlük bütçe ${_fmtUsd(budgetUsd)}',
            style: tt.bodySmall?.copyWith(
              color: cs.onSurfaceVariant,
              fontSize: 11.5,
            ),
          ),
        ],
      ],
    );
  }
}

class _FolioStat extends StatelessWidget {
  final String value;
  final String label;

  const _FolioStat({required this.value, required this.label});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: GardropTypography.numericEditorial(
            context,
            fontSize: 20,
            color: GardropColors.espressoInk,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: GardropTypography.eyebrow(
            context,
            fontSize: 8.5,
            color: GardropColors.espressoMuted,
          ),
        ),
      ],
    );
  }
}

class _UserCostRow extends StatelessWidget {
  final int index;
  final Map<String, dynamic> data;
  final bool expanded;
  final VoidCallback onToggle;

  const _UserCostRow({
    required this.index,
    required this.data,
    required this.expanded,
    required this.onToggle,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final features = ((data['features'] as List<dynamic>?) ?? const [])
        .whereType<Map<String, dynamic>>()
        .toList();

    return InkWell(
      onTap: onToggle,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                SizedBox(
                  width: 24,
                  child: Text(
                    '$index'.padLeft(2, '0'),
                    style: GardropTypography.eyebrow(
                      context,
                      fontSize: 10,
                      color: cs.secondary,
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        (() {
                          final dn = (data['displayName'] as String?)?.trim() ?? '';
                          if (dn.isNotEmpty) return dn;
                          final em = (data['email'] as String?)?.trim() ?? '';
                          if (em.isNotEmpty) return em;
                          return (data['owner'] as String?) ?? 'unknown';
                        })(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: tt.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${(data['calls'] as num?)?.toInt() ?? 0} çağrı · '
                        '${(data['images'] as num?)?.toInt() ?? 0} görsel · '
                        'En çok: ${(data['topFeature'] as String?) ?? '—'}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: tt.labelSmall?.copyWith(
                          color: cs.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  _AdminDashboardScreenState._fmtUsd(
                    (data['costUsd'] as num?) ?? 0,
                  ),
                  style: GardropTypography.numericEditorial(
                    context,
                    fontSize: 16,
                  ),
                ),
                const SizedBox(width: 4),
                Icon(
                  expanded ? LucideIcons.chevronUp : LucideIcons.chevronDown,
                  size: 15,
                  color: cs.onSurfaceVariant,
                ),
              ],
            ),
            if (expanded && features.isNotEmpty) ...[
              const SizedBox(height: 10),
              const AtelierHairlineRule(),
              const SizedBox(height: 8),
              for (final f in features)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 3),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          '${f['feature']} · ${(f['calls'] as num?)?.toInt() ?? 0} çağrı',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: tt.labelSmall?.copyWith(
                            color: cs.onSurfaceVariant,
                          ),
                        ),
                      ),
                      Text(
                        _AdminDashboardScreenState._fmtUsd(
                          (f['costUsd'] as num?) ?? 0,
                        ),
                        style: tt.labelSmall?.copyWith(
                          color: cs.onSurface,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }
}

class _EmptyPanel extends StatelessWidget {
  final String text;

  const _EmptyPanel({required this.text});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(20),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: Theme.of(context).cardTheme.color ?? cs.surface,
        borderRadius: BorderRadius.circular(GardropRadii.folio),
        border: Border.all(color: cs.outlineVariant),
      ),
      child: Text(
        text,
        style: Theme.of(context).textTheme.bodySmall?.copyWith(
          color: cs.onSurfaceVariant,
        ),
      ),
    );
  }
}
