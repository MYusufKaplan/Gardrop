import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../design_system/gardrop_theme.dart';
import '../../l10n/l10n_helper.dart';
import '../../services/analytics_service.dart';
import '../../services/export_service.dart';
import '../../services/file_share_helper.dart';

enum AtelierPosterTheme { parchment, espresso }

/// Explicit palette resolved per share poster theme (independent of app theme).
class AtelierPosterPalette {
  final Color bg;
  final Color ink;
  final Color muted;
  final Color well;
  final Color hairline;
  final Color accent;
  final Color gold;

  const AtelierPosterPalette({
    required this.bg,
    required this.ink,
    required this.muted,
    required this.well,
    required this.hairline,
    required this.accent,
    required this.gold,
  });

  static AtelierPosterPalette of(AtelierPosterTheme theme) {
    if (theme == AtelierPosterTheme.parchment) {
      return const AtelierPosterPalette(
        bg: Color(0xFFFAF8F4),
        ink: Color(0xFF1A1918),
        muted: Color(0xFF6C665E),
        well: Color(0xFFECE7DE),
        hairline: Color(0xFFE2DDD3),
        accent: Color(0xFFB5654D),
        gold: Color(0xFFA68A5B),
      );
    }
    return const AtelierPosterPalette(
      bg: Color(0xFF1A1918),
      ink: Color(0xFFF5F3EF),
      muted: Color(0xFFB8B2A8),
      well: Color(0xFF262320),
      hairline: Color(0xFF322E29),
      accent: Color(0xFFD4846A),
      gold: Color(0xFFC2A679),
    );
  }
}

/// Fixed 360×640 (9:16) Atelier Archive editorial canvas -> exports crisp 1080×1920 PNG.
class AtelierPosterCanvas extends StatelessWidget {
  final AtelierPosterTheme theme;
  final String eyebrow;
  final String? stamp;
  final Widget child;

