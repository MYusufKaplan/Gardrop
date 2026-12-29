import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../services/api_service.dart';

/// Compact in-app reporting trigger for AI-generated outputs.
/// Satisfies Google Play AI-Generated Content Policy & Apple Guideline 1.2.
class ReportAiContentButton extends StatelessWidget {
  final String feature;
  final String? contentSnippet;
  final String label;
  final bool compact;
  final bool onDark;

  const ReportAiContentButton({
    super.key,
    required this.feature,
    this.contentSnippet,
    this.label = 'Sonucu Bildir',
    this.compact = true,
    this.onDark = false,
  });

  Future<void> _openReportSheet(BuildContext context) async {
    final submitted = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      useSafeArea: true,
      builder: (_) => _ReportAiContentSheet(
        feature: feature,
        contentSnippet: contentSnippet,
      ),
    );
    if (submitted == true && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Geri bildirimin iletildi, teşekkürler.'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final fg = onDark
        ? Colors.white.withValues(alpha: 0.72)
        : cs.onSurfaceVariant;

    return TextButton.icon(
      style: TextButton.styleFrom(
        foregroundColor: fg,
        visualDensity: compact ? VisualDensity.compact : VisualDensity.standard,
        padding: EdgeInsets.symmetric(horizontal: compact ? 8 : 12, vertical: 4),
        minimumSize: Size.zero,
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
      onPressed: () => _openReportSheet(context),
      icon: Icon(LucideIcons.flag, size: compact ? 13 : 15),
      label: Text(
        label,
        style: TextStyle(fontSize: compact ? 11.5 : 13),
      ),
    );
  }
}

class _ReportAiContentSheet extends StatefulWidget {
  final String feature;
  final String? contentSnippet;

  const _ReportAiContentSheet({
    required this.feature,
    this.contentSnippet,
  });

  @override
  State<_ReportAiContentSheet> createState() => _ReportAiContentSheetState();
}

class _ReportAiContentSheetState extends State<_ReportAiContentSheet> {
  static const _reasons = <String>[
    'Uygunsuz veya rahatsız edici içerik',
    'Görsel bozuk / gerçeğe aykırı',
    'Yanlış stil veya kategori bilgisi',
    'Diğer',
  ];

  String _selectedReason = _reasons.first;
  final _detailsController = TextEditingController();
  bool _submitting = false;
  String? _error;

  @override
  void dispose() {
    _detailsController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_submitting) return;
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      await ApiService.reportAiContent(
        feature: widget.feature,
        reason: _selectedReason,
        details: _detailsController.text.trim(),
        contentSnippet: widget.contentSnippet,
      );
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _error = 'Bildirim gönderilemedi. Lütfen tekrar dene.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;

    return Padding(
      padding: EdgeInsets.fromLTRB(20, 4, 20, 20 + bottomInset),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text('AI Sonucunu Bildir', style: tt.titleMedium),
                ),
                IconButton(
                  tooltip: 'Kapat',
                  onPressed: () => Navigator.of(context).pop(false),
                  icon: const Icon(LucideIcons.x, size: 18),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              'Bu çıktıyı inceleyip AI kalitesini ve güvenliğini iyileştirmek için kullanacağız.',
              style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant),
            ),
            const SizedBox(height: 12),
            RadioGroup<String>(
              groupValue: _selectedReason,
              onChanged: (v) {
                if (v != null) setState(() => _selectedReason = v);
              },
              child: Column(
                children: _reasons
                    .map(
                      (r) => RadioListTile<String>(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        title: Text(r, style: tt.bodyMedium),
                        value: r,
                      ),
                    )
                    .toList(),
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _detailsController,
              maxLines: 2,
              maxLength: 500,
              decoration: const InputDecoration(
                labelText: 'Ek açıklama (isteğe bağlı)',
                hintText: 'Sorunu kısaca anlatabilirsin...',
                border: OutlineInputBorder(),
                isDense: true,
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: 6),
              Text(
                _error!,
                style: tt.bodySmall?.copyWith(color: cs.error),
              ),
            ],
            const SizedBox(height: 10),
            FilledButton(
              onPressed: _submitting ? null : _submit,
              child: _submitting
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('Bildir'),
            ),
          ],
        ),
      ),
    );
  }
}
