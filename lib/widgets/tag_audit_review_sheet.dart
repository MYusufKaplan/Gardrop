import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../design_system/gardrop_components.dart';
import '../design_system/gardrop_theme.dart';
import '../l10n/l10n_helper.dart';
import '../models/clothing_item.dart';
import '../providers/wardrobe_provider.dart';
import 'server_image.dart';

const _allowedAuditFields = {
  'subCategory',
  'fit',
  'fabric',
  'season',
  'occasion',
  'pattern',
};

final _auditReasonReplacements = <(RegExp, String, String)>[
  (RegExp(r'\bsub_?category\b', caseSensitive: false), 'alt kategori', 'Alt kategori'),
  (RegExp(r'\bfabric\b', caseSensitive: false), 'kumaş', 'Kumaş'),
  (RegExp(r'\bseasons?\b', caseSensitive: false), 'mevsim', 'Mevsim'),
  (RegExp(r'\boccasions?\b', caseSensitive: false), 'kullanım alanı', 'Kullanım alanı'),
  (RegExp(r'\bpatterns?\b', caseSensitive: false), 'desen', 'Desen'),
  (RegExp(r'\bcategory\b', caseSensitive: false), 'kategori', 'Kategori'),
];

String _foldTurkishLower(String s) {
  return s.trim().replaceAll('İ', 'i').replaceAll('I', 'ı').toLowerCase();
}

bool _isAuditMultiField(String field) {
  return field == 'season' || field == 'occasion' || field == 'pattern';
}

/// Maps raw backend audit field keys to localized labels.
String auditFieldLabel(String field, {BuildContext? context}) {
  final l = context != null ? context.l10n : AppLocale.current;
  switch (field) {
    case 'subCategory':
      return l.auditFieldSubCategory;
    case 'fit':
      return l.auditFieldFit;
    case 'fabric':
      return l.auditFieldFabric;
    case 'season':
      return l.auditFieldSeason;
    case 'occasion':
      return l.auditFieldOccasion;
    case 'pattern':
      return l.auditFieldPattern;
    default:
      return l.auditFieldDefault;
  }
}

/// Maps raw backend audit field keys to verified Lucide icons.
IconData auditFieldIcon(String field) {
  switch (field) {
    case 'subCategory':
      return LucideIcons.shirt;
    case 'fit':
      return LucideIcons.slidersHorizontal;
    case 'fabric':
      return LucideIcons.layers;
    case 'season':
      return LucideIcons.cloudSun;
    case 'occasion':
      return LucideIcons.calendar;
    case 'pattern':
      return LucideIcons.grid;
    default:
      return LucideIcons.sparkles;
  }
}

/// Defense-in-depth sanitizer replacing leaked raw field keys in audit reasons.
String sanitizeAuditReason(String raw) {
  var s = raw.trim();
  if (s.isEmpty) return '';
  for (final (regex, repl, cap) in _auditReasonReplacements) {
    s = s.replaceAllMapped(regex, (m) => m.start == 0 ? cap : repl);
  }
  return s;
}

String _normalizeAuditValue(String field, String raw) {
  var v = raw.trim();
  if (v.isEmpty) return '';
  if (field == 'subCategory') {
    final slash = v.lastIndexOf('/');
    if (slash >= 0) {
      v = v.substring(slash + 1).trim();
    }
    return v;
  }
  if (_isAuditMultiField(field)) {
    final seen = <String>{};
    final out = <String>[];
    for (final part in v.split(',')) {
      final t = part.trim();
      if (t.isEmpty) continue;
      final key = _foldTurkishLower(t);
      if (seen.add(key)) {
        out.add(t);
      }
    }
    return out.join(', ');
  }
  return v;
}

String _canonicalMultiKey(String value) {
  if (value.trim().isEmpty) return '';
  final keys = <String>{};
  for (final part in value.split(',')) {
    final k = _foldTurkishLower(part);
    if (k.isNotEmpty) keys.add(k);
  }
  final sorted = keys.toList()..sort();
  return sorted.join(',');
}

