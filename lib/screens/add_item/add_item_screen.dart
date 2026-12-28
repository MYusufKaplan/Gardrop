import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../../constants/categories.dart';
import '../../models/clothing_item.dart';
import '../../providers/custom_tags_provider.dart';
import '../../providers/profile_provider.dart';
import '../../providers/wardrobe_provider.dart';
import '../../services/api_service.dart';
import '../../services/image_service.dart';
import '../../widgets/color_picker_chips.dart';
import '../../widgets/pattern_chips.dart';
import '../../widgets/server_image.dart';

class AddItemScreen extends StatefulWidget {
  final bool initialIsWishlist;
  final String? initialImagePath;
  final String? initialName;
  final String? initialCategory;
  final String? initialSubCategory;
  final String? initialFit;
  final String? initialFabric;
  final String? initialColorName;
  final String? initialColorHex;
  final List<ClothingColor>? initialColors;
  final List<String>? initialPatterns;
  final List<String>? initialSeasons;
  final List<String>? initialOccasions;
  final double? initialPrice;
  final String? initialNotes;

  const AddItemScreen({
    super.key,
    this.initialIsWishlist = false,
    this.initialImagePath,
    this.initialName,
    this.initialCategory,
    this.initialSubCategory,
    this.initialFit,
    this.initialFabric,
    this.initialColorName,
    this.initialColorHex,
    this.initialColors,
    this.initialPatterns,
    this.initialSeasons,
    this.initialOccasions,
    this.initialPrice,
    this.initialNotes,
  });

  @override
  State<AddItemScreen> createState() => _AddItemScreenState();
}