  const AtelierPosterCanvas({
    super.key,
    required this.theme,
    required this.eyebrow,
    this.stamp,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    final p = AtelierPosterPalette.of(theme);
    final monogramAsset = theme == AtelierPosterTheme.parchment
        ? 'assets/branding/ruella_monogram_ink_transparent.png'
        : 'assets/branding/ruella_monogram_transparent.png';

    return Container(
      width: 360,
      height: 640,
      decoration: BoxDecoration(color: p.bg),
      clipBehavior: Clip.hardEdge,
      child: Stack(
        fit: StackFit.expand,
        children: [
          // Ghostly editorial watermark "R" hanger monogram
          Positioned(
            right: -36,
            bottom: 36,
            child: IgnorePointer(
              child: Opacity(
                opacity: 0.045,
                child: Image.asset(
                  monogramAsset,
                  width: 240,
                  height: 240,
                  filterQuality: FilterQuality.medium,
                  fit: BoxFit.contain,
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 24, 24, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Editorial Header
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        GardropTypography.toUpperTr(eyebrow),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.dmMono(
                          fontSize: 9,
                          fontWeight: FontWeight.w500,
                          letterSpacing: 1.4,
                          color: p.muted,
                        ),
                      ),
                    ),
                    if (stamp != null && stamp!.isNotEmpty) ...[
                      const SizedBox(width: 8),
                      Text(
                        GardropTypography.toUpperTr(stamp!),
                        style: GoogleFonts.dmMono(
                          fontSize: 9,
                          fontWeight: FontWeight.w500,
                          letterSpacing: 1.0,
                          color: p.gold,
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 10),
                Container(height: 1, color: p.hairline),
                const SizedBox(height: 16),

                // Content Body
                Expanded(child: child),

                // Quiet Editorial Footer
                const SizedBox(height: 14),
                Container(height: 1, color: p.hairline),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Image.asset(
                      monogramAsset,
                      width: 18,
                      height: 18,
                      filterQuality: FilterQuality.medium,
                      fit: BoxFit.contain,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      'Ruella',
                      style: GoogleFonts.playfairDisplay(
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                        letterSpacing: -0.2,
                        color: p.ink,
                      ),
                    ),
                    const Spacer(),
                    Text(
                      'RUELLA',
                      style: GoogleFonts.dmMono(
                        fontSize: 9,
                        fontWeight: FontWeight.w500,
                        letterSpacing: 1.5,
                        color: p.accent,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Opens a live 9:16 Atelier Archive share poster sheet with theme switcher & export.
Future<void> showAtelierShareSheet(
  BuildContext context, {
  required String title,
  required String filePrefix,
  required Widget Function(AtelierPosterTheme theme, Map<String, bool> options)
  cardBuilder,
  AtelierPosterTheme initialTheme = AtelierPosterTheme.espresso,
  List<({String key, String label, bool initial})> toggles = const [],
}) {
  return showModalBottomSheet<void>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (ctx) => _AtelierShareSheet(
      title: title,
      filePrefix: filePrefix,
      cardBuilder: cardBuilder,
      initialTheme: initialTheme,
      toggles: toggles,
    ),
  );
}

class _AtelierShareSheet extends StatefulWidget {
  final String title;
  final String filePrefix;
  final Widget Function(AtelierPosterTheme theme, Map<String, bool> options)
  cardBuilder;
  final AtelierPosterTheme initialTheme;
  final List<({String key, String label, bool initial})> toggles;

  const _AtelierShareSheet({
    required this.title,
    required this.filePrefix,
    required this.cardBuilder,
    required this.initialTheme,
    required this.toggles,
  });

  @override
  State<_AtelierShareSheet> createState() => _AtelierShareSheetState();
}

class _AtelierShareSheetState extends State<_AtelierShareSheet> {
  final _boundaryKey = GlobalKey();
  final _shareButtonKey = GlobalKey();
  late AtelierPosterTheme _theme;
  late Map<String, bool> _options;
  bool _exporting = false;

  @override
  void initState() {
    super.initState();
    _theme = widget.initialTheme;
    _options = {for (final t in widget.toggles) t.key: t.initial};
  }

  Future<void> _share() async {
    if (_exporting) return;
    setState(() => _exporting = true);
    HapticFeedback.lightImpact();
    final fallbackOrigin = FileShareHelper.originFromContext(context);
    try {
      await WidgetsBinding.instance.endOfFrame;
      if (!mounted) return;
      final origin =
          FileShareHelper.originFromContext(_shareButtonKey.currentContext) ??
          fallbackOrigin;
      await ExportService.exportAndShare(
        _boundaryKey,
        filePrefix: widget.filePrefix,
        pixelRatio: 3.0,
        sharePositionOrigin: origin,
      );
      AnalyticsService.logEvent(
        'share_card_shared',
        category: 'social',
        params: {'card_type': widget.filePrefix},
      );
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.l10n.shareError('$e'))),
      );
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final screenSize = MediaQuery.sizeOf(context);
    final topInset = MediaQuery.paddingOf(context).top;
    final maxHeight = (screenSize.height - topInset - 56).clamp(
      360.0,
      screenSize.height * 0.86,
    );

    return SizedBox(
      height: maxHeight,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    widget.title,
                    style: GardropTypography.editorial(
                      context,
                      fontSize: 21,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
                Text(
                  '9:16',
                  style: GardropTypography.eyebrow(context, fontSize: 10),
                ),
              ],
            ),
          ),
          Expanded(
            child: Container(
              width: double.infinity,
              color: cs.surfaceContainerHighest.withValues(alpha: 0.45),
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
              child: Center(
                child: Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(10),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.16),
                        blurRadius: 24,
                        offset: const Offset(0, 10),
                      ),
                    ],
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: FittedBox(
                      fit: BoxFit.contain,
                      child: RepaintBoundary(
                        key: _boundaryKey,
                        child: widget.cardBuilder(_theme, _options),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    _ThemeChip(
                      label: context.l10n.shareThemeEspresso,
                      swatch: const Color(0xFF1A1918),
                      selected: _theme == AtelierPosterTheme.espresso,
                      onTap: () {
                        HapticFeedback.selectionClick();
                        setState(() => _theme = AtelierPosterTheme.espresso);
                      },
                    ),
                    const SizedBox(width: 8),
                    _ThemeChip(
                      label: context.l10n.shareThemeParchment,
                      swatch: const Color(0xFFFAF8F4),
                      selected: _theme == AtelierPosterTheme.parchment,
                      onTap: () {
                        HapticFeedback.selectionClick();
                        setState(() => _theme = AtelierPosterTheme.parchment);
                      },
                    ),
                    const Spacer(),
                    for (final toggle in widget.toggles)
                      Padding(
                        padding: const EdgeInsets.only(left: 8),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(6),
                          onTap: () {
                            HapticFeedback.selectionClick();
                            setState(() {
                              _options[toggle.key] =
                                  !(_options[toggle.key] ?? false);
                            });
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 7,
                            ),
                            decoration: BoxDecoration(
                              color: (_options[toggle.key] ?? false)
                                  ? cs.secondary.withValues(alpha: 0.14)
                                  : Colors.transparent,
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(
                                color: (_options[toggle.key] ?? false)
                                    ? cs.secondary
                                    : cs.outlineVariant,
                              ),
                            ),
                            child: Text(
                              toggle.label,
                              style: tt.labelSmall?.copyWith(
                                color: (_options[toggle.key] ?? false)
                                    ? cs.secondary
                                    : cs.onSurfaceVariant,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 14),
                SafeArea(
                  top: false,
                  minimum: const EdgeInsets.only(bottom: 12),
                  child: SizedBox(
                    height: 48,
                    child: FilledButton.icon(
                      key: _shareButtonKey,
                      style: FilledButton.styleFrom(
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(
                            GardropRadii.button,
                          ),
                        ),
                      ),
                      onPressed: _exporting ? null : _share,
                      icon: _exporting
                          ? SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: cs.onPrimary,
                              ),
                            )
                          : const Icon(LucideIcons.share2, size: 17),
                      label: Text(
                        _exporting
                            ? context.l10n.commonPreparing
                            : context.l10n.commonShare,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ThemeChip extends StatelessWidget {
  final String label;
  final Color swatch;
  final bool selected;
  final VoidCallback onTap;

  const _ThemeChip({
    required this.label,
    required this.swatch,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    return InkWell(
      borderRadius: BorderRadius.circular(6),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(6),
          border: Border.all(
            color: selected ? cs.onSurface : cs.outlineVariant,
            width: selected ? 1.4 : 1,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 12,
              height: 12,
              decoration: BoxDecoration(
                color: swatch,
                shape: BoxShape.circle,
                border: Border.all(color: cs.outlineVariant),
              ),
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: tt.labelSmall?.copyWith(
                color: selected ? cs.onSurface : cs.onSurfaceVariant,
                fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
