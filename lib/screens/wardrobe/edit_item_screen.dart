import 'dart:io';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../constants/categories.dart';
import '../../models/clothing_item.dart';
import '../../providers/custom_tags_provider.dart';
import '../../providers/wardrobe_provider.dart';
import '../../services/image_service.dart';
import '../../widgets/color_picker_chips.dart';
import '../../widgets/pattern_chips.dart';

class EditItemScreen extends StatefulWidget {
  final ClothingItem item;

  const EditItemScreen({super.key, required this.item});

  @override
  State<EditItemScreen> createState() => _EditItemScreenState();
}

class _EditItemScreenState extends State<EditItemScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _brandController;
  late final TextEditingController _priceController;
  late final TextEditingController _notesController;

  late File? _imageFile;
  late String _selectedCategory;
  late String? _selectedSubCategory;
  late List<ClothingColor> _selectedColors;
  late List<String> _selectedPatterns;
  late List<String> _selectedSeasons;
  late List<String> _selectedOccasions;
  bool _isSaving = false;
  bool _imageChanged = false;

  @override
  void initState() {
    super.initState();
    final item = widget.item;
    _nameController = TextEditingController(text: item.name);
    _brandController = TextEditingController(text: item.brand ?? '');
    _priceController = TextEditingController(
      text: item.price != null ? item.price!.toStringAsFixed(2) : '',
    );
    _notesController = TextEditingController(text: item.notes ?? '');
    _imageFile = File(item.imagePath);
    _selectedCategory = item.category;
    _selectedSubCategory = item.subCategory;
    _selectedColors = List.from(item.colors);
    _selectedPatterns = List.from(item.patterns);
    _selectedSeasons = List.from(item.seasons);
    _selectedOccasions = List.from(item.occasions);
  }

  @override
  void dispose() {
    _nameController.dispose();
    _brandController.dispose();
    _priceController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Kıyafeti Düzenle'),
        actions: [
          TextButton(
            onPressed: _isSaving ? null : _saveItem,
            child: const Text('Kaydet'),
          ),
        ],
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            // Fotoğraf
            _buildImagePicker(),
            const SizedBox(height: 20),

            // İsim
            TextFormField(
              controller: _nameController,
              decoration: const InputDecoration(
                labelText: 'Kıyafet Adı *',
                border: OutlineInputBorder(),
              ),
              validator: (value) {
                if (value == null || value.trim().isEmpty) {
                  return 'Lütfen bir isim gir';
                }
                return null;
              },
            ),
            const SizedBox(height: 16),

            // Kategori
            DropdownButtonFormField<String>(
              initialValue: _selectedCategory,
              decoration: const InputDecoration(
                labelText: 'Kategori *',
                border: OutlineInputBorder(),
              ),
              items: [
                ...context.read<CustomTagsProvider>().allCategories.map(
                  (c) => DropdownMenuItem(value: c, child: Text(c)),
                ),
                const DropdownMenuItem(
                  value: '__add_new__',
                  child: Row(
                    children: [
                      Icon(Icons.add, size: 18),
                      SizedBox(width: 8),
                      Text('Ekle'),
                    ],
                  ),
                ),
              ],
              onChanged: (value) {
                if (value == '__add_new__') {
                  _showAddCategoryDialog();
                  return;
                }
                setState(() {
                  _selectedCategory = value!;
                  _selectedSubCategory = null;
                });
              },
            ),
            const SizedBox(height: 16),

            // Alt kategori
            if (Categories.subCategories.containsKey(_selectedCategory)) ...[
              DropdownButtonFormField<String>(
                initialValue: _selectedSubCategory,
                decoration: const InputDecoration(
                  labelText: 'Alt Kategori',
                  border: OutlineInputBorder(),
                ),
                items: [
                  const DropdownMenuItem(value: null, child: Text('Seçilmedi')),
                  ...Categories.subCategories[_selectedCategory]!.map(
                    (c) => DropdownMenuItem(value: c, child: Text(c)),
                  ),
                ],
                onChanged: (value) {
                  setState(() => _selectedSubCategory = value);
                },
              ),
              const SizedBox(height: 16),
            ],

            // Renkler
            ColorPickerChips(
              selected: _selectedColors,
              onChanged: (colors) => setState(() {
                _selectedColors
                  ..clear()
                  ..addAll(colors);
              }),
              imagePath: _imageFile?.path,
            ),
            const SizedBox(height: 16),

            // Desen
            PatternChips(
              selected: _selectedPatterns,
              onChanged: (patterns) => setState(() {
                _selectedPatterns
                  ..clear()
                  ..addAll(patterns);
              }),
            ),
            const SizedBox(height: 16),

            // Mevsim
            _buildChipSection(
              title: 'Mevsim',
              options: Seasons.all,
              selected: _selectedSeasons,
            ),
            const SizedBox(height: 16),

            // Kullanım
            _buildChipSection(
              title: 'Kullanım',
              options: Occasions.all,
              selected: _selectedOccasions,
            ),
            const SizedBox(height: 16),

            // Marka
            TextFormField(
              controller: _brandController,
              decoration: const InputDecoration(
                labelText: 'Marka',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 16),

            // Fiyat
            TextFormField(
              controller: _priceController,
              decoration: const InputDecoration(
                labelText: 'Fiyat (₺)',
                border: OutlineInputBorder(),
                prefixText: '₺ ',
              ),
              keyboardType: TextInputType.number,
            ),
            const SizedBox(height: 16),

            // Notlar
            TextFormField(
              controller: _notesController,
              decoration: const InputDecoration(
                labelText: 'Notlar',
                hintText: 'Bakım talimatları, nereden alındığı vb.',
                border: OutlineInputBorder(),
              ),
              maxLines: 3,
            ),
            const SizedBox(height: 24),

            // Kaydet butonu
            SizedBox(
              height: 50,
              child: FilledButton(
                onPressed: _isSaving ? null : _saveItem,
                child: _isSaving
                    ? const SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text('Kaydet', style: TextStyle(fontSize: 16)),
              ),
            ),
            const SizedBox(height: 32),
          ],
        ),
      ),
    );
  }

  Widget _buildChipSection({
    required String title,
    required List<String> options,
    required List<String> selected,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: Theme.of(context).textTheme.titleSmall),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: options.map((option) {
            final isSelected = selected.contains(option);
            return FilterChip(
              label: Text(option),
              selected: isSelected,
              onSelected: (value) {
                setState(() {
                  if (value) {
                    selected.add(option);
                  } else {
                    selected.remove(option);
                  }
                });
              },
            );
          }).toList(),
        ),
      ],
    );
  }

  Widget _buildImagePicker() {
    return GestureDetector(
      onTap: _pickImage,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: AspectRatio(
          aspectRatio: 1,
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (_imageFile != null)
                Image.file(_imageFile!, fit: BoxFit.cover)
              else
                Container(
                  color: Theme.of(context).colorScheme.surfaceContainerHighest,
                  child: const Icon(Icons.broken_image, size: 60),
                ),
              Positioned(
                bottom: 8,
                right: 8,
                child: CircleAvatar(
                  backgroundColor: Colors.black54,
                  child: IconButton(
                    icon: const Icon(Icons.edit, color: Colors.white),
                    onPressed: _pickImage,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _pickImage() async {
    final source = await showModalBottomSheet<_ImageSourceChoice>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.camera_alt),
              title: const Text('Kamera'),
              onTap: () => Navigator.pop(ctx, _ImageSourceChoice.camera),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library),
              title: const Text('Galeri'),
              onTap: () => Navigator.pop(ctx, _ImageSourceChoice.gallery),
            ),
          ],
        ),
      ),
    );

    if (source == null || !mounted) return;

    File? file;
    if (source == _ImageSourceChoice.camera) {
      file = await ImageService.pickFromCamera();
    } else {
      file = await ImageService.pickFromGallery();
    }

    if (file != null && mounted) {
      final cropped = await ImageService.cropImage(file);
      if (!mounted) return;
      setState(() {
        _imageFile = cropped ?? file;
        _imageChanged = true;
      });
    }
  }

  Future<void> _showAddCategoryDialog() async {
    final controller = TextEditingController();
    final result = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Yeni Kategori Ekle'),
        content: TextField(
          controller: controller,
          decoration: const InputDecoration(
            labelText: 'Kategori Adı',
            hintText: 'ör. Plaj Giyim',
            border: OutlineInputBorder(),
          ),
          autofocus: true,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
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

    if (result != null && result.isNotEmpty) {
      if (!mounted) return;
      final provider = context.read<CustomTagsProvider>();
      await provider.addCategory(result);
      setState(() {
        _selectedCategory = result;
        _selectedSubCategory = null;
      });
    }
  }

  Future<void> _saveItem() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isSaving = true);

    try {
      final provider = context.read<WardrobeProvider>();
      double? price;
      if (_priceController.text.isNotEmpty) {
        price = double.tryParse(_priceController.text.replaceAll(',', '.'));
      }

      final item = widget.item;

      // Fotoğraf değiştiyse eski fotoğrafı sil
      if (_imageChanged && _imageFile != null) {
        await ImageService.deleteImage(item.imagePath);
        item.imagePath = _imageFile!.path;
      }

      item.name = _nameController.text.trim();
      item.category = _selectedCategory;
      item.subCategory = _selectedSubCategory;
      item.colors = _selectedColors;
      item.patterns = _selectedPatterns;
      item.seasons = _selectedSeasons;
      item.occasions = _selectedOccasions;
      item.brand = _brandController.text.trim().isEmpty
          ? null
          : _brandController.text.trim();
      item.price = price;
      item.notes = _notesController.text.trim().isEmpty
          ? null
          : _notesController.text.trim();

      await provider.updateItem(item);

      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Kıyafet güncellendi ✓')));
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Hata: $e')));
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }
}

enum _ImageSourceChoice { camera, gallery }
