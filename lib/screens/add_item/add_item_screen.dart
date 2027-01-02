import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../../constants/categories.dart';
import '../../design_system/gardrop_components.dart';
import '../../l10n/l10n_helper.dart';
import '../../models/clothing_item.dart';
import '../../providers/billing_provider.dart';
import '../../providers/custom_tags_provider.dart';
import '../../providers/profile_provider.dart';
import '../../providers/wardrobe_provider.dart';
import '../../services/analytics_service.dart';
import '../../services/api_service.dart';
import '../../services/image_service.dart';
import '../../widgets/before_after_slider.dart';
import '../../widgets/billing/billing_prompt_helper.dart';
import '../../widgets/billing/credit_badge.dart';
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

  int get _filledExtraDetailsCount {
    var count = 0;
    if (_selectedPatterns.isNotEmpty) count++;
    if (_selectedFit != null) count++;
    if (_selectedFabric != null) count++;
    if (_selectedSeasons.isNotEmpty) count++;
    if (_selectedOccasions.isNotEmpty) count++;
    if (_brandController.text.trim().isNotEmpty) count++;
    if (_priceController.text.trim().isNotEmpty) count++;
    if (!_isWishlist && _purchaseDate != null) count++;
    if (_notesController.text.trim().isNotEmpty) count++;
    return count;
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final aiBusy = _isAiAnalyzing || _isTouchingUp || _isFetchingUrl;
    final extraCount = _filledExtraDetailsCount;

    return Scaffold(
      appBar: AppBar(title: Text(context.l10n.addItemTitle)),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
          children: [
            GardropPillSegment<bool>(
              padding: const EdgeInsets.only(bottom: 12),
              selected: _isWishlist,
              onChanged: (v) => setState(() => _isWishlist = v),
              segments: [
                (
                  value: false,
                  label: context.l10n.addItemToCloset,
                  icon: LucideIcons.shirt,
                ),
                (
                  value: true,
                  label: context.l10n.wardrobeWishlist,
                  icon: LucideIcons.shoppingBag,
                ),
              ],
            ),

            GardropSectionCard(
              margin: const EdgeInsets.only(bottom: 12),
              title: context.l10n.addItemLinkTitle,
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _scrapeUrlController,
                      keyboardType: TextInputType.url,
                      textInputAction: TextInputAction.go,
                      onSubmitted: aiBusy ? null : (_) => _runFetchFromLink(),
                      decoration: InputDecoration(
                        hintText: context.l10n.addItemLinkHint,
                        isDense: true,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton.tonalIcon(
                    onPressed: aiBusy ? null : _runFetchFromLink,
                    icon: _isFetchingUrl
                        ? const SizedBox(
                            width: 15,
                            height: 15,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(LucideIcons.link, size: 15),
                    label: Text(
                      _isFetchingUrl
                          ? context.l10n.addItemFetching
                          : context.l10n.addItemFetch,
                    ),
                  ),
                ],
              ),
            ),

            // Studio Well Photo Stage
            _buildImagePicker(context),

            // Inline Terracotta AI Magic Bar (no blocking modal dialog)
            if (_imagePath != null) ...[
              const SizedBox(height: 10),
              GardropSectionCard(
                color: cs.secondaryContainer.withValues(alpha: 0.32),
                borderColor: cs.secondary.withValues(alpha: 0.28),
                padding: const EdgeInsets.all(10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: cs.secondary,
                        foregroundColor: cs.onSecondary,
                      ),
                      onPressed: aiBusy ? null : _runStudioAndTag,
                      icon: aiBusy
                          ? SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: cs.onSecondary,
                              ),
                            )
                          : const Icon(LucideIcons.sparkles, size: 17),
                      label: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            _isFetchingUrl
                                ? context.l10n.addItemFetching
                                : _isTouchingUp
                                ? context.l10n.addItemStudioPreparing
                                : _isAiAnalyzing
                                ? context.l10n.addItemFilling
                                : context.l10n.addItemStudioAndAi,
                          ),
                          if (!aiBusy &&
                              !(BillingProvider.maybeOf(context)?.isUnlimited ??
                                  false)) ...[
                            const SizedBox(width: 8),
                            const CreditCostPill(credits: 1, inverted: true),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        ActionChip(
                          avatar: Icon(
                            LucideIcons.sparkles,
                            size: 13,
                            color: cs.secondary,
                          ),
                          label: Text(context.l10n.addItemFillOnly),
                          visualDensity: VisualDensity.compact,
                          onPressed: aiBusy ? null : () => _runAutoTag(),
                        ),
                        ActionChip(
                          avatar: const Icon(LucideIcons.wand2, size: 13),
                          label: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(context.l10n.addItemStudioOnly),
                              if (!(BillingProvider.maybeOf(
                                    context,
                                  )?.isUnlimited ??
                                  false)) ...[
                                const SizedBox(width: 6),
                                const CreditCostPill(credits: 1),
                              ],
                            ],
                          ),
                          visualDensity: VisualDensity.compact,
                          onPressed: aiBusy ? null : _runTouchUp,
                        ),
                        if (_originalImagePath != null &&
                            _originalImagePath != _imagePath)
                          ActionChip(
                            avatar: const Icon(LucideIcons.undo2, size: 13),
                            label: Text(context.l10n.commonOriginal),
                            visualDensity: VisualDensity.compact,
                            onPressed: aiBusy
                                ? null
                                : () => setState(
                                    () => _imagePath = _originalImagePath,
                                  ),
                          ),
                      ],
                    ),
                    Builder(
                      builder: (ctx) {
                        final billing = BillingProvider.maybeOf(ctx);
                        if (billing == null ||
                            billing.isPlus ||
                            billing.autoFillRemaining > 3) {
                          return const SizedBox.shrink();
                        }
                        return Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: Text(
                            billing.autoFillRemaining > 0
                                ? context.l10n.addItemAutoFillLeft(
                                    billing.autoFillRemaining,
                                  )
                                : context.l10n.addItemAutoFillNone,
                            style: tt.bodySmall?.copyWith(
                              color: cs.onSurfaceVariant,
                              fontSize: 11.5,
                            ),
                          ),
                        );
                      },
                    ),
                  ],
                ),
              ),
            ],

            const SizedBox(height: 14),

            // Essential Info Card
            GardropSectionCard(
              title: context.l10n.addItemEssentials,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextFormField(
                    controller: _nameController,
                    decoration: InputDecoration(
                      labelText: context.l10n.addItemNameLabel,
                      hintText: context.l10n.addItemNameHint,
                    ),
                    validator: (value) {
                      if (value == null || value.trim().isEmpty) {
                        return context.l10n.commonNameReq;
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
                            decoration: InputDecoration(
                              labelText: context.l10n.commonCategoryReq,
                            ),
                            items: [
                              ...catItems.map(
                                (c) => DropdownMenuItem(
                                  value: c,
                                  child: Text(context.locTaxonomy(c)),
                                ),
                              ),
                              DropdownMenuItem(
                                value: '__add_new__',
                                child: Row(
                                  children: [
                                    const Icon(LucideIcons.plus, size: 16),
                                    const SizedBox(width: 8),
                                    Text(context.l10n.commonAddCategory),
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
                              decoration: InputDecoration(
                                labelText: context.l10n.commonSubCategory,
                              ),
                              items: [
                                DropdownMenuItem(
                                  value: null,
                                  child: Text(context.l10n.commonUnselected),
                                ),
                                ...effectiveSubs.map(
                                  (c) => DropdownMenuItem(
                                    value: c,
                                    child: Text(context.locTaxonomy(c)),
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

            // Collapsible Extra Details Card
            GardropSectionCard(
              padding: EdgeInsets.zero,
              child: Theme(
                data: Theme.of(context).copyWith(
                  dividerColor: Colors.transparent,
                ),
                child: ExpansionTile(
                  tilePadding: const EdgeInsets.symmetric(horizontal: 14),
                  childrenPadding: const EdgeInsets.fromLTRB(14, 0, 14, 16),
                  title: Row(
                    children: [
                      Text(context.l10n.addItemMoreDetails, style: tt.titleSmall),
                      if (extraCount > 0) ...[
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: cs.secondaryContainer.withValues(alpha: 0.6),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            context.l10n.addItemDetailsFilled(extraCount),
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w600,
                              color: cs.secondary,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  subtitle: Text(
                    context.l10n.addItemMoreDetailsSub,
                    style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant),
                  ),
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
                      title: context.l10n.commonFit,
                      options: Fits.all,
                      selected: _selectedFit,
                      onSelected: (v) => setState(() => _selectedFit = v),
                    ),
                    const SizedBox(height: 14),
                    _buildSingleChoiceSection(
                      title: context.l10n.commonFabric,
                      options: Fabrics.all,
                      selected: _selectedFabric,
                      onSelected: (v) => setState(() => _selectedFabric = v),
                    ),
                    const SizedBox(height: 14),
                    _buildChipSection(
                      title: context.l10n.commonSeason,
                      options: Seasons.all,
                      selected: _selectedSeasons,
                    ),
                    const SizedBox(height: 14),
                    _buildChipSection(
                      title: context.l10n.commonOccasion,
                      options: Occasions.all,
                      selected: _selectedOccasions,
                    ),
                    const SizedBox(height: 14),
                    TextFormField(
                      controller: _brandController,
                      decoration: InputDecoration(
                        labelText: context.l10n.commonBrand,
                      ),
                      onChanged: (_) => setState(() {}),
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _priceController,
                      decoration: InputDecoration(
                        labelText: context.l10n.commonPrice(
                          context.isEn ? '\$' : '₺',
                        ),
                        prefixText: context.isEn ? '\$ ' : '₺ ',
                        helperText: _isWishlist
                            ? context.l10n.addItemPriceHelperWishlist
                            : null,
                      ),
                      keyboardType: TextInputType.number,
                      onChanged: (_) => setState(() {}),
                    ),
                    if (!_isWishlist) ...[
                      const SizedBox(height: 8),
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(LucideIcons.calendar, size: 18),
                        title: Text(
                          _purchaseDate != null
                              ? '${_purchaseDate!.day}/${_purchaseDate!.month}/${_purchaseDate!.year}'
                              : context.l10n.addItemPurchaseDate,
                        ),
                        subtitle: Text(
                          _purchaseDate != null
                              ? context.l10n.addItemTapToChange
                              : context.l10n.addItemOptional,
                        ),
                        trailing: _purchaseDate != null
                            ? IconButton(
                                icon: const Icon(LucideIcons.x, size: 16),
                                onPressed: () =>
                                    setState(() => _purchaseDate = null),
                              )
                            : null,
                        onTap: () async {
                          final date = await showDatePicker(
                            context: context,
                            initialDate: _purchaseDate ?? DateTime.now(),
                            firstDate: DateTime(2000),
                            lastDate: DateTime.now(),
                            locale: Locale(context.isEn ? 'en' : 'tr'),
                          );
                          if (date != null) {
                            setState(() => _purchaseDate = date);
                          }
                        },
                      ),
                    ],
                    const SizedBox(height: 10),
                    TextFormField(
                      controller: _notesController,
                      decoration: InputDecoration(
                        labelText: context.l10n.commonNotes,
                        hintText: context.l10n.commonNotesHint,
                      ),
                      maxLines: 3,
                      onChanged: (_) => setState(() {}),
                    ),
                  ],
                ),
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
          label: Text(
            _isWishlist
                ? context.l10n.wardrobeAddToWishlist
                : context.l10n.addItemSaveToCloset,
          ),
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
              label: Text(context.locTaxonomy(opt)),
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
              label: Text(context.locTaxonomy(option)),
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

  Widget _buildImagePicker(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    if (_imagePath != null) {
      final hasComparison =
          _originalImagePath != null && _originalImagePath != _imagePath;

      final imageStage = hasComparison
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
                child: ServerImage(
                  imagePath: _imagePath!,
                  fit: BoxFit.contain,
                ),
              ),
            );

      return SizedBox(
        height: 300,
        child: Stack(
          fit: StackFit.expand,
          children: [
            imageStage,
            Positioned(
              bottom: 10,
              right: 10,
              child: GardropFrostedIconButton(
                icon: LucideIcons.camera,
                tooltip: context.l10n.commonPhotoChange,
                onPressed: _pickImage,
              ),
            ),
          ],
        ),
      );
    }

    return GestureDetector(
      onTap: _pickImage,
      child: SizedBox(
        height: 240,
        child: GardropStudioWell(
          border: Border.all(color: cs.outlineVariant),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  color: Theme.of(context).cardTheme.color,
                  shape: BoxShape.circle,
                  border: Border.all(color: cs.outlineVariant),
                ),
                child: Icon(
                  LucideIcons.camera,
                  size: 24,
                  color: cs.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                context.l10n.addItemPickPhotoTitle,
                style: Theme.of(context).textTheme.titleSmall,
              ),
              const SizedBox(height: 4),
              Text(
                context.l10n.addItemPickPhotoSub,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: cs.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _pickImage() async {
    final path = await ImageService.pickImageWithSource(context);
    if (path != null && mounted) {
      HapticFeedback.lightImpact();
      AnalyticsService.logEvent('item_photo_picked', category: 'wardrobe');
      setState(() {
        _imagePath = path;
        _originalImagePath = path;
        _imageFromUrl = false;
      });
    }
  }

  Future<void> _runStudioAndTag() async {
    AnalyticsService.logEvent('ai_studio_and_tag', category: 'ai');
    final token = await _runTouchUp();
    if (mounted) {
      await _runAutoTag(useCurrentImage: true, touchUpToken: token);
    }
  }

  Future<String?> _runTouchUp() async {
    final src = _originalImagePath ?? _imagePath;
    if (src == null) return null;
    setState(() => _isTouchingUp = true);
    try {
      final result = await ApiService.touchUpImageDetailed(src);
      AnalyticsService.logEvent('ai_touch_up', category: 'ai');
      if (!mounted) return result.touchUpToken;
      setState(() {
        _originalImagePath ??= src;
        _imagePath = result.imagePath;
      });
      BillingProvider.maybeOf(context, listen: false)?.load();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.l10n.commonStudioReady)),
      );
      return result.touchUpToken;
    } catch (e) {
      if (!mounted) return null;
      if (!handleBillingException(context, e)) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.l10n.commonStudioError('$e'))),
        );
      }
      return null;
    } finally {
      if (mounted) setState(() => _isTouchingUp = false);
    }
  }

  Future<void> _showAddCategoryDialog() async {
    final controller = TextEditingController();
    final result = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(ctx.l10n.commonAddCategory),
        content: TextField(
          controller: controller,
          decoration: InputDecoration(
            labelText: ctx.l10n.commonCategoryName,
            hintText: ctx.l10n.commonCategoryHint,
          ),
          autofocus: true,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(ctx.l10n.commonCancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, controller.text.trim()),
            child: Text(ctx.l10n.commonAdd),
          ),
        ],
      ),
    );
    WidgetsBinding.instance.addPostFrameCallback((_) => controller.dispose());

    if (result != null && result.isNotEmpty) {
      if (!mounted) return;
      final provider = context.read<CustomTagsProvider>();
      await provider.addCategory(result);
      AnalyticsService.logEvent('custom_category_added', category: 'wardrobe');
      setState(() {
        _selectedCategory = result;
        _selectedSubCategory = null;
      });
    }
  }

  Future<void> _saveItem() async {
    if (_imagePath == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.l10n.addItemNeedPhoto)),
      );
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
        final bonusUnlocked = provider.takeWelcomeBonusUnlocked();
        BillingProvider.maybeOf(context, listen: false)?.load();
        HapticFeedback.mediumImpact();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              bonusUnlocked
                  ? context.l10n.addItemBonusUnlocked
                  : (_isWishlist
                        ? context.l10n.addItemAddedWishlist
                        : context.l10n.addItemAddedCloset),
            ),
          ),
        );
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.l10n.commonErrorPrefix('$e'))),
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _runAutoTag({
    bool useCurrentImage = false,
    String? touchUpToken,
  }) async {
    final src = useCurrentImage
        ? (_imagePath ?? _originalImagePath)
        : (_originalImagePath ?? _imagePath);
    if (src == null) return;
    setState(() => _isAiAnalyzing = true);
    try {
      final data = await ApiService.autoTagImage(
        src,
        touchUpToken: touchUpToken,
      );
      AnalyticsService.logEvent(
        'ai_auto_tag',
        category: 'ai',
        params: {'paired_studio': touchUpToken != null},
      );
      if (!mounted) return;
      _applyAiFields(data, includeBrandAndPrice: false);
      BillingProvider.maybeOf(context, listen: false)?.load();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.l10n.addItemAiFilled)),
      );
    } catch (e) {
      if (!mounted) return;
      if (!handleBillingException(context, e)) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.l10n.addItemAiError('$e'))),
        );
      }
    } finally {
      if (mounted) setState(() => _isAiAnalyzing = false);
    }
  }

  Future<void> _runFetchFromLink() async {
    final url = _scrapeUrlController.text.trim();
    if (url.isEmpty && _imagePath == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.l10n.addItemNeedLink)),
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
      AnalyticsService.logEvent(
        'wishlist_url_imported',
        category: 'ai',
        params: {'has_url': url.isNotEmpty},
      );
      if (!mounted) return;
      _applyAiFields(
        data,
        fromUrlFetch: url.isNotEmpty && existingImage == null,
      );
      HapticFeedback.lightImpact();
      BillingProvider.maybeOf(context, listen: false)?.load();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            url.isNotEmpty && _imagePath == null
                ? context.l10n.addItemFetchedNoPhoto
                : context.l10n.addItemFetched,
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      if (!handleBillingException(context, e)) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.l10n.addItemFetchError('$e'))),
        );
      }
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
      if (notes != null &&
          notes.trim().isNotEmpty &&
          _notesController.text.isEmpty) {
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
