import 'package:flutter/material.dart';
import 'package:flex_color_picker/flex_color_picker.dart';
import 'package:provider/provider.dart';

import '../models/clothing_item.dart';
import '../providers/custom_tags_provider.dart';
import 'image_color_picker.dart';

/// Renk seçim chip'leri + özel renk ekleme butonu.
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

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Renkler', style: Theme.of(context).textTheme.titleSmall),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            ..._allColors.entries.map((entry) {
              final isSelected = widget.selected.any(
                (c) => c.name == entry.key,
              );
              return FilterChip(
                label: Text(entry.key),
                selected: isSelected,
                avatar: CircleAvatar(backgroundColor: entry.value, radius: 10),
                onSelected: (value) {
                  final updated = List<ClothingColor>.from(widget.selected);
                  if (value) {
                    final hex = entry.value
                        .toARGB32()
                        .toRadixString(16)
                        .padLeft(8, '0')
                        .substring(2);
                    updated.add(ClothingColor(name: entry.key, hex: hex));
                  } else {
                    updated.removeWhere((c) => c.name == entry.key);
                  }
                  widget.onChanged(updated);
                },
              );
            }),
            ActionChip(
              avatar: const Icon(Icons.add, size: 18),
              label: const Text('Ekle'),
              onPressed: _showAddColorDialog,
            ),
            if (widget.imagePath != null)
              ActionChip(
                avatar: const Icon(Icons.colorize, size: 18),
                label: const Text('Fotoğraftan Seç'),
                onPressed: _pickColorFromImage,
              ),
          ],
        ),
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
        title: const Text('Rengi Adlandır'),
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
                decoration: const InputDecoration(
                  labelText: 'Renk Adı',
                  hintText: 'ör. Açık Mavi',
                  border: OutlineInputBorder(),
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
            child: const Text('İptal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, controller.text.trim()),
            child: const Text('Ekle'),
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
          title: const Text('Yeni Renk Ekle'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nameController,
                  decoration: const InputDecoration(
                    labelText: 'Renk Adı',
                    hintText: 'ör. Mercan',
                    border: OutlineInputBorder(),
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
                  heading: const Text('Renk Seç'),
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
              child: const Text('İptal'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Ekle'),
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