class _AddItemScreenState extends State<AddItemScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _brandController = TextEditingController();
  final _priceController = TextEditingController();
  final _notesController = TextEditingController();
  final _scrapeUrlController = TextEditingController();

  String? _imagePath;
  String? _originalImagePath;
  String _selectedCategory = Categories.all.first;
  String? _selectedSubCategory;
  String? _selectedFit;
  String? _selectedFabric;
  late bool _isWishlist;
  final List<ClothingColor> _selectedColors = [];
  final List<String> _selectedPatterns = [];
  final List<String> _selectedSeasons = [];
  final List<String> _selectedOccasions = [];
  DateTime? _purchaseDate;
  bool _isSaving = false;
  bool _isAiAnalyzing = false;
  bool _isTouchingUp = false;
  bool _isFetchingUrl = false;
  bool _imageFromUrl = false;

  bool get _isBusyWithAi => _isAiAnalyzing || _isTouchingUp || _isFetchingUrl;

  @override
  void initState() {
    super.initState();
    _isWishlist = widget.initialIsWishlist;
    if (widget.initialImagePath != null &&
        widget.initialImagePath!.isNotEmpty) {
      _imagePath = widget.initialImagePath;
      _originalImagePath = widget.initialImagePath;
    }
    if (widget.initialName != null && widget.initialName!.isNotEmpty) {
      _nameController.text = widget.initialName!;
    }
    if (widget.initialPrice != null && widget.initialPrice! > 0) {
      _priceController.text = widget.initialPrice!.toStringAsFixed(0);
    }
    if (widget.initialNotes != null && widget.initialNotes!.isNotEmpty) {
      _notesController.text = widget.initialNotes!;
    }
    if (widget.initialCategory != null &&
        Categories.all.contains(widget.initialCategory)) {
      _selectedCategory = widget.initialCategory!;
      final subs = Categories.subCategories[_selectedCategory];
      if (subs != null &&
          widget.initialSubCategory != null &&
          subs.contains(widget.initialSubCategory)) {
        _selectedSubCategory = widget.initialSubCategory;
      }
    }
    if (widget.initialFit != null && Fits.all.contains(widget.initialFit)) {
      _selectedFit = widget.initialFit;
    }
    if (widget.initialFabric != null &&
        Fabrics.all.contains(widget.initialFabric)) {
      _selectedFabric = widget.initialFabric;
    }
    if (widget.initialColors != null && widget.initialColors!.isNotEmpty) {
      _selectedColors.addAll(widget.initialColors!);
    } else if (widget.initialColorName != null &&
        widget.initialColorName!.isNotEmpty &&
        widget.initialColorHex != null &&
        widget.initialColorHex!.isNotEmpty) {
      _selectedColors.add(
        ClothingColor(
          name: widget.initialColorName!,
          hex: widget.initialColorHex!.replaceAll('#', ''),
        ),
      );
    }
    if (widget.initialPatterns != null && widget.initialPatterns!.isNotEmpty) {
      _selectedPatterns.addAll(
        widget.initialPatterns!.where((p) => p.trim().isNotEmpty),
      );
    }
    if (widget.initialSeasons != null && widget.initialSeasons!.isNotEmpty) {
      _selectedSeasons.addAll(
        widget.initialSeasons!.where(Seasons.all.contains),
      );
    }
    if (widget.initialOccasions != null &&
        widget.initialOccasions!.isNotEmpty) {
      _selectedOccasions.addAll(
        widget.initialOccasions!.where(Occasions.all.contains),
      );
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _brandController.dispose();
    _priceController.dispose();
    _notesController.dispose();
    _scrapeUrlController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Yeni Kıyafet Ekle')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            // Linkten otomatik çek (tüm parçalar için)
            Card(
              margin: EdgeInsets.zero,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Linkten Otomatik Çek',
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _scrapeUrlController,
                            keyboardType: TextInputType.url,
                            textInputAction: TextInputAction.go,
                            onSubmitted: _isBusyWithAi
                                ? null
                                : (_) => _runFetchFromLink(),
                            decoration: const InputDecoration(
                              hintText: 'https://... ürün linki yapıştır',
                              border: OutlineInputBorder(),
                              isDense: true,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        FilledButton.tonalIcon(
                          onPressed: _isBusyWithAi ? null : _runFetchFromLink,
                          icon: _isFetchingUrl
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(LucideIcons.link, size: 16),
                          label: Text(_isFetchingUrl ? 'Çekiliyor...' : 'Çek'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Fotoğraf seçimi
            _buildImagePicker(),
            if (_imagePath != null) ...[
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _isBusyWithAi ? null : _runTouchUp,
                      icon: _isTouchingUp
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(LucideIcons.wand2, size: 18),
                      label: Text(
                        _isTouchingUp
                            ? 'Oluşturuluyor...'
                            : 'Stüdyo Fotoğrafı',
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _isBusyWithAi ? null : _runAutoTag,
                      icon: _isAiAnalyzing
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(LucideIcons.sparkles, size: 18),
                      label: Text(
                        _isAiAnalyzing
                            ? 'Analiz ediliyor...'
                            : 'AI ile Doldur',
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                ],
              ),
              if (_originalImagePath != null &&
                  _originalImagePath != _imagePath)
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton.icon(
                    onPressed: _isBusyWithAi
                        ? null
                        : () => setState(() => _imagePath = _originalImagePath),
                    icon: const Icon(LucideIcons.undo2, size: 16),
                    label: const Text('Orijinale Dön'),
                  ),
                ),
            ],
            const SizedBox(height: 16),

            // Wishlist toggle
            Card(
              margin: EdgeInsets.zero,
              child: SwitchListTile(
                title: const Text('Wishlist (Almayı Düşünüyorum)'),
                subtitle: const Text(
                  'Gardıroba eklenmeden kombin uyumu ve değer karnesi hesapla',
                ),
                secondary: const Icon(LucideIcons.shoppingBag),
                value: _isWishlist,
                onChanged: (v) => setState(() => _isWishlist = v),
              ),
            ),
            const SizedBox(height: 16),

            // İsim
            TextFormField(
              controller: _nameController,
              decoration: const InputDecoration(
                labelText: 'Kıyafet Adı *',
                hintText: 'ör. Siyah Kazak',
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
                        border: OutlineInputBorder(),
                      ),
                      items: [
                        ...catItems.map(
                          (c) => DropdownMenuItem(value: c, child: Text(c)),
                        ),
                        const DropdownMenuItem(
                          value: '__add_new__',
                          child: Row(
                            children: [
                              Icon(LucideIcons.plus, size: 18),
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
                    if (effectiveSubs != null) ...[
                      DropdownButtonFormField<String>(
                        initialValue: _selectedSubCategory,
                        decoration: const InputDecoration(
                          labelText: 'Alt Kategori',
                          border: OutlineInputBorder(),
                        ),
                        items: [
                          const DropdownMenuItem(
                            value: null,
                            child: Text('Seçilmedi'),
                          ),
                          ...effectiveSubs.map(
                            (c) => DropdownMenuItem(value: c, child: Text(c)),
                          ),
                        ],
                        onChanged: (value) {
                          setState(() => _selectedSubCategory = value);
                        },
                      ),
                      const SizedBox(height: 16),
                    ],
                  ],
                );
              },
            ),

            // Renkler
            ColorPickerChips(
              selected: _selectedColors,
              onChanged: (colors) => setState(() {
                _selectedColors
                  ..clear()
                  ..addAll(colors);
              }),
              imagePath: _imagePath,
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

            // Kesim / Kalıp
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Kesim / Kalıp',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  children: Fits.all.map((fit) {
                    final isSelected = _selectedFit == fit;
                    return ChoiceChip(
                      label: Text(fit),
                      selected: isSelected,
                      onSelected: (selected) {
                        setState(() {
                          _selectedFit = selected ? fit : null;
                        });
                      },
                    );
                  }).toList(),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // Kumaş / Doku
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Kumaş / Doku',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  children: Fabrics.all.map((fabric) {
                    final isSelected = _selectedFabric == fabric;
                    return ChoiceChip(
                      label: Text(fabric),
                      selected: isSelected,
                      onSelected: (selected) {
                        setState(() {
                          _selectedFabric = selected ? fabric : null;
                        });
                      },
                    );
                  }).toList(),
                ),
              ],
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
              decoration: InputDecoration(
                labelText: 'Fiyat (₺)',
                border: const OutlineInputBorder(),
                prefixText: '₺ ',
                helperText: _isWishlist
                    ? 'Değer karnesi hesabı için fiyat girmen önerilir'
                    : null,
              ),
              keyboardType: TextInputType.number,
            ),
            const SizedBox(height: 16),

            // Satın alma tarihi
            if (!_isWishlist) ...[
              ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(LucideIcons.calendar),
              title: Text(
                _purchaseDate != null
                    ? '${_purchaseDate!.day}/${_purchaseDate!.month}/${_purchaseDate!.year}'
                    : 'Satın Alma Tarihi',
              ),
              subtitle: _purchaseDate != null
                  ? const Text('Tarihi değiştirmek için dokun')
                  : const Text('Opsiyonel'),
              trailing: _purchaseDate != null
                  ? IconButton(
                      icon: const Icon(LucideIcons.x),
                      onPressed: () => setState(() => _purchaseDate = null),
                    )
                  : null,
              onTap: () async {
                final date = await showDatePicker(
                  context: context,
                  initialDate: _purchaseDate ?? DateTime.now(),
                  firstDate: DateTime(2000),
                  lastDate: DateTime.now(),
                  locale: const Locale('tr'),
                );
                if (date != null) setState(() => _purchaseDate = date);
              },
              ),
              const SizedBox(height: 16),
            ],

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
    if (_imagePath != null) {
      return GestureDetector(
        onTap: _pickImage,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: AspectRatio(
            aspectRatio: 1,
            child: Stack(
              fit: StackFit.expand,
              children: [
                ServerImage(imagePath: _imagePath!, fit: BoxFit.cover),
                Positioned(
                  bottom: 8,
                  right: 8,
                  child: CircleAvatar(
                    backgroundColor: Colors.black54,
                    child: IconButton(
                      icon: const Icon(LucideIcons.pencil, color: Colors.white),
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

    return GestureDetector(
      onTap: _pickImage,
      child: Container(
        height: 200,
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: Theme.of(context).colorScheme.outline,
            style: BorderStyle.solid,
          ),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              LucideIcons.camera,
              size: 48,
              color: Theme.of(context).colorScheme.outline,
            ),
            const SizedBox(height: 8),
            Text(
              'Fotoğraf Ekle',
              style: TextStyle(color: Theme.of(context).colorScheme.outline),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _pickImage() async {
    final path = await ImageService.pickImageWithSource(context);

    if (path != null && mounted) {
      setState(() {
        _imagePath = path;
        _originalImagePath = path;
        _imageFromUrl = false;
      });
      await _promptPostUploadAiActions();
    }
  }

  Future<void> _promptPostUploadAiActions() async {
    final choice = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('AI ile Hazırlansın mı?'),
        content: const Text(
          'Fotoğraf yüklendi! Stüdyo fotoğrafına dönüştürüp Marka, Fiyat ve Tarih dışındaki tüm alanları AI ile doldurayım mı?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, 'none'),
            child: const Text('Şimdi Değil'),
          ),
          OutlinedButton(
            onPressed: () => Navigator.pop(ctx, 'tag'),
            child: const Text('Sadece Alanları Doldur'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, 'both'),
            child: const Text('Stüdyo + Doldur ✨'),
          ),
        ],
      ),
    );

    if (!mounted) return;
    if (choice == 'tag') {
      await _runAutoTag();
    } else if (choice == 'both') {
      await _runTouchUp();
      if (mounted) {
        await _runAutoTag(useCurrentImage: true);
      }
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
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Stüdyo fotoğrafı hazır ✓')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Stüdyo fotoğrafı hatası: $e')),
      );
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
    if (_imagePath == null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Lütfen bir fotoğraf ekle')));
      return;
    }

    if (!_formKey.currentState!.validate()) return;

    setState(() => _isSaving = true);

    try {
      final provider = context.read<WardrobeProvider>();
      double? price;
      if (_priceController.text.isNotEmpty) {
        price = double.tryParse(_priceController.text.replaceAll(',', '.'));
      }

      await provider.addItem(
        name: _nameController.text.trim(),
        imagePath: _imagePath!,
        category: _selectedCategory,
        subCategory: _selectedSubCategory,
        fit: _selectedFit,
        fabric: _selectedFabric,
        colors: _selectedColors,
        patterns: _selectedPatterns,
        seasons: _selectedSeasons,
        occasions: _selectedOccasions,
        brand: _brandController.text.trim().isEmpty
            ? null
            : _brandController.text.trim(),
        price: price,
        purchaseDate: _isWishlist ? null : _purchaseDate,
        notes: _notesController.text.trim().isEmpty
            ? null
            : _notesController.text.trim(),
        isWishlist: _isWishlist,
      );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              _isWishlist ? 'Wishlist\'e eklendi ✓' : 'Kıyafet eklendi ✓',
            ),
          ),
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

  Future<void> _runAutoTag({bool useCurrentImage = false}) async {
    final src = useCurrentImage
        ? (_imagePath ?? _originalImagePath)
        : (_originalImagePath ?? _imagePath);
    if (src == null) return;
    setState(() => _isAiAnalyzing = true);
    try {
      final data = await ApiService.autoTagImage(src);
      if (!mounted) return;
      _applyAiFields(data, includeBrandAndPrice: false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('AI alanları doldurdu ✓')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('AI analiz hatası: $e')),
      );
    } finally {
      if (mounted) setState(() => _isAiAnalyzing = false);
    }
  }

  Future<void> _runFetchFromLink() async {
    final url = _scrapeUrlController.text.trim();
    if (url.isEmpty && _imagePath == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Lütfen bir ürün linki gir')),
      );
      return;
    }
    final existingImage =
        (_imagePath != null && (!_imageFromUrl || url.isEmpty))
        ? _imagePath
        : null;
    setState(() => _isFetchingUrl = true);
    try {
      final data = await ApiService.scrapeWishlist(
        url: url,
        imagePath: existingImage,
      );
      if (!mounted) return;
      _applyAiFields(
        data,
        fromUrlFetch: url.isNotEmpty && existingImage == null,
      );
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            url.isNotEmpty && _imagePath == null
                ? 'Bilgiler çekildi — fotoğrafı manuel ekleyebilirsin'
                : 'Ürün bilgileri çekildi ✓',
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Ürün çekme hatası: $e')),
      );
    } finally {
      if (mounted) setState(() => _isFetchingUrl = false);
    }
  }

  void _applyAiFields(
    Map<String, dynamic> data, {
    bool includeBrandAndPrice = true,
    bool fromUrlFetch = false,
  }) {
    setState(() {
      final img = data['imagePath'] as String?;
      if (img != null && img.isNotEmpty) {
        if (_imagePath != img) {
          _imagePath = img;
          _originalImagePath = img;
        } else {
          _originalImagePath ??= img;
        }
        if (fromUrlFetch) {
          _imageFromUrl = true;
        }
      } else if (fromUrlFetch && _imageFromUrl) {
        _imagePath = null;
        _originalImagePath = null;
        _imageFromUrl = false;
      }
      final name = data['name'] as String?;
      if (name != null && name.trim().isNotEmpty) {
        _nameController.text = name.trim();
      }
      if (includeBrandAndPrice) {
        final brand = data['brand'] as String?;
        if (brand != null && brand.trim().isNotEmpty) {
          _brandController.text = brand.trim();
        }
        final price = data['price'];
        if (price is num && price > 0) {
          _priceController.text = price.toStringAsFixed(0);
        }
      }
      final notes = data['notes'] as String?;
      if (notes != null && notes.trim().isNotEmpty && _notesController.text.isEmpty) {
        _notesController.text = notes.trim();
      }

      final isMen = context.read<ProfileProvider>().isMen;
      final allCats = context.read<CustomTagsProvider>().allCategories;
      final cat = data['category'] as String?;
      if (cat != null && allCats.contains(cat)) {
        _selectedCategory = cat;
        final subs = Categories.subCategoriesFor(cat, isMen: isMen);
        final sub = data['subCategory'] as String?;
        _selectedSubCategory =
            (subs != null && sub != null && subs.contains(sub)) ? sub : null;
      }

      final fit = data['fit'] as String?;
      if (fit != null && Fits.all.contains(fit)) {
        _selectedFit = fit;
      }
      final fabric = data['fabric'] as String?;
      if (fabric != null && Fabrics.all.contains(fabric)) {
        _selectedFabric = fabric;
      }

      final colors = data['colors'] as List<dynamic>?;
      if (colors != null && colors.isNotEmpty) {
        _selectedColors.clear();
        for (final c in colors) {
          if (c is Map<String, dynamic>) {
            final cname = (c['name'] as String? ?? '').trim();
            final chex = (c['hex'] as String? ?? '808080')
                .replaceAll('#', '')
                .toUpperCase();
            final cpct = (c['percentage'] as num?)?.toInt();
            final crole = (c['role'] as String?)?.trim();
            if (cname.isNotEmpty) {
              _selectedColors.add(
                ClothingColor(
                  name: cname,
                  hex: chex,
                  percentage: cpct,
                  role: (crole != null && crole.isNotEmpty) ? crole : null,
                ),
              );
            }
          }
        }
      }

      final patterns = data['patterns'] as List<dynamic>?;
      if (patterns != null) {
        _selectedPatterns
          ..clear()
          ..addAll(patterns.map((e) => e.toString()).where((p) => p.isNotEmpty));
      }

      final seasons = data['seasons'] as List<dynamic>?;
      if (seasons != null) {
        _selectedSeasons
          ..clear()
          ..addAll(
            seasons.map((e) => e.toString()).where(Seasons.all.contains),
          );
      }

      final occasions = data['occasions'] as List<dynamic>?;
      if (occasions != null) {
        _selectedOccasions
          ..clear()
          ..addAll(
            occasions.map((e) => e.toString()).where(Occasions.all.contains),
          );
      }
    });
  }
}
