import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../providers/custom_tags_provider.dart';

/// Desen seçim chip'leri + özel desen ekleme butonu
class PatternChips extends StatefulWidget {
  final List<String> selected;
  final ValueChanged<List<String>> onChanged;

  const PatternChips({
    super.key,
    required this.selected,
    required this.onChanged,
  });

  @override
  State<PatternChips> createState() => _PatternChipsState();
}

class _PatternChipsState extends State<PatternChips> {
  late List<String> _allPatterns;

  @override
  void initState() {
    super.initState();
    _allPatterns = context.read<CustomTagsProvider>().allPatterns;
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Desen', style: Theme.of(context).textTheme.titleSmall),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            ..._allPatterns.map((pattern) {
              final isSelected = widget.selected.contains(pattern);
              return FilterChip(
                label: Text(pattern),
                selected: isSelected,
                onSelected: (value) {
                  final updated = List<String>.from(widget.selected);
                  if (value) {
                    updated.add(pattern);
                  } else {
                    updated.remove(pattern);
                  }
                  widget.onChanged(updated);
                },
              );
            }),
            ActionChip(
              avatar: const Icon(LucideIcons.plus, size: 18),
              label: const Text('Ekle'),
              onPressed: _showAddPatternDialog,
            ),
          ],
        ),
      ],
    );
  }

  Future<void> _showAddPatternDialog() async {
    final controller = TextEditingController();

    final result = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Yeni Desen Ekle'),
        content: TextField(
          controller: controller,
          decoration: const InputDecoration(
            labelText: 'Desen Adı',
            hintText: 'ör. Paisley',
            border: OutlineInputBorder(),
          ),
          autofocus: true,
          onSubmitted: (value) => Navigator.pop(ctx, value.trim()),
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
    WidgetsBinding.instance.addPostFrameCallback((_) {
      controller.dispose();
    });

    if (result == null || result.isEmpty || !mounted) return;

    await context.read<CustomTagsProvider>().addPattern(result);
    setState(() {
      _allPatterns = context.read<CustomTagsProvider>().allPatterns;
    });
  }
}
