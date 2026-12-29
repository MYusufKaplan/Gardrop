import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:flex_color_picker/flex_color_picker.dart';
import 'package:provider/provider.dart';

import '../l10n/l10n_helper.dart';
import '../models/clothing_item.dart';
import '../providers/custom_tags_provider.dart';
import '../services/api_service.dart';
import 'image_color_picker.dart';

/// Orantılı renk çubuğu + Ana/İkincil/Vurgu chip'leri + AI renk çıkarıcı.
class ColorPickerChips extends StatefulWidget {
  final List<ClothingColor> selected;
  final ValueChanged<List<ClothingColor>> onChanged;
  final String? imagePath;

  const ColorPickerChips({
    super.key,
    required this.selected,
    required this.onChanged,
    this.imagePath,
  });

  @override
  State<ColorPickerChips> createState() => _ColorPickerChipsState();
}

class _ColorPickerChipsState extends State<ColorPickerChips> {
  late Map<String, Color> _allColors;
  bool _showManualPicker = false;
  bool _isExtracting = false;

  @override
  void initState() {
    super.initState();
    _allColors = context.read<CustomTagsProvider>().allColors;
  }

  void _refreshColors() {
    setState(() {
      _allColors = context.read<CustomTagsProvider>().allColors;
    });
  }

  Color _parseColor(String hex) {
    final clean = hex.replaceAll('#', '').trim();
    final val = int.tryParse('FF$clean', radix: 16);
    return val != null ? Color(val) : Colors.grey;
  }

