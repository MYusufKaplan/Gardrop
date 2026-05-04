import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/custom_tags_provider.dart';

/// Desen seçim chip'leri + özel desen ekleme butonu
class PatternChips extends StatelessWidget {
  final List<String> selected;
  final ValueChanged<List<String>> onChanged;

  const PatternChips({
    super.key,
    required this.selected,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final tagsProvider = context.watch<CustomTagsProvider>();
    final allPatterns = tagsProvider.allPatterns;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Desen', style: Theme.of(context).textTheme.titleSmall),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            ...allPatterns.map((pattern) {
              final isSelected = selected.contains(pattern);
              return FilterChip(
                label: Text(pattern),
                selected: isSelected,
                onSelected: (value) {
                  final updated = List<String>.from(selected);
                  if (value) {
                    updated.add(pattern);
                  } else {
                    updated.remove(pattern);
                  }
                  onChanged(updated);
                },
              );
            }),
            // Özel desen ekle butonu
            ActionChip(
              avatar: const Icon(Icons.add, size: 18),
              label: const Text('Ekle'),
              onPressed: () => _showAddPatternDialog(context, tagsProvider),
            ),
          ],
        ),
      ],
    );
  }

  Future<void> _showAddPatternDialog(
    BuildContext context,
    CustomTagsProvider tagsProvider,
  ) async {
    final nameController = TextEditingController();

    final result = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Yeni Desen Ekle'),
        content: TextField(
          controller: nameController,
          decoration: const InputDecoration(
            labelText: 'Desen Adı',
            hintText: 'ör. Paisley',
            border: OutlineInputBorder(),
          ),
          autofocus: true,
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
    );

    if (result == true && nameController.text.trim().isNotEmpty) {
      await tagsProvider.addPattern(nameController.text.trim());
    }

    nameController.dispose();
  }
}
