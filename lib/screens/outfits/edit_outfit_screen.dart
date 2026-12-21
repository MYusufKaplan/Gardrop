import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../../constants/categories.dart';
import '../../models/outfit.dart';
import '../../providers/outfit_provider.dart';
import '../../providers/wardrobe_provider.dart';
import '../../widgets/server_image.dart';

class EditOutfitScreen extends StatefulWidget {
  final Outfit outfit;

  const EditOutfitScreen({super.key, required this.outfit});

  @override
  State<EditOutfitScreen> createState() => _EditOutfitScreenState();
}

class _EditOutfitScreenState extends State<EditOutfitScreen> {
  late final TextEditingController _nameController;
  late final TextEditingController _notesController;
  late Set<String> _selectedItemUids;
  late String? _selectedOccasion;
  late String? _selectedSeason;
  String? _filterCategory;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.outfit.name);
    _notesController = TextEditingController(text: widget.outfit.notes ?? '');
    _selectedItemUids = Set.from(widget.outfit.clothingItemUids);
    _selectedOccasion = widget.outfit.occasion;
    _selectedSeason = widget.outfit.season;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final wardrobeProvider = context.watch<WardrobeProvider>();
    final allItems = wardrobeProvider.allItems
        .where((i) => !i.isArchived)
        .toList();

    final filteredItems = _filterCategory != null
        ? allItems.where((i) => i.category == _filterCategory).toList()
        : allItems;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Kombini Düzenle'),
        actions: [
          TextButton(
            onPressed: _selectedItemUids.length >= 2 ? _save : null,
            child: const Text('Kaydet'),
          ),
        ],
      ),
      body: Column(
        children: [
          // Kombin adı
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: TextField(
              controller: _nameController,
              decoration: const InputDecoration(
                labelText: 'Kombin Adı',
                border: OutlineInputBorder(),
              ),
            ),
          ),

          // Durum ve mevsim
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                Expanded(
                  child: DropdownButtonFormField<String>(
                    initialValue: _selectedOccasion,
                    decoration: const InputDecoration(
                      labelText: 'Kullanım',
                      border: OutlineInputBorder(),
                      contentPadding: EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                    ),
                    isExpanded: true,
                    items: [
                      const DropdownMenuItem(
                        value: null,
                        child: Text('Seçilmedi'),
                      ),
                      ...Occasions.all.map(
                        (o) => DropdownMenuItem(value: o, child: Text(o)),
                      ),
                    ],
                    onChanged: (v) => setState(() => _selectedOccasion = v),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: DropdownButtonFormField<String>(
                    initialValue: _selectedSeason,
                    decoration: const InputDecoration(
                      labelText: 'Mevsim',
                      border: OutlineInputBorder(),
                      contentPadding: EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                    ),
                    isExpanded: true,
                    items: [
                      const DropdownMenuItem(
                        value: null,
                        child: Text('Seçilmedi'),
                      ),
                      ...Seasons.all.map(
                        (s) => DropdownMenuItem(value: s, child: Text(s)),
                      ),
                    ],
                    onChanged: (v) => setState(() => _selectedSeason = v),
                  ),
                ),
              ],
            ),
          ),

          // Notlar
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: TextField(
              controller: _notesController,
              decoration: const InputDecoration(
                labelText: 'Notlar',
                border: OutlineInputBorder(),
              ),
              maxLines: 2,
            ),
          ),

          const SizedBox(height: 12),

          // Seçilen kıyafetler
          if (_selectedItemUids.isNotEmpty) ...[
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  Text(
                    'Seçilen: ${_selectedItemUids.length} parça',
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                  const Spacer(),
                  TextButton(
                    onPressed: () => setState(() => _selectedItemUids.clear()),
                    child: const Text('Temizle'),
                  ),
                ],
              ),
            ),
            SizedBox(
              height: 80,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                children: _selectedItemUids.map((uid) {
                  final item = allItems.firstWhere(
                    (i) => i.uid == uid,
                    orElse: () => allItems.first,
                  );
                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: Stack(
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: ServerImage(
                            imagePath: item.imagePath,
                            width: 70,
                            height: 70,
                            fit: BoxFit.cover,
                          ),
                        ),
                        Positioned(
                          top: -4,
                          right: -4,
                          child: GestureDetector(
                            onTap: () =>
                                setState(() => _selectedItemUids.remove(uid)),
                            child: const CircleAvatar(
                              radius: 10,
                              backgroundColor: Colors.red,
                              child: Icon(
                                LucideIcons.x,
                                size: 12,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                }).toList(),
              ),
            ),
            const Divider(),
          ],

          // Kategori filtresi
          SizedBox(
            height: 46,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              children: [
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: FilterChip(
                    label: const Text('Tümü'),
                    selected: _filterCategory == null,
                    onSelected: (_) => setState(() => _filterCategory = null),
                  ),
                ),
                ...Categories.all.map(
                  (cat) => Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: FilterChip(
                      label: Text(cat),
                      selected: _filterCategory == cat,
                      onSelected: (_) => setState(
                        () => _filterCategory = _filterCategory == cat
                            ? null
                            : cat,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 8),

          // Kıyafet seçim ızgarası
          Expanded(
            child: filteredItems.isEmpty
                ? const Center(child: Text('Bu kategoride kıyafet yok'))
                : GridView.builder(
                    padding: const EdgeInsets.all(12),
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 3,
                          crossAxisSpacing: 8,
                          mainAxisSpacing: 8,
                        ),
                    itemCount: filteredItems.length,
                    itemBuilder: (context, index) {
                      final item = filteredItems[index];
                      final isSelected = _selectedItemUids.contains(item.uid);

                      return GestureDetector(
                        onTap: () {
                          setState(() {
                            if (isSelected) {
                              _selectedItemUids.remove(item.uid);
                            } else {
                              _selectedItemUids.add(item.uid);
                            }
                          });
                        },
                        child: Container(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(8),
                            border: isSelected
                                ? Border.all(
                                    color: Theme.of(
                                      context,
                                    ).colorScheme.primary,
                                    width: 3,
                                  )
                                : null,
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(
                              isSelected ? 5 : 8,
                            ),
                            child: Stack(
                              fit: StackFit.expand,
                              children: [
                                ServerImage(
                                  imagePath: item.imagePath,
                                  fit: BoxFit.cover,
                                ),
                                if (isSelected)
                                  Container(
                                    color: Theme.of(context).colorScheme.primary
                                        .withValues(alpha: 0.3),
                                    child: const Center(
                                      child: Icon(
                                        LucideIcons.checkCircle,
                                        color: Colors.white,
                                        size: 32,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Future<void> _save() async {
    final outfit = widget.outfit;
    outfit.name = _nameController.text.trim().isEmpty
        ? outfit.name
        : _nameController.text.trim();
    outfit.clothingItemUids = _selectedItemUids.toList();
    outfit.occasion = _selectedOccasion;
    outfit.season = _selectedSeason;
    outfit.notes = _notesController.text.trim().isEmpty
        ? null
        : _notesController.text.trim();

    await context.read<OutfitProvider>().updateOutfit(outfit);

    if (mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Kombin güncellendi ✓')));
      Navigator.pop(context);
    }
  }
}