  Future<void> _extractColorsWithAI() async {
    final path = widget.imagePath;
    if (path == null) return;
    setState(() => _isExtracting = true);
    try {
      final list = await ApiService.extractColors(path);
      if (!mounted) return;
      final parsed = <ClothingColor>[];
      for (final m in list) {
        final name = (m['name'] as String? ?? '').trim();
        final hex = (m['hex'] as String? ?? '')
            .replaceAll('#', '')
            .toUpperCase();
        final pct = (m['percentage'] as num?)?.toInt();
        final role = (m['role'] as String?)?.trim();
        if (name.isNotEmpty && hex.length == 6) {
          parsed.add(
            ClothingColor(name: name, hex: hex, percentage: pct, role: role),
          );
        }
      }
      if (parsed.isNotEmpty) {
        widget.onChanged(parsed);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.l10n.colorAiDone)),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.l10n.colorAiError('$e'))),
      );
    } finally {
      if (mounted) setState(() => _isExtracting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final hasPct = widget.selected.any((c) => (c.percentage ?? 0) > 0);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(context.l10n.commonColors, style: Theme.of(context).textTheme.titleSmall),
        const SizedBox(height: 8),

        // Orantılı renk dağılım çubuğu
        if (widget.selected.isNotEmpty) ...[
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: SizedBox(
              height: 14,
              child: Row(
                children: List.generate(widget.selected.length, (i) {
                  final c = widget.selected[i];
                  final flex = hasPct
                      ? ((c.percentage ?? 1).clamp(1, 100))
                      : 1;
                  return Expanded(
                    flex: flex,
                    child: Container(color: _parseColor(c.hex)),
                  );
                }),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: List.generate(widget.selected.length, (i) {
              final c = widget.selected[i];
              final roleLabel = context.isEn ? c.roleLabelEn : c.roleLabelTr;
              final localizedName = context.locColor(c.name);
              final pctLabel = c.percentage != null ? ' ${c.percentage}%' : '';
              final text = roleLabel != null
                  ? '$roleLabel • $localizedName$pctLabel'
                  : '$localizedName$pctLabel';
              return InputChip(
                avatar: CircleAvatar(
                  backgroundColor: _parseColor(c.hex),
                  radius: 10,
                ),
                label: Text(text),
                onDeleted: () {
                  final updated = List<ClothingColor>.from(widget.selected)
                    ..removeAt(i);
                  widget.onChanged(updated);
                },
              );
            }),
          ),
          const SizedBox(height: 8),
        ],

        // Kompakt aksiyon satırı
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            if (widget.imagePath != null)
              ActionChip(
                avatar: _isExtracting
                    ? const SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(LucideIcons.sparkles, size: 16),
                label: Text(
                  _isExtracting
                      ? context.l10n.colorAnalyzing
                      : context.l10n.colorAiExtract,
                ),
                onPressed: _isExtracting ? null : _extractColorsWithAI,
              ),
            if (widget.imagePath != null)
              ActionChip(
                avatar: const Icon(LucideIcons.pipette, size: 16),
                label: Text(context.l10n.colorPickFromImage),
                onPressed: _pickColorFromImage,
              ),
            ActionChip(
              avatar: Icon(
                _showManualPicker
                    ? LucideIcons.chevronUp
                    : LucideIcons.palette,
                size: 16,
              ),
              label: Text(
                _showManualPicker
                    ? context.l10n.colorHideList
                    : context.l10n.colorManualPick,
              ),
              backgroundColor: _showManualPicker ? cs.primaryContainer : null,
              onPressed: () =>
                  setState(() => _showManualPicker = !_showManualPicker),
            ),
          ],
        ),

        // İsteğe bağlı açılan hazır renk listesi
        if (_showManualPicker) ...[
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              ..._allColors.entries.map((entry) {
                final isSelected = widget.selected.any(
                  (c) => c.name == entry.key,
                );
                return FilterChip(
                  label: Text(context.locColor(entry.key)),
                  selected: isSelected,
                  avatar: CircleAvatar(
                    backgroundColor: entry.value,
                    radius: 10,
                  ),
                  onSelected: (value) {
                    final updated = List<ClothingColor>.from(widget.selected);
                    if (value) {
                      final hex = entry.value
                          .toARGB32()
                          .toRadixString(16)
                          .padLeft(8, '0')
                          .substring(2)
                          .toUpperCase();
                      updated.add(ClothingColor(name: entry.key, hex: hex));
                    } else {
                      updated.removeWhere((c) => c.name == entry.key);
                    }
                    widget.onChanged(updated);
                  },
                );
              }),
              ActionChip(
                avatar: const Icon(LucideIcons.plus, size: 18),
                label: Text(context.l10n.colorCustom),
                onPressed: _showAddColorDialog,
              ),
            ],
          ),
        ],
      ],
    );
  }

  Future<void> _pickColorFromImage() async {
    final nav = Navigator.of(context);
    final color = await nav.push<Color>(
      MaterialPageRoute(
        builder: (_) => ImageColorPicker(imagePath: widget.imagePath!),
      ),
    );

    if (color == null || !mounted) return;

    final name = await _askColorName(color);
    if (name == null || name.isEmpty || !mounted) return;

    final hex = color.toARGB32().toRadixString(16).padLeft(8, '0').substring(2);
    final newColor = ClothingColor(name: name, hex: hex);

    // Save to provider for future use
    await context.read<CustomTagsProvider>().addColor(name, color);
    _refreshColors();

    // Add to item's colors
    final updated = List<ClothingColor>.from(widget.selected);
    updated.add(newColor);
    widget.onChanged(updated);
  }

  Future<String?> _askColorName(Color color) async {
    final controller = TextEditingController();
    final result = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(ctx.l10n.colorNameDialog),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 60,
                height: 60,
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.grey),
                ),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: controller,
                decoration: InputDecoration(
                  labelText: ctx.l10n.colorNameLabel,
                  hintText: ctx.l10n.colorNameHint,
                  border: const OutlineInputBorder(),
                ),
                autofocus: true,
                onSubmitted: (value) => Navigator.pop(ctx, value.trim()),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, null),
            child: Text(ctx.l10n.commonCancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, controller.text.trim()),
            child: Text(ctx.l10n.commonAdd),
          ),
        ],
      ),
    );
    // Dispose after dialog animation completes to avoid "used after disposed" error
    WidgetsBinding.instance.addPostFrameCallback((_) {
      controller.dispose();
    });
    return result;
  }

  Future<void> _showAddColorDialog() async {
    Color pickedColor = Colors.teal;
    final nameController = TextEditingController();

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text(ctx.l10n.colorAddNewDialog),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nameController,
                  decoration: InputDecoration(
                    labelText: ctx.l10n.colorNameLabel,
                    hintText: ctx.l10n.colorNameCoralHint,
                    border: const OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 16),
                ColorPicker(
                  color: pickedColor,
                  onColorChanged: (color) {
                    setDialogState(() => pickedColor = color);
                  },
                  pickersEnabled: const <ColorPickerType, bool>{
                    ColorPickerType.primary: false,
                    ColorPickerType.accent: false,
                    ColorPickerType.wheel: true,
                  },
                  enableShadesSelection: false,
                  width: 36,
                  height: 36,
                  borderRadius: 18,
                  heading: Text(ctx.l10n.colorPickHeading),
                  showColorCode: true,
                  colorCodeHasColor: true,
                  copyPasteBehavior: const ColorPickerCopyPasteBehavior(
                    parseShortHexCode: true,
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(ctx.l10n.commonCancel),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(ctx.l10n.commonAdd),
            ),
          ],
        ),
      ),
    );

    final name = nameController.text.trim();
    // Dispose after dialog animation completes
    WidgetsBinding.instance.addPostFrameCallback((_) {
      nameController.dispose();
    });

    if (confirmed != true || name.isEmpty || !mounted) return;

    await context.read<CustomTagsProvider>().addColor(name, pickedColor);
    _refreshColors();
  }
}