String _actualFieldValue(ClothingItem item, String field) {
  switch (field) {
    case 'subCategory':
      return (item.subCategory ?? '').trim();
    case 'fit':
      return (item.fit ?? '').trim();
    case 'fabric':
      return (item.fabric ?? '').trim();
    case 'season':
      return _normalizeAuditValue(field, item.seasons.join(', '));
    case 'occasion':
      return _normalizeAuditValue(field, item.occasions.join(', '));
    case 'pattern':
      return _normalizeAuditValue(field, item.patterns.join(', '));
    default:
      return '';
  }
}

/// Typed actionable audit suggestion grounded against the live [ClothingItem].
class AuditReviewItem {
  final ClothingItem item;
  final String field;
  final String currentValue;
  final String suggestedValue;
  final String reason;

  const AuditReviewItem({
    required this.item,
    required this.field,
    required this.currentValue,
    required this.suggestedValue,
    required this.reason,
  });

  String get key => '${item.uid}|$field';
}

/// Filters raw server audit issues to actionable, deduplicated items present in [byUid].
List<AuditReviewItem> filterActionableAuditIssues(
  List<Map<String, dynamic>> rawIssues,
  Map<String, ClothingItem> byUid,
) {
  final seen = <String>{};
  final result = <AuditReviewItem>[];
  for (final iss in rawIssues) {
    final uid = (iss['itemUid'] as String? ?? '').trim();
    final field = (iss['field'] as String? ?? '').trim();
    if (!_allowedAuditFields.contains(field)) continue;
    final item = byUid[uid];
    if (item == null) continue;
    final dedupeKey = '$uid|$field';
    if (seen.contains(dedupeKey)) continue;

    final suggested = _normalizeAuditValue(
      field,
      iss['suggestedValue'] as String? ?? '',
    );
    if (suggested.isEmpty) continue;

    final current = _actualFieldValue(item, field);
    final isNoOp = _isAuditMultiField(field)
        ? _canonicalMultiKey(current) == _canonicalMultiKey(suggested)
        : _foldTurkishLower(current) == _foldTurkishLower(suggested);
    if (isNoOp) continue;

    seen.add(dedupeKey);
    result.add(
      AuditReviewItem(
        item: item,
        field: field,
        currentValue: current,
        suggestedValue: suggested,
        reason: sanitizeAuditReason(iss['reason'] as String? ?? ''),
      ),
    );
  }
  return result;
}

Future<void> showTagAuditReviewSheet(
  BuildContext context, {
  required List<Map<String, dynamic>> initialIssues,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    useSafeArea: true,
    builder: (_) => TagAuditReviewSheet(initialIssues: initialIssues),
  );
}

class TagAuditReviewSheet extends StatefulWidget {
  final List<Map<String, dynamic>> initialIssues;

  const TagAuditReviewSheet({super.key, required this.initialIssues});

  @override
  State<TagAuditReviewSheet> createState() => _TagAuditReviewSheetState();
}

