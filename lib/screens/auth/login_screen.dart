import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../../design_system/gardrop_theme.dart';
import '../../providers/auth_provider.dart';
import '../../providers/calendar_provider.dart';
import '../../providers/custom_tags_provider.dart';
import '../../providers/outfit_provider.dart';
import '../../providers/profile_provider.dart';
import '../../providers/wardrobe_provider.dart';
import '../../services/api_service.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _userController = TextEditingController();
  final _passController = TextEditingController();
  final _urlController = TextEditingController();

  bool _obscure = true;
  bool _loading = false;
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
    _userController.dispose();
    _passController.dispose();
    _urlController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate() || _loading) return;
    FocusScope.of(context).unfocus();

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      await context.read<AuthProvider>().login(
        username: _userController.text.trim(),
        password: _passController.text,
        serverUrl: _urlController.text.trim(),
      );
      if (!mounted) return;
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
      if (mounted) setState(() => _loading = false);
    }
  }

  InputDecoration _underlineDecoration(
    BuildContext context, {
    String? hintText,
    Widget? suffixIcon,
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
      errorBorder: UnderlineInputBorder(
        borderSide: BorderSide(color: cs.error, width: 1.2),
      ),
      focusedErrorBorder: UnderlineInputBorder(
        borderSide: BorderSide(color: cs.error, width: 1.5),
      ),
      suffixIcon: suffixIcon,
      suffixIconConstraints: const BoxConstraints(minWidth: 36, minHeight: 36),
    );
  }

  // Temporary username/password sign-in block — structured so Google/Apple
  // Sign-In buttons can replace this section cleanly at commercial launch.
  Widget _buildTemporaryCredentialsForm(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;

    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('KULLANICI ADI', style: GardropTypography.eyebrow(context)),
          TextFormField(
            controller: _userController,
            textInputAction: TextInputAction.next,
            autocorrect: false,
            style: tt.bodyLarge,
            decoration: _underlineDecoration(context, hintText: 'kullanıcı'),
            validator: (v) =>
                (v == null || v.trim().isEmpty) ? 'Kullanıcı adını gir' : null,
          ),
          const SizedBox(height: 22),
          Text('ŞİFRE', style: GardropTypography.eyebrow(context)),
          TextFormField(
            controller: _passController,
            obscureText: _obscure,
            textInputAction: TextInputAction.done,
            onFieldSubmitted: (_) => _submit(),
            style: tt.bodyLarge,
            decoration: _underlineDecoration(
              context,
              hintText: '••••••••',
              suffixIcon: IconButton(
                padding: EdgeInsets.zero,
                icon: Icon(
                  _obscure ? LucideIcons.eye : LucideIcons.eyeOff,
                  size: 17,
                  color: cs.onSurfaceVariant,
                ),
                onPressed: () => setState(() => _obscure = !_obscure),
              ),
            ),
            validator: (v) => (v == null || v.isEmpty) ? 'Şifreni gir' : null,
          ),
          if (_error != null) ...[
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: cs.errorContainer.withValues(alpha: 0.7),
                borderRadius: BorderRadius.circular(GardropRadii.button),
              ),
              child: Text(
                _error!,
                style: tt.bodySmall?.copyWith(color: cs.onErrorContainer),
              ),
            ),
          ],
          const SizedBox(height: 28),
          SizedBox(
            height: 48,
            child: FilledButton(
              style: FilledButton.styleFrom(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(GardropRadii.button),
                ),
              ),
              onPressed: _loading ? null : _submit,
              child: _loading
                  ? SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: cs.onPrimary,
                      ),
                    )
                  : const Text(
                      'GİRİŞ YAP',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 1.4,
                      ),
                    ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final topInset = MediaQuery.of(context).padding.top;
    final bottomInset = MediaQuery.of(context).padding.bottom;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        body: LayoutBuilder(
          builder: (context, constraints) => SingleChildScrollView(
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: constraints.maxHeight),
              child: IntrinsicHeight(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Upper Matte Espresso Editorial Cover
                    Container(
                      height: 270 + topInset,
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
                              24,
                              topInset + 24,
                              24,
                              28,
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

                    // Lower Warm Parchment Form
                    Expanded(
                      child: Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 440),
                          child: Padding(
                            padding: EdgeInsets.fromLTRB(
                              24,
                              32,
                              24,
                              bottomInset + 18,
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                _buildTemporaryCredentialsForm(context),
                                Padding(
                                  padding: const EdgeInsets.only(top: 28),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                      AnimatedSize(
                                        duration: const Duration(
                                          milliseconds: 220,
                                        ),
                                        curve: Curves.easeOutCubic,
                                        child: _showServerUrl
                                            ? Padding(
                                                padding: const EdgeInsets.only(
                                                  bottom: 16,
                                                ),
                                                child: Column(
                                                  crossAxisAlignment:
                                                      CrossAxisAlignment.start,
                                                  children: [
                                                    Text(
                                                      'API SUNUCUSU',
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
                                                            hintText:
                                                                'https://gardrop.dyttabak.com',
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
                                        child: Row(
                                          mainAxisAlignment:
                                              MainAxisAlignment.spaceBetween,
                                          children: [
                                            GestureDetector(
                                              onTap: () => setState(
                                                () => _showServerUrl =
                                                    !_showServerUrl,
                                              ),
                                              child: Text(
                                                _showServerUrl
                                                    ? 'SUNUCU ADRESİ −'
                                                    : 'SUNUCU ADRESİ +',
                                                style:
                                                    GardropTypography.eyebrow(
                                                      context,
                                                      fontSize: 9.5,
                                                    ),
                                              ),
                                            ),
                                            Text(
                                              'RUELLA.APP',
                                              style: GardropTypography.eyebrow(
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
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
