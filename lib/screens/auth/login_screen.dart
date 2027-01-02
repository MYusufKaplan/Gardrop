import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../design_system/gardrop_theme.dart';
import '../../l10n/l10n_helper.dart';
import '../../providers/auth_provider.dart';
import '../../providers/calendar_provider.dart';
import '../../providers/custom_tags_provider.dart';
import '../../providers/outfit_provider.dart';
import '../../providers/profile_provider.dart';
import '../../providers/wardrobe_provider.dart';
import '../../services/analytics_service.dart';
import '../../services/api_service.dart';
import '../../services/legal_urls.dart';

/// #03 Lookbook Contact Sheet login screen:
/// Full-bleed 3×4 tonal garment contact sheet softly fading into the warm
/// canvas, clean Ruella lockup, approved slogan, and calm social auth buttons.
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _urlController = TextEditingController();

  String? _busyProvider; // 'google' | 'apple'
  String? _error;

  @override
  void initState() {
    super.initState();
    _urlController.text = ApiService.baseUrl.isNotEmpty
        ? ApiService.baseUrl
        : ApiService.defaultMobileBaseUrl;
  }

  @override
  void dispose() {
    _urlController.dispose();
    super.dispose();
  }

  bool get _showAppleButton =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.iOS ||
          defaultTargetPlatform == TargetPlatform.macOS);

  Future<void> _signIn(String provider) async {
    if (_busyProvider != null) return;
    setState(() {
      _busyProvider = provider;
      _error = null;
    });

    try {
      final auth = context.read<AuthProvider>();
      final serverUrl = kDebugMode ? _urlController.text.trim() : null;
      final signedIn = provider == 'apple'
          ? await auth.signInWithApple(serverUrl: serverUrl)
          : await auth.signInWithGoogle(serverUrl: serverUrl);
      if (!mounted || !signedIn) return;
      context.read<WardrobeProvider>().loadItems();
      context.read<OutfitProvider>().loadOutfits();
      context.read<CalendarProvider>().loadEntries();
      context.read<CustomTagsProvider>().load();
      context.read<ProfileProvider>().load();
    } catch (e) {
      AnalyticsService.logEvent(
        'login_failed',
        category: 'auth',
        params: {'method': provider},
      );
      if (!mounted) return;
      setState(() {
        _error = e.toString().replaceFirst('Exception: ', '');
      });
    } finally {
      if (mounted) setState(() => _busyProvider = null);
    }
  }

  Future<void> _openUrl(String rawUrl) async {
    final uri = Uri.tryParse(rawUrl);
    if (uri == null) return;
    try {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {}
  }

  Future<void> _openDebugServerDialog() async {
    if (!kDebugMode) return;
    final draft = TextEditingController(text: _urlController.text);
    final saved = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(ctx.l10n.loginDebugApiTitle),
        content: TextField(
          controller: draft,
          keyboardType: TextInputType.url,
          autocorrect: false,
          decoration: InputDecoration(
            hintText: ApiService.defaultMobileBaseUrl,
            border: const OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text(ctx.l10n.commonDismiss),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(draft.text.trim()),
            child: Text(ctx.l10n.commonSave),
          ),
        ],
      ),
    );
    draft.dispose();
    if (saved != null && mounted) {
      _urlController.text = saved;
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final canvas = isDark ? GardropColors.darkCanvas : GardropColors.lightCanvas;
    final viewPadding = MediaQuery.paddingOf(context);
    final topInset = viewPadding.top;
    final bottomInset = viewPadding.bottom;
    final busy = _busyProvider != null;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: isDark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
      child: Scaffold(
        backgroundColor: canvas,
        body: Stack(
          fit: StackFit.expand,
          children: [
            // 1) Full-bleed 3×4 tonal Lookbook Contact Sheet
            Positioned.fill(
              child: IgnorePointer(
                child: Padding(
                  padding: EdgeInsets.fromLTRB(
                    12 + viewPadding.left,
                    topInset + 10,
                    12 + viewPadding.right,
                    12,
                  ),
                  child: _LookbookContactSheet(isDark: isDark),
                ),
              ),
            ),

            // 2) Seamless multi-stop fade into warm canvas
            Positioned.fill(
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      stops: _showAppleButton
                          ? const [0.0, 0.34, 0.52, 0.65, 1.0]
                          : const [0.0, 0.42, 0.60, 0.74, 1.0],
                      colors: [
                        canvas.withValues(alpha: 0.0),
                        canvas.withValues(alpha: 0.08),
                        canvas.withValues(
                          alpha: _showAppleButton ? 0.70 : 0.68,
                        ),
                        canvas.withValues(alpha: 0.96),
                        canvas,
                      ],
                    ),
                  ),
                ),
              ),
            ),

            // 3) Clean Editorial Foreground (bottom-anchored; never overflows on compact viewports)
            LayoutBuilder(
              builder: (context, constraints) => SingleChildScrollView(
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    minWidth: constraints.maxWidth,
                    minHeight: constraints.maxHeight,
                  ),
                  child: Align(
                    alignment: Alignment.bottomCenter,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 440),
                      child: Padding(
                        padding: EdgeInsets.fromLTRB(
                          24 + viewPadding.left,
                          topInset + 24,
                          24 + viewPadding.right,
                          bottomInset + 26,
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            // Brand lockup (debug-only long-press server override)
                            GestureDetector(
                              onLongPress:
                                  kDebugMode ? _openDebugServerDialog : null,
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                crossAxisAlignment: CrossAxisAlignment.center,
                                children: [
                                  Image.asset(
                                    isDark
                                        ? 'assets/branding/ruella_monogram_transparent.png'
                                        : 'assets/branding/ruella_monogram_ink_transparent.png',
                                    width: 34,
                                    height: 34,
                                    fit: BoxFit.contain,
                                  ),
                                  const SizedBox(width: 10),
                                  Text(
                                    'Ruella',
                                    style: GardropTypography.editorial(
                                      context,
                                      fontSize: 38,
                                      fontWeight: FontWeight.w500,
                                      color: cs.onSurface,
                                      letterSpacing: -0.6,
                                    ).copyWith(height: 1.0),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 14),
                            Align(
                              alignment: Alignment.centerLeft,
                              child: Container(
                                width: 28,
                                height: 1.5,
                                color: cs.secondary,
                              ),
                            ),
                            const SizedBox(height: 12),
                            Text(
                              context.l10n.loginSlogan,
                              style: GardropTypography.italicEditorial(
                                context,
                                fontSize: 19,
                                fontWeight: FontWeight.w400,
                                color: cs.onSurface.withValues(alpha: 0.88),
                              ),
                            ),
                            const SizedBox(height: 26),

                            // Apple Sign-In (iOS / macOS — Apple HIG compliant)
                            if (_showAppleButton) ...[
                              SizedBox(
                                height: 52,
                                child: FilledButton(
                                  key: const ValueKey('apple_signin_button'),
                                  style: FilledButton.styleFrom(
                                    backgroundColor: isDark
                                        ? GardropColors.darkIvory
                                        : GardropColors.lightInk,
                                    foregroundColor: isDark
                                        ? GardropColors.darkCanvas
                                        : GardropColors.lightCanvas,
                                    elevation: 0,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(
                                        GardropRadii.folio,
                                      ),
                                    ),
                                  ),
                                  onPressed:
                                      busy ? null : () => _signIn('apple'),
                                  child: _busyProvider == 'apple'
                                      ? SizedBox(
                                          width: 18,
                                          height: 18,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                            color: isDark
                                                ? GardropColors.darkCanvas
                                                : GardropColors.lightCanvas,
                                          ),
                                        )
                                      : Row(
                                          mainAxisAlignment:
                                              MainAxisAlignment.center,
                                          children: [
                                            const Icon(Icons.apple, size: 22),
                                            const SizedBox(width: 10),
                                            Text(
                                              context.l10n.loginContinueApple,
                                              style: const TextStyle(
                                                fontSize: 15,
                                                fontWeight: FontWeight.w600,
                                                letterSpacing: 0.1,
                                              ),
                                            ),
                                          ],
                                        ),
                                ),
                              ),
                              const SizedBox(height: 12),
                            ],

                            // Google Sign-In
                            SizedBox(
                              height: 52,
                              child: OutlinedButton(
                                key: const ValueKey('google_signin_button'),
                                style: OutlinedButton.styleFrom(
                                  backgroundColor: isDark
                                      ? GardropColors.darkCard
                                      : GardropColors.lightCard,
                                  foregroundColor: cs.onSurface,
                                  side: BorderSide(
                                    color: cs.outlineVariant,
                                    width: 1.1,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(
                                      GardropRadii.folio,
                                    ),
                                  ),
                                ),
                                onPressed:
                                    busy ? null : () => _signIn('google'),
                                child: _busyProvider == 'google'
                                    ? SizedBox(
                                        width: 18,
                                        height: 18,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: cs.onSurface,
                                        ),
                                      )
                                    : Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.center,
                                        children: [
                                          const SizedBox(
                                            width: 18,
                                            height: 18,
                                            child: CustomPaint(
                                              painter: _GoogleLogoPainter(),
                                            ),
                                          ),
                                          const SizedBox(width: 12),
                                          Text(
                                            context.l10n.loginContinueGoogle,
                                            style: TextStyle(
                                              fontSize: 15,
                                              fontWeight: FontWeight.w600,
                                              color: cs.onSurface,
                                              letterSpacing: 0.1,
                                            ),
                                          ),
                                        ],
                                      ),
                              ),
                            ),

                            if (_error != null) ...[
                              const SizedBox(height: 16),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 10,
                                ),
                                decoration: BoxDecoration(
                                  color: cs.errorContainer.withValues(
                                    alpha: 0.72,
                                  ),
                                  borderRadius: BorderRadius.circular(
                                    GardropRadii.button,
                                  ),
                                ),
                                child: Text(
                                  _error!,
                                  style: tt.bodySmall?.copyWith(
                                    color: cs.onErrorContainer,
                                  ),
                                ),
                              ),
                            ],

                            const SizedBox(height: 18),

                            // Subtle centered legal links
                            Wrap(
                              alignment: WrapAlignment.center,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              spacing: 4,
                              runSpacing: 4,
                              children: [
                                Text(
                                  context.l10n.loginLegalPrefix,
                                  style: tt.labelSmall?.copyWith(
                                    color: cs.onSurfaceVariant,
                                  ),
                                ),
                                GestureDetector(
                                  onTap: () =>
                                      _openUrl(LegalUrls.privacyPolicy),
                                  child: Text(
                                    context.l10n.commonPrivacyPolicy,
                                    style: tt.labelSmall?.copyWith(
                                      color: cs.onSurface.withValues(
                                        alpha: 0.78,
                                      ),
                                      decoration: TextDecoration.underline,
                                      decorationColor: cs.outlineVariant,
                                    ),
                                  ),
                                ),
                                Text(
                                  context.l10n.loginLegalAnd,
                                  style: tt.labelSmall?.copyWith(
                                    color: cs.onSurfaceVariant,
                                  ),
                                ),
                                GestureDetector(
                                  onTap: () =>
                                      _openUrl(LegalUrls.termsOfService),
                                  child: Text(
                                    context.l10n.commonTermsOfService,
                                    style: tt.labelSmall?.copyWith(
                                      color: cs.onSurface.withValues(
                                        alpha: 0.78,
                                      ),
                                      decoration: TextDecoration.underline,
                                      decorationColor: cs.outlineVariant,
                                    ),
                                  ),
                                ),
                                Text(
                                  context.l10n.loginLegalSuffix,
                                  style: tt.labelSmall?.copyWith(
                                    color: cs.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

enum _GarmentKind {
  trench,
  blazer,
  tote,
  scarf,
  knit,
  loafer,
  dress,
  woolCoat,
  trousers,
  cardigan,
  shoulderBag,
  shirt,
  pleatedSkirt,
  ankleBoot,
  vest,
  sunglasses,
  wideHat,
  clutch,
}

class _GarmentPreset {
  final _GarmentKind kind;
  final int tone; // 0..3
  final Color lightStroke;
  final Color darkStroke;

  const _GarmentPreset(
    this.kind,
    this.tone,
    this.lightStroke,
    this.darkStroke,
  );
}

const _warmCreamDark = Color(0xFFE0D5C2);
const _warmCreamLight = Color(0xFF5A5045);
const _paleSageDark = Color(0xFFA8BAA7);
const _paleSageLight = Color(0xFF4F755A);
const _roseGoldDark = Color(0xFFD6A08E);
const _roseGoldLight = Color(0xFFB56956);

const _garmentCatalog = <_GarmentPreset>[
  // Initial 12-tile layout (01..12) — 01..04 showcase the reference quartet
  _GarmentPreset(_GarmentKind.sunglasses, 0, _warmCreamLight, _warmCreamDark),
  _GarmentPreset(_GarmentKind.blazer, 2, _paleSageLight, _paleSageDark),
  _GarmentPreset(_GarmentKind.tote, 3, _roseGoldLight, _roseGoldDark),
  _GarmentPreset(_GarmentKind.scarf, 3, _roseGoldLight, _roseGoldDark),
  _GarmentPreset(_GarmentKind.knit, 0, _warmCreamLight, _warmCreamDark),
  _GarmentPreset(_GarmentKind.loafer, 2, _paleSageLight, _paleSageDark),
  _GarmentPreset(_GarmentKind.dress, 0, _warmCreamLight, _warmCreamDark),
  _GarmentPreset(_GarmentKind.trench, 3, _roseGoldLight, _roseGoldDark),
  _GarmentPreset(_GarmentKind.trousers, 2, _paleSageLight, _paleSageDark),
  _GarmentPreset(_GarmentKind.cardigan, 1, _warmCreamLight, _warmCreamDark),
  _GarmentPreset(_GarmentKind.shoulderBag, 3, _roseGoldLight, _roseGoldDark),
  _GarmentPreset(_GarmentKind.shirt, 2, _paleSageLight, _paleSageDark),
  // Rotating archive silhouettes (never duplicated on screen)
  _GarmentPreset(_GarmentKind.pleatedSkirt, 3, _roseGoldLight, _roseGoldDark),
  _GarmentPreset(_GarmentKind.ankleBoot, 1, _warmCreamLight, _warmCreamDark),
  _GarmentPreset(_GarmentKind.vest, 2, _paleSageLight, _paleSageDark),
  _GarmentPreset(_GarmentKind.woolCoat, 1, _warmCreamLight, _warmCreamDark),
  _GarmentPreset(_GarmentKind.wideHat, 0, _warmCreamLight, _warmCreamDark),
  _GarmentPreset(_GarmentKind.clutch, 3, _roseGoldLight, _roseGoldDark),
];

Color _contactCellBg(int tone, bool isDark) {
  if (isDark) {
    switch (tone) {
      case 1:
        return const Color(0xFF1F1D1B);
      case 2:
        return const Color(0xFF1B1E1C);
      case 3:
        return const Color(0xFF201B19);
      default:
        return const Color(0xFF1C1B1A);
    }
  }
  switch (tone) {
    case 1:
      return const Color(0xFFE5DCD0);
    case 2:
      return const Color(0xFFE2E5DE);
    case 3:
      return const Color(0xFFE9DDD6);
    default:
      return const Color(0xFFECE7DE);
  }
}

/// Renders all 18 contact-sheet garment icons in a 3×6 grid for testing & QC.
@visibleForTesting
Widget buildLoginGarmentPreviewGridForTest({bool isDark = true}) {
  final bg = isDark ? const Color(0xFF141312) : GardropColors.lightCanvas;
  const gap = 10.0;
  const cols = 3;
  const rows = 6;
  return ColoredBox(
    color: bg,
    child: Padding(
      padding: const EdgeInsets.all(14),
      child: Column(
        children: [
          for (var r = 0; r < rows; r++) ...[
            if (r > 0) const SizedBox(height: gap),
            Expanded(
              child: Row(
                children: [
                  for (var c = 0; c < cols; c++) ...[
                    if (c > 0) const SizedBox(width: gap),
                    Expanded(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: _ContactCellFace(
                          slotIndex: r * cols + c,
                          preset: _garmentCatalog[r * cols + c],
                          isDark: isDark,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ],
      ),
    ),
  );
}

class _LookbookContactSheet extends StatefulWidget {
  final bool isDark;

  const _LookbookContactSheet({required this.isDark});

  @override
  State<_LookbookContactSheet> createState() => _LookbookContactSheetState();
}

class _LookbookContactSheetState extends State<_LookbookContactSheet>
    with TickerProviderStateMixin {
  static const _slotCount = 12;

  late final List<_GarmentPreset> _current;
  late final List<_GarmentPreset?> _next;
  late final List<AnimationController> _controllers;

  Timer? _flipTimer;
  Timer? _staggerTimer;
  final math.Random _rng = math.Random(17);
  int _lastFlippedSlot = -1;
  int _beatCount = 0;
  bool _disableAnimations = false;

  @override
  void initState() {
    super.initState();
    _current = _garmentCatalog.sublist(0, _slotCount);
    _next = List<_GarmentPreset?>.filled(_slotCount, null);
    _controllers = List<AnimationController>.generate(_slotCount, (i) {
      final controller = AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: 700),
      );
      controller.addStatusListener((status) {
        if (status == AnimationStatus.completed) {
          if (!mounted) return;
          setState(() {
            _current[i] = _next[i] ?? _current[i];
            _next[i] = null;
          });
          controller.reset();
        }
      });
      return controller;
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final disabled = MediaQuery.disableAnimationsOf(context);
    _disableAnimations = disabled;
    if (disabled) {
      _flipTimer?.cancel();
      _flipTimer = null;
      _staggerTimer?.cancel();
      _staggerTimer = null;
    } else if (_flipTimer == null) {
      _scheduleNextFlip(const Duration(milliseconds: 1400));
    }
  }

  @override
  void dispose() {
    _flipTimer?.cancel();
    _staggerTimer?.cancel();
    for (final controller in _controllers) {
      controller.dispose();
    }
    super.dispose();
  }

  void _scheduleNextFlip(Duration delay) {
    _flipTimer?.cancel();
    _flipTimer = Timer(delay, _onFlipBeat);
  }

  void _onFlipBeat() {
    if (!mounted || _disableAnimations) return;
    _beatCount++;
    _startFlipOnOneSlot();
    if (_beatCount % 4 == 0) {
      _staggerTimer?.cancel();
      _staggerTimer = Timer(const Duration(milliseconds: 260), () {
        if (mounted && !_disableAnimations) {
          _startFlipOnOneSlot();
        }
      });
    }
    _scheduleNextFlip(const Duration(milliseconds: 2200));
  }

  void _startFlipOnOneSlot() {
    final visibleCandidates = <int>[
      for (var i = 0; i < 9; i++)
        if (_next[i] == null && i != _lastFlippedSlot) i,
    ];
    final pool = visibleCandidates.isNotEmpty
        ? visibleCandidates
        : <int>[
            for (var i = 0; i < _slotCount; i++)
              if (_next[i] == null && i != _lastFlippedSlot) i,
          ];
    if (pool.isEmpty) return;

    final usedKinds = <_GarmentKind>{
      for (final p in _current) p.kind,
      for (final p in _next)
        if (p != null) p.kind,
    };
    final unusedPresets = <_GarmentPreset>[
      for (final preset in _garmentCatalog)
        if (!usedKinds.contains(preset.kind)) preset,
    ];
    if (unusedPresets.isEmpty) return;

    final slot = pool[_rng.nextInt(pool.length)];
    final picked = unusedPresets[_rng.nextInt(unusedPresets.length)];

    _lastFlippedSlot = slot;
    setState(() {
      _next[slot] = picked;
    });
    _controllers[slot].forward(from: 0.0);
  }

  @override
  Widget build(BuildContext context) {
    const gap = 6.0;
    const cols = 3;
    const rows = 4;

    return Column(
      children: [
        for (var r = 0; r < rows; r++) ...[
          if (r > 0) const SizedBox(height: gap),
          Expanded(
            child: Row(
              children: [
                for (var c = 0; c < cols; c++) ...[
                  if (c > 0) const SizedBox(width: gap),
                  Expanded(
                    child: _ContactSheetPageTile(
                      slotIndex: r * cols + c,
                      current: _current[r * cols + c],
                      next: _next[r * cols + c],
                      controller: _controllers[r * cols + c],
                      isDark: widget.isDark,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _ContactSheetPageTile extends StatelessWidget {
  final int slotIndex;
  final _GarmentPreset current;
  final _GarmentPreset? next;
  final AnimationController controller;
  final bool isDark;

  const _ContactSheetPageTile({
    required this.slotIndex,
    required this.current,
    required this.next,
    required this.controller,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    final upcoming = next;
    if (upcoming == null) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: _ContactCellFace(
          slotIndex: slotIndex,
          preset: current,
          isDark: isDark,
        ),
      );
    }

    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        final t = Curves.easeInOutCubic.transform(controller.value);
        final angle = t * math.pi;
        final isBack = t > 0.5;
        final displayAngle = isBack ? angle - math.pi : angle;
        final sinCurve = math.sin(t * math.pi);
        final scale = 1.0 - 0.025 * sinCurve;
        final edgeShade = isBack ? (1.0 - t) * 2.0 : t * 2.0;

        final matrix = Matrix4.identity()
          ..setEntry(3, 2, 0.0011)
          ..multiply(Matrix4.diagonal3Values(scale, scale, 1.0))
          ..rotateY(displayAngle);

        final sheenColor = isDark ? const Color(0xFFF5EFE6) : Colors.white;
        final sheenAlpha = sinCurve * (isDark ? 0.09 : 0.20);
        final depthAlpha = edgeShade * (isDark ? 0.34 : 0.16);

        return Transform(
          alignment: Alignment.center,
          transform: matrix,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Stack(
              fit: StackFit.expand,
              children: [
                _ContactCellFace(
                  slotIndex: slotIndex,
                  preset: isBack ? upcoming : current,
                  isDark: isDark,
                ),
                Positioned.fill(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: depthAlpha),
                    ),
                  ),
                ),
                Positioned.fill(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.centerLeft,
                        end: Alignment.centerRight,
                        stops: const [0.0, 0.5, 1.0],
                        colors: [
                          Colors.transparent,
                          sheenColor.withValues(alpha: sheenAlpha),
                          Colors.transparent,
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _ContactCellFace extends StatelessWidget {
  final int slotIndex;
  final _GarmentPreset preset;
  final bool isDark;

  const _ContactCellFace({
    required this.slotIndex,
    required this.preset,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    final stroke = isDark ? preset.darkStroke : preset.lightStroke;
    final idxColor = isDark
        ? const Color(0xFF9C9388).withValues(alpha: 0.65)
        : const Color(0xFF7C746B).withValues(alpha: 0.72);
    final hairline = isDark
        ? Colors.white.withValues(alpha: 0.085)
        : const Color(0xFF1A1918).withValues(alpha: 0.07);

    return DecoratedBox(
      key: ValueKey('contact_cell_${slotIndex}_${preset.kind.name}'),
      decoration: BoxDecoration(
        color: _contactCellBg(preset.tone, isDark),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: hairline, width: 1.0),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          Positioned(
            top: 8,
            left: 10,
            child: Text(
              (slotIndex + 1).toString().padLeft(2, '0'),
              style: TextStyle(
                fontFamily: 'monospace',
                fontSize: 8.5,
                letterSpacing: 1.0,
                color: idxColor,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(20),
            child: FittedBox(
              fit: BoxFit.contain,
              child: Opacity(
                opacity: 0.94,
                child: SizedBox(
                  width: 64,
                  height: 64,
                  child: CustomPaint(
                    painter: _GarmentLinePainter(
                      kind: preset.kind,
                      color: stroke,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _GarmentLinePainter extends CustomPainter {
  final _GarmentKind kind;
  final Color color;

  const _GarmentLinePainter({required this.kind, required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.05
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final dot = Paint()
      ..color = color
      ..style = PaintingStyle.fill;

    switch (kind) {
      case _GarmentKind.sunglasses:
        // Ref 01: Chic round sunglasses with soft bridge, temple nubs & curved glints
        const r = 9.6;
        const leftCenter = Offset(20.4, 33);
        const rightCenter = Offset(43.6, 33);
        canvas.drawCircle(leftCenter, r, stroke);
        canvas.drawCircle(rightCenter, r, stroke);
        final bridge = Path()
          ..moveTo(30.0, 32.0)
          ..quadraticBezierTo(32.0, 29.0, 34.0, 32.0);
        canvas.drawPath(bridge, stroke);
        // Petite rounded outer hinge nubs
        canvas.drawLine(const Offset(10.8, 31.8), const Offset(7.8, 31.5), stroke);
        canvas.drawLine(const Offset(53.2, 31.8), const Offset(56.2, 31.5), stroke);
        // Subtle top-left curved lens glints
        canvas.drawArc(
          Rect.fromCircle(center: leftCenter, radius: 5.6),
          math.pi * 1.10,
          math.pi * 0.36,
          false,
          stroke,
        );
        canvas.drawArc(
          Rect.fromCircle(center: rightCenter, radius: 5.6),
          math.pi * 1.10,
          math.pi * 0.36,
          false,
          stroke,
        );
        break;

      case _GarmentKind.blazer:
        // Ref 02: Cute plump boutique blazer with rounded lapels & two petite buttons
        final neck = Path()
          ..moveTo(25.2, 13.5)
          ..quadraticBezierTo(32.0, 9.6, 38.8, 13.5);
        canvas.drawPath(neck, stroke);
        final vNeck = Path()
          ..moveTo(25.2, 13.5)
          ..quadraticBezierTo(28.5, 22.0, 32.0, 29.2)
          ..quadraticBezierTo(35.5, 22.0, 38.8, 13.5);
        canvas.drawPath(vNeck, stroke);
        final leftLapel = Path()
          ..moveTo(25.2, 13.5)
          ..quadraticBezierTo(21.4, 15.8, 21.0, 19.6)
          ..quadraticBezierTo(23.4, 20.6, 24.4, 21.8)
          ..quadraticBezierTo(24.0, 25.8, 32.0, 29.8);
        canvas.drawPath(leftLapel, stroke);
        final rightLapel = Path()
          ..moveTo(38.8, 13.5)
          ..quadraticBezierTo(42.6, 15.8, 43.0, 19.6)
          ..quadraticBezierTo(40.6, 20.6, 39.6, 21.8)
          ..quadraticBezierTo(40.0, 25.8, 32.0, 29.8);
        canvas.drawPath(rightLapel, stroke);
        final leftOuter = Path()
          ..moveTo(21.8, 15.8)
          ..quadraticBezierTo(17.2, 17.8, 15.0, 24.5)
          ..quadraticBezierTo(12.0, 34.0, 10.2, 40.6)
          ..quadraticBezierTo(9.6, 42.8, 12.0, 43.4)
          ..lineTo(15.4, 44.0)
          ..quadraticBezierTo(17.4, 44.4, 18.0, 42.0)
          ..quadraticBezierTo(19.6, 34.5, 21.2, 29.5);
        canvas.drawPath(leftOuter, stroke);
        final rightOuter = Path()
          ..moveTo(42.2, 15.8)
          ..quadraticBezierTo(46.8, 17.8, 49.0, 24.5)
          ..quadraticBezierTo(52.0, 34.0, 53.8, 40.6)
          ..quadraticBezierTo(54.4, 42.8, 52.0, 43.4)
          ..lineTo(48.6, 44.0)
          ..quadraticBezierTo(46.6, 44.4, 46.0, 42.0)
          ..quadraticBezierTo(44.4, 34.5, 42.8, 29.5);
        canvas.drawPath(rightOuter, stroke);
        final body = Path()
          ..moveTo(21.4, 29.2)
          ..quadraticBezierTo(20.6, 39.5, 19.0, 48.5)
          ..quadraticBezierTo(18.6, 51.0, 21.0, 51.8)
          ..quadraticBezierTo(27.2, 53.4, 32.0, 50.8)
          ..quadraticBezierTo(36.8, 53.4, 43.0, 51.8)
          ..quadraticBezierTo(45.4, 51.0, 45.0, 48.5)
          ..quadraticBezierTo(43.4, 39.5, 42.6, 29.2);
        canvas.drawPath(body, stroke);
        canvas.drawLine(const Offset(32.0, 29.8), const Offset(32.0, 50.8), stroke);
        canvas.drawCircle(const Offset(28.0, 36.6), 1.4, dot);
        canvas.drawCircle(const Offset(28.0, 43.8), 1.4, dot);
        break;

      case _GarmentKind.tote:
        // Ref 03: Cute plump satchel bag with tall arched handle, curved flap & clasp bar
        final handle = Path()
          ..moveTo(23.6, 23.0)
          ..cubicTo(23.2, 9.2, 40.8, 9.2, 40.4, 23.0);
        canvas.drawPath(handle, stroke);
        final body = Path()
          ..moveTo(19.0, 23.0)
          ..lineTo(45.0, 23.0)
          ..cubicTo(48.6, 23.0, 50.2, 26.2, 50.8, 31.8)
          ..lineTo(51.8, 41.2)
          ..cubicTo(52.4, 48.0, 48.2, 51.2, 41.6, 51.2)
          ..lineTo(22.4, 51.2)
          ..cubicTo(15.8, 51.2, 11.6, 48.0, 12.2, 41.2)
          ..lineTo(13.2, 31.8)
          ..cubicTo(13.8, 26.2, 15.4, 23.0, 19.0, 23.0)
          ..close();
        canvas.drawPath(body, stroke);
        final flap = Path()
          ..moveTo(14.8, 25.8)
          ..cubicTo(16.0, 36.4, 23.4, 38.6, 32.0, 38.6)
          ..cubicTo(40.6, 38.6, 48.0, 36.4, 49.2, 25.8);
        canvas.drawPath(flap, stroke);
        canvas.drawLine(const Offset(29.6, 33.4), const Offset(34.4, 33.4), stroke);
        break;

      case _GarmentKind.scarf:
        // Ref 04: Plush figure-8 crossed scarf with wide ribbon & airy separated fringes
        final frontLoop = Path()
          ..moveTo(32.0, 10.6)
          ..cubicTo(18.6, 10.6, 15.2, 23.4, 23.4, 32.2)
          ..quadraticBezierTo(29.4, 38.8, 37.8, 47.8)
          ..lineTo(45.6, 43.6)
          ..quadraticBezierTo(37.2, 34.8, 30.8, 27.6)
          ..cubicTo(24.6, 20.8, 25.8, 16.6, 32.0, 16.6)
          ..cubicTo(38.2, 16.6, 39.4, 20.8, 32.6, 28.8);
        canvas.drawPath(frontLoop, stroke);
        // Back upper-right loop descending behind the front crossing
        final upperRightOuter = Path()
          ..moveTo(32.0, 10.6)
          ..cubicTo(45.4, 10.6, 48.8, 23.4, 40.6, 32.2)
          ..lineTo(36.0, 36.8);
        canvas.drawPath(upperRightOuter, stroke);
        // Back left-going tail emerging cleanly below the front crossing
        final backTail = Path()
          ..moveTo(27.0, 35.6)
          ..quadraticBezierTo(22.6, 40.2, 18.4, 43.6)
          ..lineTo(26.2, 47.8)
          ..quadraticBezierTo(29.6, 44.0, 31.6, 40.8);
        canvas.drawPath(backTail, stroke);
        // 4 crisply spaced parallel fringe strokes along left tail hem
        for (var i = 0; i < 4; i++) {
          final frac = i / 3.0;
          final x = 18.4 + frac * 7.8;
          final y = 43.6 + frac * 4.2;
          canvas.drawLine(Offset(x, y), Offset(x - 2.1, y + 4.4), stroke);
        }
        // 4 crisply spaced parallel fringe strokes along right tail hem
        for (var i = 0; i < 4; i++) {
          final frac = i / 3.0;
          final x = 37.8 + frac * 7.8;
          final y = 47.8 - frac * 4.2;
          canvas.drawLine(Offset(x, y), Offset(x + 2.1, y + 4.4), stroke);
        }
        break;

      case _GarmentKind.knit:
        // Cozy plump crewneck sweater with ribbed double-arc neck & soft curved sleeves
        final body = Path()
          ..moveTo(24.5, 15.0)
          ..quadraticBezierTo(32.0, 19.2, 39.5, 15.0)
          ..cubicTo(46.0, 16.2, 50.0, 20.5, 51.8, 28.0)
          ..lineTo(54.2, 38.8)
          ..quadraticBezierTo(54.8, 42.0, 51.4, 42.8)
          ..lineTo(48.6, 43.2)
          ..quadraticBezierTo(45.8, 43.4, 45.2, 40.4)
          ..lineTo(43.2, 30.8)
          ..quadraticBezierTo(43.2, 40.0, 42.8, 46.8)
          ..quadraticBezierTo(42.6, 51.2, 37.8, 51.6)
          ..lineTo(26.2, 51.6)
          ..quadraticBezierTo(21.4, 51.2, 21.2, 46.8)
          ..quadraticBezierTo(20.8, 40.0, 20.8, 30.8)
          ..lineTo(18.8, 40.4)
          ..quadraticBezierTo(18.2, 43.4, 15.4, 43.2)
          ..lineTo(12.6, 42.8)
          ..quadraticBezierTo(9.2, 42.0, 9.8, 38.8)
          ..lineTo(12.2, 28.0)
          ..cubicTo(14.0, 20.5, 18.0, 16.2, 24.5, 15.0)
          ..close();
        canvas.drawPath(body, stroke);
        // Inner curved rib collar
        final rib = Path()
          ..moveTo(23.8, 18.6)
          ..quadraticBezierTo(32.0, 23.4, 40.2, 18.6);
        canvas.drawPath(rib, stroke);
        // Soft bottom hem rib band
        final hem = Path()
          ..moveTo(21.4, 46.4)
          ..quadraticBezierTo(32.0, 47.6, 42.6, 46.4);
        canvas.drawPath(hem, stroke);
        break;

      case _GarmentKind.loafer:
        // Plump side-profile penny loafer with curved saddle & rounded sole
        final shoe = Path()
          ..moveTo(11.0, 39.2)
          ..cubicTo(10.6, 33.8, 11.4, 28.0, 13.8, 27.6)
          ..quadraticBezierTo(16.8, 27.4, 19.8, 30.8)
          ..quadraticBezierTo(23.8, 34.0, 27.6, 29.8)
          ..quadraticBezierTo(30.2, 27.2, 33.4, 30.4)
          ..cubicTo(39.4, 34.2, 46.2, 34.2, 51.6, 37.2)
          ..cubicTo(54.8, 39.0, 55.2, 43.2, 51.4, 44.0)
          ..lineTo(13.8, 44.0)
          ..quadraticBezierTo(11.2, 44.0, 11.0, 39.2)
          ..close();
        canvas.drawPath(shoe, stroke);
        // Sleek sole & tiny heel notch
        final sole = Path()
          ..moveTo(11.6, 44.0)
          ..quadraticBezierTo(11.6, 48.2, 14.8, 48.2)
          ..lineTo(20.6, 48.2)
          ..quadraticBezierTo(22.2, 48.2, 22.8, 46.6)
          ..lineTo(49.2, 46.6)
          ..quadraticBezierTo(52.2, 46.6, 52.8, 44.0);
        canvas.drawPath(sole, stroke);
        // Petite penny-strap saddle arc
        final strap = Path()
          ..moveTo(29.8, 31.2)
          ..quadraticBezierTo(31.2, 36.8, 34.8, 37.6)
          ..quadraticBezierTo(36.4, 35.2, 34.8, 31.8);
        canvas.drawPath(strap, stroke);
        break;

      case _GarmentKind.dress:
        // Petite boutique A-line dress with sweetheart neckline, nipped waist & soft flare
        // Straps
        canvas.drawLine(const Offset(24.0, 12.0), const Offset(23.2, 18.8), stroke);
        canvas.drawLine(const Offset(40.0, 12.0), const Offset(40.8, 18.8), stroke);
        final dress = Path()
          ..moveTo(23.2, 18.8)
          ..quadraticBezierTo(27.5, 16.0, 32.0, 19.6)
          ..quadraticBezierTo(36.5, 16.0, 40.8, 18.8)
          ..quadraticBezierTo(41.2, 24.4, 38.6, 28.4)
          ..cubicTo(45.2, 36.4, 49.0, 44.0, 49.4, 49.0)
          ..quadraticBezierTo(49.6, 51.8, 46.0, 52.2)
          ..quadraticBezierTo(32.0, 54.4, 18.0, 52.2)
          ..quadraticBezierTo(14.4, 51.8, 14.6, 49.0)
          ..cubicTo(15.0, 44.0, 18.8, 36.4, 25.4, 28.4)
          ..quadraticBezierTo(22.8, 24.4, 23.2, 18.8)
          ..close();
        canvas.drawPath(dress, stroke);
        // Curved waist ribbon seam
        final waist = Path()
          ..moveTo(25.2, 28.4)
          ..quadraticBezierTo(32.0, 30.2, 38.8, 28.4);
        canvas.drawPath(waist, stroke);
        // Two gentle skirt drape lines
        final drapeL = Path()
          ..moveTo(29.0, 33.4)
          ..quadraticBezierTo(26.8, 41.2, 25.6, 48.2);
        final drapeR = Path()
          ..moveTo(35.0, 33.4)
          ..quadraticBezierTo(37.2, 41.2, 38.4, 48.2);
        canvas.drawPath(drapeL, stroke);
        canvas.drawPath(drapeR, stroke);
        break;

      case _GarmentKind.trench:
        // Petite belted trench coat with chic notched lapels, belt buckle & tie tail
        final neck = Path()
          ..moveTo(25.2, 12.2)
          ..quadraticBezierTo(32.0, 9.0, 38.8, 12.2);
        canvas.drawPath(neck, stroke);
        final vNeck = Path()
          ..moveTo(25.2, 12.2)
          ..quadraticBezierTo(28.4, 20.8, 32.0, 29.0)
          ..quadraticBezierTo(35.6, 20.8, 38.8, 12.2);
        canvas.drawPath(vNeck, stroke);
        final leftLapel = Path()
          ..moveTo(25.2, 12.2)
          ..quadraticBezierTo(21.4, 14.8, 21.2, 18.8)
          ..quadraticBezierTo(23.6, 19.8, 24.4, 21.2)
          ..quadraticBezierTo(24.2, 25.0, 31.4, 29.2);
        final rightLapel = Path()
          ..moveTo(38.8, 12.2)
          ..quadraticBezierTo(42.6, 14.8, 42.8, 18.8)
          ..quadraticBezierTo(40.4, 19.8, 39.6, 21.2)
          ..quadraticBezierTo(39.8, 25.0, 32.6, 29.2);
        canvas.drawPath(leftLapel, stroke);
        canvas.drawPath(rightLapel, stroke);
        final leftSleeve = Path()
          ..moveTo(22.2, 14.6)
          ..quadraticBezierTo(16.6, 17.0, 14.2, 24.4)
          ..lineTo(10.8, 38.2)
          ..quadraticBezierTo(10.2, 40.8, 12.8, 41.4)
          ..lineTo(15.6, 41.8)
          ..quadraticBezierTo(17.8, 42.0, 18.4, 39.2)
          ..lineTo(20.6, 29.0);
        final rightSleeve = Path()
          ..moveTo(41.8, 14.6)
          ..quadraticBezierTo(47.4, 17.0, 49.8, 24.4)
          ..lineTo(53.2, 38.2)
          ..quadraticBezierTo(53.8, 40.8, 51.2, 41.4)
          ..lineTo(48.4, 41.8)
          ..quadraticBezierTo(46.2, 42.0, 45.6, 39.2)
          ..lineTo(43.4, 29.0);
        canvas.drawPath(leftSleeve, stroke);
        canvas.drawPath(rightSleeve, stroke);
        final body = Path()
          ..moveTo(21.2, 27.6)
          ..lineTo(21.8, 33.4)
          ..quadraticBezierTo(19.2, 42.6, 17.6, 49.8)
          ..quadraticBezierTo(17.2, 52.6, 20.6, 53.0)
          ..quadraticBezierTo(32.0, 54.4, 43.4, 53.0)
          ..quadraticBezierTo(46.8, 52.6, 46.4, 49.8)
          ..quadraticBezierTo(44.8, 42.6, 42.2, 33.4)
          ..lineTo(42.8, 27.6);
        canvas.drawPath(body, stroke);
        final belt = RRect.fromRectAndRadius(
          const Rect.fromLTWH(20.6, 31.4, 22.8, 4.4),
          const Radius.circular(2.2),
        );
        canvas.drawRRect(belt, stroke);
        final buckle = RRect.fromRectAndRadius(
          const Rect.fromLTWH(29.4, 30.8, 5.2, 5.6),
          const Radius.circular(1.6),
        );
        canvas.drawRRect(buckle, stroke);
        // Cute belt tie tail peeking below buckle
        final tie = Path()
          ..moveTo(33.4, 36.2)
          ..quadraticBezierTo(34.6, 39.4, 36.2, 41.4);
        canvas.drawPath(tie, stroke);
        canvas.drawLine(const Offset(32.0, 36.4), const Offset(32.0, 53.4), stroke);
        break;

      case _GarmentKind.trousers:
        // High-waisted wide-leg trousers with soft waistband & petite pleat ticks
        final waist = RRect.fromRectAndRadius(
          const Rect.fromLTWH(21.0, 12.6, 22.0, 6.2),
          const Radius.circular(3.0),
        );
        canvas.drawRRect(waist, stroke);
        canvas.drawCircle(const Offset(32.0, 15.7), 1.25, dot);
        final legs = Path()
          ..moveTo(21.6, 18.8)
          ..cubicTo(19.0, 26.8, 17.6, 38.4, 16.6, 48.8)
          ..quadraticBezierTo(16.4, 51.8, 19.6, 52.0)
          ..lineTo(25.2, 52.0)
          ..quadraticBezierTo(28.0, 52.0, 28.4, 49.0)
          ..quadraticBezierTo(30.0, 38.2, 31.0, 30.4)
          ..quadraticBezierTo(32.0, 28.4, 33.0, 30.4)
          ..quadraticBezierTo(34.0, 38.2, 35.6, 49.0)
          ..quadraticBezierTo(36.0, 52.0, 38.8, 52.0)
          ..lineTo(44.4, 52.0)
          ..quadraticBezierTo(47.6, 51.8, 47.4, 48.8)
          ..cubicTo(46.4, 38.4, 45.0, 26.8, 42.4, 18.8);
        canvas.drawPath(legs, stroke);
        // Petite curved front pleat hints
        canvas.drawLine(const Offset(26.0, 21.8), const Offset(25.2, 27.6), stroke);
        canvas.drawLine(const Offset(38.0, 21.8), const Offset(38.8, 27.6), stroke);
        break;

      case _GarmentKind.cardigan:
        // Cozy V-neck cardigan with plump sleeves, 3 round buttons & U-shaped pockets
        final outer = Path()
          ..moveTo(24.0, 13.8)
          ..cubicTo(17.8, 15.6, 14.0, 20.2, 12.2, 27.8)
          ..lineTo(9.8, 39.0)
          ..quadraticBezierTo(9.2, 42.0, 12.4, 42.8)
          ..lineTo(15.2, 43.2)
          ..quadraticBezierTo(18.0, 43.6, 18.6, 40.6)
          ..lineTo(20.6, 30.8)
          ..lineTo(20.4, 47.4)
          ..quadraticBezierTo(20.2, 51.6, 24.4, 51.8)
          ..lineTo(39.6, 51.8)
          ..quadraticBezierTo(43.8, 51.6, 43.6, 47.4)
          ..lineTo(43.4, 30.8)
          ..lineTo(45.4, 40.6)
          ..quadraticBezierTo(46.0, 43.6, 48.8, 43.2)
          ..lineTo(51.6, 42.8)
          ..quadraticBezierTo(54.8, 42.0, 54.2, 39.0)
          ..lineTo(51.8, 27.8)
          ..cubicTo(50.0, 20.2, 46.2, 15.6, 40.0, 13.8);
        canvas.drawPath(outer, stroke);
        // Back neck curve & deep rounded V placket
        final neck = Path()
          ..moveTo(24.0, 13.8)
          ..quadraticBezierTo(32.0, 11.4, 40.0, 13.8);
        canvas.drawPath(neck, stroke);
        final vNeck = Path()
          ..moveTo(24.0, 13.8)
          ..quadraticBezierTo(28.0, 21.6, 32.0, 29.8)
          ..quadraticBezierTo(36.0, 21.6, 40.0, 13.8);
        canvas.drawPath(vNeck, stroke);
        canvas.drawLine(const Offset(32.0, 29.8), const Offset(32.0, 51.6), stroke);
        for (final y in [33.8, 39.2, 44.6]) {
          canvas.drawCircle(Offset(29.0, y), 1.3, dot);
        }
        // Two adorable rounded U-shaped patch pockets (clear of the buttons)
        final leftPocket = Path()
          ..moveTo(22.0, 43.4)
          ..lineTo(22.0, 45.8)
          ..quadraticBezierTo(22.0, 47.8, 23.9, 47.8)
          ..quadraticBezierTo(25.8, 47.8, 25.8, 45.8)
          ..lineTo(25.8, 43.4);
        final rightPocket = Path()
          ..moveTo(38.2, 43.4)
          ..lineTo(38.2, 45.8)
          ..quadraticBezierTo(38.2, 47.8, 40.1, 47.8)
          ..quadraticBezierTo(42.0, 47.8, 42.0, 45.8)
          ..lineTo(42.0, 43.4);
        canvas.drawPath(leftPocket, stroke);
        canvas.drawPath(rightPocket, stroke);
        break;

      case _GarmentKind.shoulderBag:
        // Chic structured baguette shoulder bag with slender tall strap & buckle flap
        final strap = Path()
          ..moveTo(18.0, 29.6)
          ..cubicTo(18.6, 10.2, 45.4, 10.2, 46.0, 29.6);
        canvas.drawPath(strap, stroke);
        final body = Path()
          ..moveTo(14.8, 29.6)
          ..lineTo(49.2, 29.6)
          ..quadraticBezierTo(52.4, 29.6, 52.4, 33.4)
          ..lineTo(52.4, 42.8)
          ..cubicTo(52.4, 47.4, 48.8, 49.4, 42.8, 49.4)
          ..lineTo(21.2, 49.4)
          ..cubicTo(15.2, 49.4, 11.6, 47.4, 11.6, 42.8)
          ..lineTo(11.6, 33.4)
          ..quadraticBezierTo(11.6, 29.6, 14.8, 29.6)
          ..close();
        canvas.drawPath(body, stroke);
        // Subtle front leather strap & petite vertical buckle tab
        canvas.drawLine(const Offset(12.2, 36.6), const Offset(29.0, 36.6), stroke);
        canvas.drawLine(const Offset(35.0, 36.6), const Offset(51.8, 36.6), stroke);
        final buckle = RRect.fromRectAndRadius(
          const Rect.fromLTWH(29.0, 34.4, 6.0, 4.6),
          const Radius.circular(1.6),
        );
        canvas.drawRRect(buckle, stroke);
        break;

      case _GarmentKind.shirt:
        // Cute rounded Peter-Pan collar blouse with gently puffed 3/4 sleeves & curved hem
        final leftCollar = Path()
          ..moveTo(32.0, 17.0)
          ..cubicTo(29.0, 22.8, 21.8, 22.4, 21.4, 16.2)
          ..quadraticBezierTo(26.2, 13.0, 32.0, 17.0);
        final rightCollar = Path()
          ..moveTo(32.0, 17.0)
          ..cubicTo(35.0, 22.8, 42.2, 22.4, 42.6, 16.2)
          ..quadraticBezierTo(37.8, 13.0, 32.0, 17.0);
        canvas.drawPath(leftCollar, stroke);
        canvas.drawPath(rightCollar, stroke);
        final outer = Path()
          ..moveTo(21.4, 16.2)
          ..cubicTo(15.2, 18.6, 10.6, 25.0, 11.8, 33.2)
          ..quadraticBezierTo(12.2, 35.8, 14.8, 36.2)
          ..lineTo(18.0, 36.4)
          ..quadraticBezierTo(20.0, 36.4, 20.6, 33.8)
          ..lineTo(21.0, 30.8)
          ..lineTo(20.4, 46.8)
          ..quadraticBezierTo(20.4, 51.0, 25.8, 52.0)
          ..quadraticBezierTo(32.0, 53.0, 38.2, 52.0)
          ..quadraticBezierTo(43.6, 51.0, 43.6, 46.8)
          ..lineTo(43.0, 30.8)
          ..lineTo(43.4, 33.8)
          ..quadraticBezierTo(44.0, 36.4, 46.0, 36.4)
          ..lineTo(49.2, 36.2)
          ..quadraticBezierTo(51.8, 35.8, 52.2, 33.2)
          ..cubicTo(53.4, 25.0, 48.8, 18.6, 42.6, 16.2);
        canvas.drawPath(outer, stroke);
        // Center placket & 3 petite buttons
        canvas.drawLine(const Offset(32.0, 21.8), const Offset(32.0, 52.2), stroke);
        for (final y in [28.2, 35.8, 43.4]) {
          canvas.drawCircle(Offset(28.4, y), 1.35, dot);
        }
        break;

      case _GarmentKind.pleatedSkirt:
        // Petite high-waisted A-line pleated skirt with soft curved waistband & pleats
        final band = RRect.fromRectAndRadius(
          const Rect.fromLTWH(21.0, 14.2, 22.0, 5.6),
          const Radius.circular(2.8),
        );
        canvas.drawRRect(band, stroke);
        final skirt = Path()
          ..moveTo(21.4, 19.8)
          ..cubicTo(17.8, 29.8, 14.2, 40.0, 12.6, 47.0)
          ..quadraticBezierTo(12.2, 49.8, 15.8, 50.6)
          ..quadraticBezierTo(32.0, 53.8, 48.2, 50.6)
          ..quadraticBezierTo(51.8, 49.8, 51.4, 47.0)
          ..cubicTo(49.8, 40.0, 46.2, 29.8, 42.6, 19.8);
        canvas.drawPath(skirt, stroke);
        // 3 gently curved radiating pleat lines
        final pLeft = Path()
          ..moveTo(26.8, 20.6)
          ..quadraticBezierTo(24.0, 34.4, 22.0, 48.4);
        final pMid = Path()
          ..moveTo(32.0, 20.6)
          ..lineTo(32.0, 49.6);
        final pRight = Path()
          ..moveTo(37.2, 20.6)
          ..quadraticBezierTo(40.0, 34.4, 42.0, 48.4);
        canvas.drawPath(pLeft, stroke);
        canvas.drawPath(pMid, stroke);
        canvas.drawPath(pRight, stroke);
        break;

      case _GarmentKind.ankleBoot:
        // Cute rounded Chelsea ankle boot with pull loop, U-gusset & low block heel
        final boot = Path()
          ..moveTo(18.0, 15.0)
          ..quadraticBezierTo(24.5, 13.4, 31.4, 15.0)
          ..quadraticBezierTo(32.0, 22.8, 32.0, 30.8)
          ..cubicTo(36.2, 34.0, 43.2, 35.6, 48.4, 38.0)
          ..cubicTo(52.2, 39.8, 52.4, 44.2, 48.4, 45.2)
          ..lineTo(17.8, 45.2)
          ..quadraticBezierTo(15.0, 45.0, 15.2, 41.2)
          ..cubicTo(15.6, 32.2, 16.4, 23.0, 18.0, 15.0)
          ..close();
        canvas.drawPath(boot, stroke);
        // Tiny tidy pull loop tucked at back collar
        final tab = Path()
          ..moveTo(18.4, 14.8)
          ..quadraticBezierTo(16.8, 11.8, 18.4, 11.2)
          ..quadraticBezierTo(20.0, 10.8, 20.6, 14.2);
        canvas.drawPath(tab, stroke);
        // Rounded U-shaped Chelsea side gusset
        final gusset = Path()
          ..moveTo(21.4, 18.4)
          ..lineTo(21.4, 29.0)
          ..quadraticBezierTo(21.4, 33.4, 24.8, 33.4)
          ..quadraticBezierTo(28.2, 33.4, 28.2, 29.0)
          ..lineTo(28.2, 18.4);
        canvas.drawPath(gusset, stroke);
        // Low rounded block heel & sole
        final sole = Path()
          ..moveTo(15.8, 45.2)
          ..lineTo(15.8, 49.0)
          ..quadraticBezierTo(15.8, 51.2, 18.2, 51.2)
          ..lineTo(24.0, 51.2)
          ..quadraticBezierTo(26.0, 51.2, 26.8, 48.8)
          ..lineTo(46.8, 48.8)
          ..quadraticBezierTo(49.6, 48.8, 50.2, 45.2);
        canvas.drawPath(sole, stroke);
        break;

      case _GarmentKind.vest:
        // Chic tailored cropped waistcoat with curved armholes, soft V-neck & pocket ticks
        final outer = Path()
          ..moveTo(22.6, 13.2)
          ..quadraticBezierTo(25.2, 12.6, 26.8, 14.8)
          ..quadraticBezierTo(29.8, 22.0, 32.0, 27.6)
          ..quadraticBezierTo(34.2, 22.0, 37.2, 14.8)
          ..quadraticBezierTo(38.8, 12.6, 41.4, 13.2)
          ..quadraticBezierTo(45.2, 14.2, 45.8, 17.8)
          ..cubicTo(42.0, 23.0, 42.4, 30.2, 45.2, 34.4)
          ..lineTo(45.2, 47.0)
          ..quadraticBezierTo(45.2, 50.2, 42.0, 49.6)
          ..quadraticBezierTo(36.2, 48.0, 32.0, 51.6)
          ..quadraticBezierTo(27.8, 48.0, 22.0, 49.6)
          ..quadraticBezierTo(18.8, 50.2, 18.8, 47.0)
          ..lineTo(18.8, 34.4)
          ..cubicTo(21.6, 30.2, 22.0, 23.0, 18.2, 17.8)
          ..quadraticBezierTo(18.8, 14.2, 22.6, 13.2)
          ..close();
        canvas.drawPath(outer, stroke);
        canvas.drawLine(const Offset(32.0, 27.6), const Offset(32.0, 51.2), stroke);
        for (final y in [33.8, 39.8, 45.6]) {
          canvas.drawCircle(Offset(28.4, y), 1.35, dot);
        }
        // Subtle rounded pocket ticks
        canvas.drawLine(const Offset(21.8, 40.6), const Offset(25.2, 40.6), stroke);
        canvas.drawLine(const Offset(38.8, 40.6), const Offset(42.2, 40.6), stroke);
        break;

      case _GarmentKind.woolCoat:
        // Plush double-breasted cocoon overcoat with wide open-V lapels & 2×2 buttons
        final neck = Path()
          ..moveTo(24.6, 12.6)
          ..quadraticBezierTo(32.0, 9.2, 39.4, 12.6);
        canvas.drawPath(neck, stroke);
        final vNeck = Path()
          ..moveTo(24.6, 12.6)
          ..quadraticBezierTo(28.0, 21.8, 32.0, 29.6)
          ..quadraticBezierTo(36.0, 21.8, 39.4, 12.6);
        canvas.drawPath(vNeck, stroke);
        final leftLapel = Path()
          ..moveTo(24.6, 12.6)
          ..quadraticBezierTo(20.4, 15.6, 20.4, 20.0)
          ..quadraticBezierTo(22.8, 21.2, 23.6, 22.8)
          ..quadraticBezierTo(23.8, 26.8, 31.8, 29.8);
        final rightLapel = Path()
          ..moveTo(39.4, 12.6)
          ..quadraticBezierTo(43.6, 15.6, 43.6, 20.0)
          ..quadraticBezierTo(41.2, 21.2, 40.4, 22.8)
          ..quadraticBezierTo(40.2, 26.8, 32.2, 29.8);
        canvas.drawPath(leftLapel, stroke);
        canvas.drawPath(rightLapel, stroke);
        final leftSleeve = Path()
          ..moveTo(21.4, 15.4)
          ..quadraticBezierTo(15.2, 17.8, 13.2, 25.8)
          ..lineTo(10.8, 39.6)
          ..quadraticBezierTo(10.4, 42.4, 13.0, 42.8)
          ..lineTo(15.6, 43.2)
          ..quadraticBezierTo(17.6, 43.4, 18.2, 40.8)
          ..lineTo(20.0, 30.8);
        final rightSleeve = Path()
          ..moveTo(42.6, 15.4)
          ..quadraticBezierTo(48.8, 17.8, 50.8, 25.8)
          ..lineTo(53.2, 39.6)
          ..quadraticBezierTo(53.6, 42.4, 51.0, 42.8)
          ..lineTo(48.4, 43.2)
          ..quadraticBezierTo(46.4, 43.4, 45.8, 40.8)
          ..lineTo(44.0, 30.8);
        canvas.drawPath(leftSleeve, stroke);
        canvas.drawPath(rightSleeve, stroke);
        final cocoon = Path()
          ..moveTo(20.0, 29.0)
          ..cubicTo(17.6, 38.0, 18.4, 46.8, 20.6, 50.8)
          ..quadraticBezierTo(22.2, 53.0, 26.2, 53.2)
          ..lineTo(37.8, 53.2)
          ..quadraticBezierTo(41.8, 53.0, 43.4, 50.8)
          ..cubicTo(45.6, 46.8, 46.4, 38.0, 44.0, 29.0);
        canvas.drawPath(cocoon, stroke);
        canvas.drawLine(const Offset(32.0, 29.6), const Offset(32.0, 53.0), stroke);
        for (final y in [36.0, 43.2]) {
          canvas.drawCircle(Offset(27.0, y), 1.35, dot);
          canvas.drawCircle(Offset(37.0, y), 1.35, dot);
        }
        break;

      case _GarmentKind.wideHat:
        // Chic felt wide-brim hat with plump domed crown, curved ribbon & dainty knot
        final crown = Path()
          ..moveTo(20.6, 36.4)
          ..cubicTo(20.2, 23.0, 23.6, 17.8, 32.0, 17.8)
          ..cubicTo(40.4, 17.8, 43.8, 23.0, 43.4, 36.4);
        canvas.drawPath(crown, stroke);
        final ribbon = Path()
          ..moveTo(20.8, 31.4)
          ..quadraticBezierTo(32.0, 34.4, 43.2, 31.4);
        canvas.drawPath(ribbon, stroke);
        // Dainty small bow knot tucked cleanly inside the ribbon band
        canvas.drawCircle(const Offset(39.0, 32.0), 1.4, dot);
        final brim = Rect.fromCenter(
          center: const Offset(32.0, 38.4),
          width: 48.0,
          height: 11.4,
        );
        canvas.drawOval(brim, stroke);
        break;

      case _GarmentKind.clutch:
        // Petite plump rounded-rectangle envelope clutch with soft curved flap & clasp dot
        final body = RRect.fromRectAndRadius(
          const Rect.fromLTWH(10.8, 21.0, 42.4, 24.8),
          const Radius.circular(6.2),
        );
        canvas.drawRRect(body, stroke);
        final flap = Path()
          ..moveTo(12.2, 23.0)
          ..quadraticBezierTo(22.0, 34.0, 29.0, 36.8)
          ..quadraticBezierTo(32.0, 38.0, 35.0, 36.8)
          ..quadraticBezierTo(42.0, 34.0, 51.8, 23.0);
        canvas.drawPath(flap, stroke);
        canvas.drawCircle(const Offset(32.0, 32.0), 1.5, dot);
        break;
    }
  }

  @override
  bool shouldRepaint(covariant _GarmentLinePainter oldDelegate) =>
      oldDelegate.kind != kind || oldDelegate.color != color;
}

class _GoogleLogoPainter extends CustomPainter {
  const _GoogleLogoPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;
    final sw = s * 0.19;
    final rect = Rect.fromLTWH(sw / 2, sw / 2, s - sw, s - sw);
    Paint p(Color c) => Paint()
      ..color = c
      ..style = PaintingStyle.stroke
      ..strokeWidth = sw
      ..strokeCap = StrokeCap.butt;

    canvas.drawArc(rect, -0.58, -1.78, false, p(const Color(0xFFEA4335)));
    canvas.drawArc(rect, -2.36, -1.55, false, p(const Color(0xFFFBBC05)));
    canvas.drawArc(rect, 2.37, -1.58, false, p(const Color(0xFF34A853)));
    canvas.drawArc(rect, 0.79, -0.82, false, p(const Color(0xFF4285F4)));

    final barY = s * 0.50;
    canvas.drawLine(
      Offset(s * 0.50, barY),
      Offset(s * 0.96, barY),
      Paint()
        ..color = const Color(0xFF4285F4)
        ..style = PaintingStyle.stroke
        ..strokeWidth = sw,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
