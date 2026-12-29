import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../design_system/gardrop_theme.dart';
import '../../providers/auth_provider.dart';
import '../../providers/calendar_provider.dart';
import '../../providers/custom_tags_provider.dart';
import '../../providers/outfit_provider.dart';
import '../../providers/profile_provider.dart';
import '../../providers/wardrobe_provider.dart';
import '../../services/api_service.dart';
import '../../services/legal_urls.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _urlController = TextEditingController();

  String? _busyProvider; // 'google' | 'apple'
  bool _showServerUrl = false;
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

  InputDecoration _underlineDecoration(
    BuildContext context, {
    String? hintText,
  }) {
    final cs = Theme.of(context).colorScheme;
    return InputDecoration(
      filled: false,
      hintText: hintText,
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(vertical: 12),
      border: UnderlineInputBorder(
        borderSide: BorderSide(color: cs.outlineVariant, width: 1),
      ),
      enabledBorder: UnderlineInputBorder(
        borderSide: BorderSide(color: cs.outlineVariant, width: 1),
      ),
      focusedBorder: UnderlineInputBorder(
        borderSide: BorderSide(color: cs.onSurface, width: 1.5),
      ),
    );
  }

  Widget _buildSocialAuthSection(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final busy = _busyProvider != null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('ATELIER GİRİŞİ', style: GardropTypography.eyebrow(context)),
        const SizedBox(height: 10),
        Text(
          'Dolabına tek dokunuşla, parolasız bağlan.',
          style: tt.bodyMedium?.copyWith(
            color: cs.onSurfaceVariant,
            height: 1.45,
          ),
        ),
        const SizedBox(height: 28),

        // Apple Sign-In (iOS / macOS — Apple HIG compliant styling)
        if (_showAppleButton) ...[
          SizedBox(
            height: 50,
            child: FilledButton(
              key: const ValueKey('apple_signin_button'),
              style: FilledButton.styleFrom(
                backgroundColor:
                    isDark ? Colors.white : const Color(0xFF1A1918),
                foregroundColor:
                    isDark ? const Color(0xFF1A1918) : const Color(0xFFFAF8F4),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(GardropRadii.button),
                ),
              ),
              onPressed: busy ? null : () => _signIn('apple'),
              child: _busyProvider == 'apple'
                  ? SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: isDark
                            ? const Color(0xFF1A1918)
                            : const Color(0xFFFAF8F4),
                      ),
                    )
                  : const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.apple, size: 21),
                        SizedBox(width: 10),
                        Text(
                          'Apple ile Devam Et',
                          style: TextStyle(
                            fontSize: 14.5,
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
          height: 50,
          child: OutlinedButton(
            key: const ValueKey('google_signin_button'),
            style: OutlinedButton.styleFrom(
              backgroundColor:
                  isDark ? cs.surfaceContainerHigh : Colors.white,
              foregroundColor: cs.onSurface,
              side: BorderSide(color: cs.outlineVariant, width: 1.2),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(GardropRadii.button),
              ),
            ),
            onPressed: busy ? null : () => _signIn('google'),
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
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const _GoogleGMark(),
                      const SizedBox(width: 12),
                      Text(
                        'Google ile Devam Et',
                        style: TextStyle(
                          fontSize: 14.5,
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
          const SizedBox(height: 18),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: cs.errorContainer.withValues(alpha: 0.72),
              borderRadius: BorderRadius.circular(GardropRadii.button),
            ),
            child: Text(
              _error!,
              style: tt.bodySmall?.copyWith(color: cs.onErrorContainer),
            ),
          ),
        ],

        const SizedBox(height: 22),
        Text(
          'Devam ederek Gizlilik Politikası ve Kullanım Koşulları\'nı kabul etmiş olursun.',
          textAlign: TextAlign.center,
          style: tt.labelSmall?.copyWith(
            color: cs.onSurfaceVariant,
            height: 1.5,
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final viewPadding = MediaQuery.paddingOf(context);
    final topInset = viewPadding.top;
    final bottomInset = viewPadding.bottom;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        body: LayoutBuilder(
          builder: (context, constraints) => SingleChildScrollView(
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: constraints.maxHeight),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                    // Upper Matte Espresso Editorial Cover
                    Container(
                      height: 248 + topInset,
                      decoration: const BoxDecoration(
                        color: GardropColors.espressoSurface,
                      ),
                      clipBehavior: Clip.hardEdge,
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          Positioned(
                            right: -28,
                            bottom: -44,
                            child: IgnorePointer(
                              child: Opacity(
                                opacity: 0.06,
                                child: Image.asset(
                                  'assets/branding/ruella_monogram_transparent.png',
                                  width: 230,
                                  height: 230,
                                  fit: BoxFit.contain,
                                ),
                              ),
                            ),
                          ),
                          Padding(
                            padding: EdgeInsets.fromLTRB(
                              24 + viewPadding.left,
                              topInset + 24,
                              24 + viewPadding.right,
                              24,
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisAlignment: MainAxisAlignment.end,
                              children: [
                                Image.asset(
                                  'assets/branding/ruella_monogram_transparent.png',
                                  width: 44,
                                  height: 44,
                                  fit: BoxFit.contain,
                                ),
                                const SizedBox(height: 10),
                                Text(
                                  'Ruella',
                                  style: GardropTypography.editorial(
                                    context,
                                    fontSize: 40,
                                    fontWeight: FontWeight.w500,
                                    color: GardropColors.espressoInk,
                                    letterSpacing: -0.6,
                                  ).copyWith(height: 1.0),
                                ),
                                const SizedBox(height: 12),
                                Container(
                                  width: 28,
                                  height: 1.5,
                                  color: GardropColors.darkAccent,
                                ),
                                const SizedBox(height: 10),
                                Text(
                                  'Sakin dolabın, dürüst stil arkadaşın',
                                  style: GardropTypography.italicEditorial(
                                    context,
                                    fontSize: 15.5,
                                    fontWeight: FontWeight.w400,
                                    color: GardropColors.espressoInk.withValues(
                                      alpha: 0.78,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),

                    // Lower Warm Parchment Social Auth Section
                    Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 440),
                        child: Padding(
                          padding: EdgeInsets.fromLTRB(
                            24 + viewPadding.left,
                            28,
                            24 + viewPadding.right,
                            bottomInset + 18,
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              _buildSocialAuthSection(context),
                              Padding(
                                padding: const EdgeInsets.only(top: 28),
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    if (kDebugMode)
                                      AnimatedSize(
                                        duration: const Duration(
                                          milliseconds: 220,
                                        ),
                                        curve: Curves.easeOutCubic,
                                        child: _showServerUrl
                                            ? Padding(
                                                padding:
                                                    const EdgeInsets.only(
                                                      bottom: 16,
                                                    ),
                                                child: Column(
                                                  crossAxisAlignment:
                                                      CrossAxisAlignment
                                                          .start,
                                                  children: [
                                                    Text(
                                                      'API SUNUCUSU (DEBUG)',
                                                      style:
                                                          GardropTypography.eyebrow(
                                                            context,
                                                          ),
                                                    ),
                                                    TextFormField(
                                                      controller:
                                                          _urlController,
                                                      keyboardType:
                                                          TextInputType.url,
                                                      autocorrect: false,
                                                      decoration:
                                                          _underlineDecoration(
                                                            context,
                                                            hintText: ApiService
                                                                .defaultMobileBaseUrl,
                                                          ),
                                                    ),
                                                  ],
                                                ),
                                              )
                                            : const SizedBox.shrink(),
                                      ),
                                    Container(
                                      padding: const EdgeInsets.only(top: 14),
                                      decoration: BoxDecoration(
                                        border: Border(
                                          top: BorderSide(
                                            color: cs.outlineVariant,
                                            width: 1,
                                          ),
                                        ),
                                      ),
                                      child: Wrap(
                                        alignment:
                                            WrapAlignment.spaceBetween,
                                        runSpacing: 8,
                                        spacing: 12,
                                        children: [
                                          Wrap(
                                            spacing: 12,
                                            children: [
                                              GestureDetector(
                                                onTap: () => _openUrl(
                                                  LegalUrls.privacyPolicy,
                                                ),
                                                child: Text(
                                                  'Gizlilik Politikası',
                                                  style: Theme.of(context)
                                                      .textTheme
                                                      .labelSmall
                                                      ?.copyWith(
                                                        color: cs
                                                            .onSurfaceVariant,
                                                        decoration:
                                                            TextDecoration
                                                                .underline,
                                                      ),
                                                ),
                                              ),
                                              GestureDetector(
                                                onTap: () => _openUrl(
                                                  LegalUrls.termsOfService,
                                                ),
                                                child: Text(
                                                  'Kullanım Koşulları',
                                                  style: Theme.of(context)
                                                      .textTheme
                                                      .labelSmall
                                                      ?.copyWith(
                                                        color: cs
                                                            .onSurfaceVariant,
                                                        decoration:
                                                            TextDecoration
                                                                .underline,
                                                      ),
                                                ),
                                              ),
                                            ],
                                          ),
                                          if (kDebugMode)
                                            GestureDetector(
                                              onTap: () => setState(
                                                () => _showServerUrl =
                                                    !_showServerUrl,
                                              ),
                                              child: Text(
                                                _showServerUrl
                                                    ? 'SUNUCU −'
                                                    : 'SUNUCU +',
                                                style:
                                                    GardropTypography.eyebrow(
                                                      context,
                                                      fontSize: 9.5,
                                                    ),
                                              ),
                                            )
                                          else
                                            Text(
                                              'RUELLA.APP',
                                              style:
                                                  GardropTypography.eyebrow(
                                                    context,
                                                    fontSize: 9.5,
                                                    color: cs.secondary,
                                                  ),
                                            ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _GoogleGMark extends StatelessWidget {
  const _GoogleGMark();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 20,
      height: 20,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: const Color(0xFFDADCE0)),
        color: Colors.white,
      ),
      child: const Text(
        'G',
        style: TextStyle(
          fontSize: 12.5,
          fontWeight: FontWeight.w700,
          color: Color(0xFF4285F4),
          height: 1.0,
        ),
      ),
    );
  }
}