class _TagAuditReviewSheetState extends State<TagAuditReviewSheet> {
  bool _initialized = false;
  late List<AuditReviewItem> _items;
  int _total = 0;
  int _appliedCount = 0;
  int _dismissedCount = 0;
  String? _applyingKey;
  bool _batchApplying = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialized) return;
    _initialized = true;
    final wardrobe = context.read<WardrobeProvider>();
    final byUid = <String, ClothingItem>{
      for (final i in wardrobe.allItems) i.uid: i,
    };
    _items = filterActionableAuditIssues(widget.initialIssues, byUid);
    _total = _items.length;
  }

  String _applyFieldMutation(
    ClothingItem item,
    String field,
    String suggestedVal,
  ) {
    switch (field) {
      case 'subCategory':
        item.subCategory = suggestedVal;
        return suggestedVal;
      case 'fit':
        item.fit = suggestedVal;
        return suggestedVal;
      case 'fabric':
        item.fabric = suggestedVal;
        return suggestedVal;
      case 'season':
        item.seasons = suggestedVal
            .split(',')
            .map((s) => s.trim())
            .where((s) => s.isNotEmpty)
            .toList();
        return suggestedVal;
      case 'occasion':
        item.occasions = suggestedVal
            .split(',')
            .map((s) => s.trim())
            .where((s) => s.isNotEmpty)
            .toList();
        return suggestedVal;
      case 'pattern':
        item.patterns = suggestedVal
            .split(',')
            .map((s) => s.trim())
            .where((s) => s.isNotEmpty)
            .toList();
        return suggestedVal;
      default:
        return '';
    }
  }

  Object? _snapshotField(ClothingItem item, String field) {
    switch (field) {
      case 'subCategory':
        return item.subCategory;
      case 'fit':
        return item.fit;
      case 'fabric':
        return item.fabric;
      case 'season':
        return List<String>.from(item.seasons);
      case 'occasion':
        return List<String>.from(item.occasions);
      case 'pattern':
        return List<String>.from(item.patterns);
      default:
        return null;
    }
  }

  void _restoreField(ClothingItem item, String field, Object? snapshot) {
    switch (field) {
      case 'subCategory':
        item.subCategory = snapshot as String?;
        break;
      case 'fit':
        item.fit = snapshot as String?;
        break;
      case 'fabric':
        item.fabric = snapshot as String?;
        break;
      case 'season':
        item.seasons = snapshot as List<String>;
        break;
      case 'occasion':
        item.occasions = snapshot as List<String>;
        break;
      case 'pattern':
        item.patterns = snapshot as List<String>;
        break;
    }
  }

  Future<bool> _persistEntry(AuditReviewItem entry) async {
    final provider = context.read<WardrobeProvider>();
    final prev = _snapshotField(entry.item, entry.field);
    _applyFieldMutation(entry.item, entry.field, entry.suggestedValue);
    try {
      await provider.updateItem(entry.item);
      return true;
    } catch (e) {
      _restoreField(entry.item, entry.field, prev);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              context.l10n.auditUpdateFailed(entry.item.name, '$e'),
            ),
          ),
        );
      }
      return false;
    }
  }

  Future<void> _applyOne(AuditReviewItem entry) async {
    if (_batchApplying || _applyingKey != null) return;
    setState(() => _applyingKey = entry.key);
    final ok = await _persistEntry(entry);
    if (!mounted) return;
    setState(() {
      _applyingKey = null;
      if (ok) {
        HapticFeedback.lightImpact();
        _items.removeWhere((e) => e.key == entry.key);
        _appliedCount++;
      }
    });
  }

  void _dismissOne(AuditReviewItem entry) {
    if (_batchApplying || _applyingKey != null) return;
    HapticFeedback.selectionClick();
    setState(() {
      _items.removeWhere((e) => e.key == entry.key);
      _dismissedCount++;
    });
  }

  Future<void> _applyAll() async {
    if (_batchApplying || _applyingKey != null || _items.isEmpty) return;
    setState(() => _batchApplying = true);
    final pending = List<AuditReviewItem>.from(_items);
    for (final entry in pending) {
      final ok = await _persistEntry(entry);
      if (!mounted) return;
      if (!ok) {
        break;
      }
      setState(() {
        _items.removeWhere((e) => e.key == entry.key);
        _appliedCount++;
      });
    }
    if (!mounted) return;
    if (_items.isEmpty) {
      HapticFeedback.mediumImpact();
    }
    setState(() => _batchApplying = false);
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final remaining = _items.length;
    final handled = _total - remaining;
    final progress = _total == 0 ? 1.0 : (handled / _total).clamp(0.0, 1.0);

    final eyebrowText = remaining == 0
        ? context.l10n.auditEyebrowDone
        : handled == 0
        ? context.l10n.auditEyebrowSuggestions(remaining)
        : context.l10n.auditEyebrowRemaining(remaining);

    return SafeArea(
      top: false,
      child: DraggableScrollableSheet(
        initialChildSize: 0.78,
        minChildSize: 0.45,
        maxChildSize: 0.94,
        expand: false,
        builder: (_, controller) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 12, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              eyebrowText,
                              style: GardropTypography.eyebrow(
                                context,
                                fontSize: 10,
                                color: cs.secondary,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              context.l10n.auditTitle,
                              style: GardropTypography.editorial(
                                context,
                                fontSize: 24,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: context.l10n.commonClose,
                        onPressed: () => Navigator.of(context).pop(),
                        icon: const Icon(LucideIcons.x, size: 20),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(2),
                    child: LinearProgressIndicator(
                      value: progress,
                      minHeight: 2,
                      color: cs.secondary,
                      backgroundColor: cs.outlineVariant.withValues(alpha: 0.35),
                    ),
                  ),
                  if (remaining > 0) ...[
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            _appliedCount > 0
                                ? context.l10n.auditAppliedCount(_appliedCount)
                                : context.l10n.auditHint,
                            style: tt.bodySmall?.copyWith(
                              color: cs.onSurfaceVariant,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (remaining >= 2)
                          TextButton.icon(
                            onPressed:
                                (_batchApplying || _applyingKey != null)
                                ? null
                                : _applyAll,
                            style: TextButton.styleFrom(
                              visualDensity: VisualDensity.compact,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 4,
                              ),
                            ),
                            icon: _batchApplying
                                ? SizedBox(
                                    width: 13,
                                    height: 13,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 1.8,
                                      color: cs.secondary,
                                    ),
                                  )
                                : const Icon(
                                    LucideIcons.checkCircle2,
                                    size: 15,
                                  ),
                            label: Text(context.l10n.auditApplyAll),
                          ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
            const AtelierHairlineRule(),
            Expanded(
              child: _items.isEmpty
                  ? _CompletionState(
                      appliedCount: _appliedCount,
                      dismissedCount: _dismissedCount,
                      onDone: () => Navigator.of(context).pop(),
                    )
                  : ListView.builder(
                      controller: controller,
                      padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
                      itemCount: _items.length,
                      itemBuilder: (_, idx) {
                        final entry = _items[idx];
                        return _AuditIssueCard(
                          entry: entry,
                          isApplying: _applyingKey == entry.key,
                          busy: _batchApplying || _applyingKey != null,
                          onDismiss: () => _dismissOne(entry),
                          onApply: () => _applyOne(entry),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AuditIssueCard extends StatelessWidget {
  final AuditReviewItem entry;
  final bool isApplying;
  final bool busy;
  final VoidCallback onDismiss;
  final VoidCallback onApply;

  const _AuditIssueCard({
    required this.entry,
    required this.isApplying,
    required this.busy,
    required this.onDismiss,
    required this.onApply,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final item = entry.item;

    final diffWellBg = isDark
        ? GardropColors.darkStudioWell
        : GardropColors.lightSubtle;

    Widget thumb;
    if (item.localImageBytes != null) {
      thumb = ServerImage(
        imagePath: item.imagePath,
        memoryBytes: item.localImageBytes,
        thumbnail: true,
        fit: BoxFit.contain,
      );
    } else if (item.imagePath.trim().isEmpty) {
      thumb = Center(
        child: Icon(
          LucideIcons.shirt,
          size: 20,
          color: cs.onSurfaceVariant.withValues(alpha: 0.55),
        ),
      );
    } else {
      thumb = ServerImage(
        imagePath: item.imagePath,
        thumbnail: true,
        fit: BoxFit.contain,
      );
    }

    return GardropSectionCard(
      padding: const EdgeInsets.all(14),
      margin: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 52,
                height: 64,
                child: GardropStudioWell(
                  radius: GardropRadii.gallery,
                  padding: const EdgeInsets.all(4),
                  child: thumb,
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
                            context.isEn
                                ? context
                                      .locTaxonomy(item.category)
                                      .toUpperCase()
                                : GardropTypography.toUpperTr(item.category),
                            style: GardropTypography.eyebrow(
                              context,
                              fontSize: 9.5,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 2.5,
                          ),
                          decoration: BoxDecoration(
                            color: cs.secondary.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(4),
                            border: Border.all(
                              color: cs.secondary.withValues(alpha: 0.25),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                auditFieldIcon(entry.field),
                                size: 11,
                                color: cs.secondary,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                auditFieldLabel(entry.field, context: context),
                                style: tt.labelSmall?.copyWith(
                                  color: cs.secondary,
                                  fontWeight: FontWeight.w600,
                                  fontSize: 10.5,
                                  height: 1.1,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 5),
                    Text(
                      item.name,
                      style: tt.titleMedium,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (entry.reason.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        entry.reason,
                        style: tt.bodySmall?.copyWith(
                          color: cs.onSurfaceVariant,
                          height: 1.38,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
            decoration: BoxDecoration(
              color: diffWellBg,
              borderRadius: BorderRadius.circular(6),
              border: Border.all(
                color: cs.outlineVariant.withValues(alpha: 0.7),
              ),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        context.l10n.auditCurrentLabel,
                        style: GardropTypography.eyebrow(
                          context,
                          fontSize: 8.5,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        entry.currentValue.isEmpty
                            ? context.l10n.auditUnspecified
                            : context.locTaxonomyList(entry.currentValue),
                        style: tt.bodySmall?.copyWith(
                          color: cs.onSurfaceVariant,
                          fontStyle: entry.currentValue.isEmpty
                              ? FontStyle.italic
                              : FontStyle.normal,
                          decoration: entry.currentValue.isEmpty
                              ? TextDecoration.none
                              : TextDecoration.lineThrough,
                          decorationColor: cs.onSurfaceVariant.withValues(
                            alpha: 0.6,
                          ),
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Icon(
                    LucideIcons.arrowRight,
                    size: 14,
                    color: cs.secondary,
                  ),
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        context.l10n.auditSuggestedLabel,
                        style: GardropTypography.eyebrow(
                          context,
                          fontSize: 8.5,
                          color: cs.secondary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        context.locTaxonomyList(entry.suggestedValue),
                        style: tt.bodySmall?.copyWith(
                          color: cs.onSurface,
                          fontWeight: FontWeight.w600,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                flex: 2,
                child: SizedBox(
                  height: 40,
                  child: OutlinedButton(
                    onPressed: busy ? null : onDismiss,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: cs.onSurfaceVariant,
                      side: BorderSide(color: cs.outlineVariant),
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                    ),
                    child: Text(context.l10n.auditIgnore),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                flex: 3,
                child: SizedBox(
                  height: 40,
                  child: FilledButton(
                    onPressed: busy ? null : onApply,
                    style: FilledButton.styleFrom(
                      backgroundColor: cs.secondary,
                      foregroundColor: cs.onSecondary,
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                    ),
                    child: isApplying
                        ? SizedBox(
                            width: 15,
                            height: 15,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: cs.onSecondary,
                            ),
                          )
                        : Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(LucideIcons.check, size: 15),
                              const SizedBox(width: 6),
                              Text(context.l10n.commonApply),
                            ],
                          ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _CompletionState extends StatelessWidget {
  final int appliedCount;
  final int dismissedCount;
  final VoidCallback onDone;

  const _CompletionState({
    required this.appliedCount,
    required this.dismissedCount,
    required this.onDone,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final sage = GardropColors.success(context);

    final parts = <String>[
      if (appliedCount > 0) context.l10n.auditDoneApplied(appliedCount),
      if (dismissedCount > 0) context.l10n.auditDoneDismissed(dismissedCount),
    ];
    final summary = parts.isEmpty
        ? context.l10n.auditEyebrowDone
        : parts.join(' · ');

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                color: sage.withValues(alpha: 0.14),
                shape: BoxShape.circle,
              ),
              child: Icon(LucideIcons.check, size: 26, color: sage),
            ),
            const SizedBox(height: 16),
            Text(
              context.l10n.auditDoneTitle,
              style: GardropTypography.editorial(context, fontSize: 22),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 6),
            Text(
              summary,
              style: tt.bodyMedium?.copyWith(color: cs.onSurfaceVariant),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 22),
            SizedBox(
              width: 160,
              height: 44,
              child: FilledButton(
                onPressed: onDone,
                child: Text(context.l10n.commonDone),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
