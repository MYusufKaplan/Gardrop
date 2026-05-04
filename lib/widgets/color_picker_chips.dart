import 'package:flutter/material.dart';
import 'package:flex_color_picker/flex_color_picker.dart';
import 'package:provider/provider.dart';

import '../models/clothing_item.dart';
import '../providers/custom_tags_provider.dart';

/// Renk seçim chip'leri + özel renk ekleme butonu.
/// ClothingColor (ad + hex) ile çalışır.
class ColorPickerChips extends StatelessWidget {
  final List<ClothingColor> selected;
  final ValueChanged<List<ClothingColor>> onChanged;

  const ColorPickerChips({
    super.key,
    required this.selected,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final tagsProvider = context.watch<CustomTagsProvider>();
    final allColors = tagsProvider.allColors; // Map<String, Color>

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Renkler', style: Theme.of(context).textTheme.titleSmall),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            ...allColors.entries.map((entry) {
              final isSelected = selected.any((c) => c.name == entry.key);
              return FilterChip(
                label: Text(entry.key),
                selected: isSelected,
                avatar: CircleAvatar(backgroundColor: entry.value, radius: 10),
                onSelected: (value) {
                  final updated = List<ClothingColor>.from(selected);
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
                  onChanged(updated);
                },
              );
            }),
            // Özel renk ekle butonu
            ActionChip(
              avatar: const Icon(Icons.add, size: 18),
              label: const Text('Ekle'),
              onPressed: () => _showAddColorDialog(context, tagsProvider),
            ),
          ],
        ),
      ],
    );
  }

  Future<void> _showAddColorDialog(
    BuildContext context,
    CustomTagsProvider tagsProvider,
  ) async {
    Color pickedColor = Colors.teal;
    final nameController = TextEditingController();

    final result = await showDialog<bool>(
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

    if (result == true && nameController.text.trim().isNotEmpty) {
      await tagsProvider.addColor(nameController.text.trim(), pickedColor);
    }

    nameController.dispose();
  }
}
