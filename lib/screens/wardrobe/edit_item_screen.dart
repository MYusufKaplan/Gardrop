import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../../constants/categories.dart';
import '../../design_system/gardrop_components.dart';
import '../../models/clothing_item.dart';
import '../../providers/billing_provider.dart';
import '../../providers/custom_tags_provider.dart';
import '../../providers/profile_provider.dart';
import '../../providers/wardrobe_provider.dart';
import '../../services/api_service.dart';
import '../../services/image_service.dart';
import '../../widgets/before_after_slider.dart';
import '../../widgets/billing/billing_prompt_helper.dart';
import '../../widgets/billing/credit_badge.dart';
import '../../widgets/color_picker_chips.dart';
import '../../widgets/pattern_chips.dart';
import '../../widgets/server_image.dart';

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

  late String? _imagePath;
  String? _originalImagePath;
  late String _selectedCategory;
  late String? _selectedSubCategory;
  late String? _selectedFit;
  late String? _selectedFabric;
  late bool _isWishlist;
  late List<ClothingColor> _selectedColors;
  late List<String> _selectedPatterns;
  late List<String> _selectedSeasons;
  late List<String> _selectedOccasions;
  bool _isSaving = false;
  bool _imageChanged = false;
  bool _isTouchingUp = false;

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
    _imagePath = item.imagePath;
    _selectedCategory = item.category;
    _selectedSubCategory = item.subCategory;
    _selectedFit = item.fit;
    _selectedFabric = item.fabric;
    _isWishlist = item.isWishlist;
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
    final cs = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Parçayı Düzenle')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
          children: [
            GardropPillSegment<bool>(
              padding: const EdgeInsets.only(bottom: 12),
              selected: _isWishlist,
              onChanged: (v) => setState(() => _isWishlist = v),
              segments: const [
                (value: false, label: 'Dolabımda', icon: LucideIcons.shirt),
                (value: true, label: 'Wishlist', icon: LucideIcons.shoppingBag),
              ],
            ),

            // Photo stage
            Builder(
              builder: (context) {
                final hasComparison =
                    _imagePath != null &&
                    _originalImagePath != null &&
                    _originalImagePath != _imagePath;

                final stage = hasComparison
                    ? GardropStudioWell(
                        padding: EdgeInsets.zero,
                        border: Border.all(color: cs.outlineVariant),
                        child: BeforeAfterRevealSlider(
                          before: Padding(
                            padding: const EdgeInsets.all(12),
                            child: ServerImage(
                              imagePath: _originalImagePath!,
                              fit: BoxFit.contain,
                            ),
                          ),
                          after: Padding(
                            padding: const EdgeInsets.all(12),
                            child: ServerImage(
                              imagePath: _imagePath!,
                              fit: BoxFit.contain,
                            ),
                          ),
                        ),
                      )
                    : GestureDetector(
                        onTap: _pickImage,
                        child: GardropStudioWell(
                          padding: const EdgeInsets.all(12),
                          border: Border.all(color: cs.outlineVariant),
                          child: _imagePath != null
                              ? ServerImage(
                                  imagePath: _imagePath!,
                                  fit: BoxFit.contain,
                                )
                              : const Center(
                                  child: Icon(LucideIcons.imageOff, size: 48),
                                ),
                        ),
                      );

                return SizedBox(
                  height: 290,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      stage,
                      Positioned(
                        bottom: 10,
                        right: 10,
                        child: GardropFrostedIconButton(
                          icon: LucideIcons.camera,
                          tooltip: 'Fotoğrafı Değiştir',
                          onPressed: _pickImage,
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),

            if (_imagePath != null) ...[
              const SizedBox(height: 10),
              GardropSectionCard(
                color: cs.secondaryContainer.withValues(alpha: 0.30),
                borderColor: cs.secondary.withValues(alpha: 0.25),
                padding: const EdgeInsets.all(10),
                child: Row(
                  children: [
                    Expanded(
                      child: FilledButton.tonalIcon(
                        style: FilledButton.styleFrom(
                          backgroundColor: cs.secondaryContainer.withValues(
                            alpha: 0.65,
                          ),
                          foregroundColor: cs.onSecondaryContainer,
                        ),
                        onPressed: _isTouchingUp ? null : _runTouchUp,
                        icon: _isTouchingUp
                            ? SizedBox(
                                width: 15,
                                height: 15,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: cs.secondary,
                                ),
                              )
                            : Icon(
                                LucideIcons.wand2,
                                size: 16,
                                color: cs.secondary,
                              ),
                        label: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              _isTouchingUp
                                  ? 'Oluşturuluyor...'
                                  : 'Stüdyo Fotoğrafı Yap',
                            ),
                            if (!_isTouchingUp &&
                                !(BillingProvider.maybeOf(
                                      context,
                                    )?.isUnlimited ??
                                    false)) ...[
                              const SizedBox(width: 8),
                              const CreditCostPill(credits: 1),
                            ],
                          ],
                        ),
                      ),
                    ),
                    if (_originalImagePath != null &&
                        _originalImagePath != _imagePath) ...[
                      const SizedBox(width: 8),
                      OutlinedButton.icon(
                        onPressed: _isTouchingUp
                            ? null
                            : () => setState(() {
                                _imagePath = _originalImagePath;
                                _imageChanged =
                                    _originalImagePath != widget.item.imagePath;
                              }),
                        icon: const Icon(LucideIcons.undo2, size: 15),
                        label: const Text('Orijinal'),
                      ),
                    ],
                  ],
                ),
              ),
            ],

            const SizedBox(height: 14),

            // Essential Info
            GardropSectionCard(
              title: 'Temel Bilgiler',
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextFormField(
                    controller: _nameController,
                    decoration: const InputDecoration(
                      labelText: 'Kıyafet Adı *',
                    ),
                    validator: (value) {
                      if (value == null || value.trim().isEmpty) {
                        return 'Lütfen bir isim gir';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 12),
                  Builder(
                    builder: (context) {
                      final isMen = context.watch<ProfileProvider>().isMen;
                      final catItems = context
                          .watch<CustomTagsProvider>()
                          .allCategories
                          .where(
                            (c) =>
                                !isMen ||
                                !Categories.womenOnlyCategories.contains(c) ||
                                c == _selectedCategory,
                          )
                          .toList();
                      if (!catItems.contains(_selectedCategory)) {
                        catItems.insert(0, _selectedCategory);
                      }
                      final subItems = Categories.subCategoriesFor(
                        _selectedCategory,
                        isMen: isMen,
                      );
                      final effectiveSubs = subItems == null
                          ? null
                          : List<String>.from(subItems);
                      if (effectiveSubs != null &&
                          _selectedSubCategory != null &&
                          !effectiveSubs.contains(_selectedSubCategory)) {
                        effectiveSubs.insert(0, _selectedSubCategory!);
                      }

                      return Column(
                        children: [
                          DropdownButtonFormField<String>(
                            initialValue: _selectedCategory,
                            decoration: const InputDecoration(
                              labelText: 'Kategori *',
                            ),
                            items: [
                              ...catItems.map(
                                (c) =>
                                    DropdownMenuItem(value: c, child: Text(c)),
                              ),
                              const DropdownMenuItem(
                                value: '__add_new__',
                                child: Row(
                                  children: [
                                    Icon(LucideIcons.plus, size: 16),
                                    SizedBox(width: 8),
                                    Text('Yeni Kategori Ekle'),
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
                          if (effectiveSubs != null) ...[
                            const SizedBox(height: 12),
                            DropdownButtonFormField<String>(
                              initialValue: _selectedSubCategory,
                              decoration: const InputDecoration(
                                labelText: 'Alt Kategori',
                              ),
                              items: [
                                const DropdownMenuItem(
                                  value: null,
                                  child: Text('Seçilmedi'),
                                ),
                                ...effectiveSubs.map(
                                  (c) => DropdownMenuItem(
                                    value: c,
                                    child: Text(c),
                                  ),
                                ),
                              ],
                              onChanged: (value) {
                                setState(() => _selectedSubCategory = value);
                              },
                            ),
                          ],
                        ],
                      );
                    },
                  ),
                  const SizedBox(height: 14),
                  ColorPickerChips(
                    selected: _selectedColors,
                    onChanged: (colors) => setState(() {
                      _selectedColors
                        ..clear()
                        ..addAll(colors);
                    }),
                    imagePath: _imagePath,
                  ),
                ],
              ),
            ),

            const SizedBox(height: 12),

            GardropSectionCard(
              title: 'Detaylar',
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  PatternChips(
                    selected: _selectedPatterns,
                    onChanged: (patterns) => setState(() {
                      _selectedPatterns
                        ..clear()
                        ..addAll(patterns);
                    }),
                  ),
                  const SizedBox(height: 14),
                  _buildSingleChoiceSection(
                    title: 'Kesim / Kalıp',
                    options: Fits.all,
                    selected: _selectedFit,
                    onSelected: (v) => setState(() => _selectedFit = v),
                  ),
                  const SizedBox(height: 14),
                  _buildSingleChoiceSection(
                    title: 'Kumaş / Doku',
                    options: Fabrics.all,
                    selected: _selectedFabric,
                    onSelected: (v) => setState(() => _selectedFabric = v),
                  ),
                  const SizedBox(height: 14),
                  _buildChipSection(
                    title: 'Mevsim',
                    options: Seasons.all,
                    selected: _selectedSeasons,
                  ),
                  const SizedBox(height: 14),
                  _buildChipSection(
                    title: 'Kullanım',
                    options: Occasions.all,
                    selected: _selectedOccasions,
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: _brandController,
                    decoration: const InputDecoration(labelText: 'Marka'),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _priceController,
                    decoration: const InputDecoration(
                      labelText: 'Fiyat (₺)',
                      prefixText: '₺ ',
                    ),
                    keyboardType: TextInputType.number,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _notesController,
                    decoration: const InputDecoration(
                      labelText: 'Notlar',
                      hintText: 'Bakım notları, nereden alındığı vb.',
                    ),
                    maxLines: 3,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: GardropBottomActionBar(
        primary: FilledButton.icon(
          onPressed: _isSaving ? null : _saveItem,
          icon: _isSaving
              ? const SizedBox(
                  height: 16,
                  width: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(LucideIcons.check, size: 17),
          label: const Text('Değişiklikleri Kaydet'),
        ),
      ),
    );
  }

  Widget _buildSingleChoiceSection({
    required String title,
    required List<String> options,
    required String? selected,
    required ValueChanged<String?> onSelected,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: Theme.of(context).textTheme.titleSmall),
        const SizedBox(height: 8),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: options.map((opt) {
            final isSelected = selected == opt;
            return ChoiceChip(
              label: Text(opt),
              showCheckmark: false,
              selected: isSelected,
              onSelected: (v) => onSelected(v ? opt : null),
            );
          }).toList(),
        ),
      ],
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
          spacing: 6,
          runSpacing: 6,
          children: options.map((option) {
            final isSelected = selected.contains(option);
            return FilterChip(
              label: Text(option),
              showCheckmark: false,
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

  Future<void> _pickImage() async {
    final path = await ImageService.pickImageWithSource(context);
    if (path != null && mounted) {
      HapticFeedback.lightImpact();
      setState(() {
        _imagePath = path;
        _originalImagePath = path;
        _imageChanged = true;
      });
    }
  }

  Future<void> _runTouchUp() async {
    final src = _originalImagePath ?? _imagePath;
    if (src == null) return;
    setState(() => _isTouchingUp = true);
    try {
      final newPath = await ApiService.touchUpImage(src);
      if (!mounted) return;
      setState(() {
        _originalImagePath ??= src;
        _imagePath = newPath;
        _imageChanged = true;
      });
      BillingProvider.maybeOf(context, listen: false)?.load();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Stüdyo fotoğrafı hazır')),
      );
    } catch (e) {
      if (!mounted) return;
      if (!handleBillingException(context, e)) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Stüdyo fotoğrafı hatası: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _isTouchingUp = false);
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
    WidgetsBinding.instance.addPostFrameCallback((_) => controller.dispose());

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
      if (_imageChanged && _imagePath != null) {
        await ImageService.deleteImage(item.imagePath);
        item.imagePath = _imagePath!;
      }

      item.name = _nameController.text.trim();
      item.category = _selectedCategory;
      item.subCategory = _selectedSubCategory;
      item.fit = _selectedFit;
      item.fabric = _selectedFabric;
      item.isWishlist = _isWishlist;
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
        HapticFeedback.mediumImpact();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Kıyafet güncellendi')),
        );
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
