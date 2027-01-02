import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../../design_system/gardrop_theme.dart';
import '../../l10n/l10n_helper.dart';
import '../../providers/profile_provider.dart';
import '../../services/analytics_service.dart';
import '../../services/storage_helper.dart';

/// 3-step Atelier Archive welcome onboarding with first-time preference setup.
class WelcomeOnboardingScreen extends StatefulWidget {
  const WelcomeOnboardingScreen({super.key});

  static const _seenKey = 'ruella_onboarding_seen';

  static bool hasSeen() => readLocalValue(_seenKey) == 'true';

  static void markSeen() => writeLocalValue(_seenKey, 'true');

  @override
  State<WelcomeOnboardingScreen> createState() =>
      _WelcomeOnboardingScreenState();
}

class _WelcomeOnboardingScreenState extends State<WelcomeOnboardingScreen> {
  final _pageController = PageController();
  int _page = 0;

  @override
  void initState() {
    super.initState();
    AnalyticsService.logEvent('onboarding_started', category: 'onboarding');
    AnalyticsService.logEvent(
      'onboarding_step_viewed',
      category: 'onboarding',
      params: {'step': 0},
    );
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _finish({bool openAddItem = false, bool skipped = false}) {
    WelcomeOnboardingScreen.markSeen();
    AnalyticsService.logEvent(
      skipped ? 'onboarding_skipped' : 'onboarding_completed',
      category: 'onboarding',
      params: {'open_add_item': openAddItem, 'last_step': _page},
    );
    context.go('/wardrobe');
    if (openAddItem) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) context.push('/add');
      });
    }
  }

  void _next() {
    HapticFeedback.selectionClick();
    if (_page < 2) {
      _pageController.animateToPage(
        _page + 1,
        duration: const Duration(milliseconds: 340),
        curve: Curves.easeOutCubic,
      );
    } else {
      _finish(openAddItem: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isEspressoSlide = _page == 0;
    final topColor = isEspressoSlide
        ? GardropColors.espressoInk
        : Theme.of(context).colorScheme.onSurface;
    final mutedTop = isEspressoSlide
        ? GardropColors.espressoMuted
        : Theme.of(context).colorScheme.onSurfaceVariant;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: isEspressoSlide
          ? SystemUiOverlayStyle.light
          : (Theme.of(context).brightness == Brightness.dark
                ? SystemUiOverlayStyle.light
                : SystemUiOverlayStyle.dark),
      child: Scaffold(
        body: Stack(
          fit: StackFit.expand,
          children: [
            PageView(
              controller: _pageController,
              onPageChanged: (i) {
                setState(() => _page = i);
                AnalyticsService.logEvent(
                  'onboarding_step_viewed',
                  category: 'onboarding',
                  params: {'step': i},
                );
              },
              children: [
                _SlideOneEspresso(onNext: _next),
                _SlideTwoPreferences(onNext: _next),
                _SlideThreeKickoff(
                  onAddFirst: () => _finish(openAddItem: true),
                  onSkipToCloset: () => _finish(openAddItem: false),
                ),
              ],
            ),
            // Top hairline step indicator & Skip
            Positioned(
              top: MediaQuery.of(context).padding.top + 12,
              left: 24,
              right: 16,
              child: Row(
                children: [
                  for (var i = 0; i < 3; i++) ...[
                    if (i > 0) const SizedBox(width: 6),
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 220),
                      width: i == _page ? 28 : 14,
                      height: 2,
                      decoration: BoxDecoration(
                        color: i == _page
                            ? GardropColors.darkAccent
                            : topColor.withValues(alpha: 0.25),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ],
                  const Spacer(),
                  if (_page < 2)
                    TextButton(
                      onPressed: () => _finish(openAddItem: false, skipped: true),
                      child: Text(
                        context.l10n.commonSkip,
                        style: GardropTypography.eyebrow(
                          context,
                          fontSize: 10,
                          color: mutedTop,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SlideOneEspresso extends StatelessWidget {
  final VoidCallback onNext;

  const _SlideOneEspresso({required this.onNext});

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.of(context).padding.bottom;
    return Container(
      decoration: const BoxDecoration(color: GardropColors.espressoSurface),
      clipBehavior: Clip.hardEdge,
      child: Stack(
        fit: StackFit.expand,
        children: [
          Positioned(
            right: -46,
            bottom: 90,
            child: IgnorePointer(
              child: Opacity(
                opacity: 0.06,
                child: Image.asset(
                  'assets/branding/ruella_monogram_transparent.png',
                  width: 300,
                  height: 300,
                  fit: BoxFit.contain,
                ),
              ),
            ),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(26, 120, 26, bottom + 28),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Spacer(),
                Image.asset(
                  'assets/branding/ruella_monogram_transparent.png',
                  width: 58,
                  height: 58,
                  fit: BoxFit.contain,
                ),
                const SizedBox(height: 18),
                Text(
                  'RUELLA',
                  style: GardropTypography.eyebrow(
                    context,
                    fontSize: 10,
                    color: GardropColors.darkGold,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  context.l10n.onboardingHeroTitle,
                  style: GardropTypography.italicEditorial(
                    context,
                    fontSize: 34,
                    fontWeight: FontWeight.w400,
                    color: GardropColors.espressoInk,
                    letterSpacing: -0.5,
                  ).copyWith(height: 1.12),
                ),
                const SizedBox(height: 16),
                Container(
                  width: 32,
                  height: 1.5,
                  color: GardropColors.darkAccent,
                ),
                const SizedBox(height: 16),
                Text(
                  context.l10n.onboardingHeroBody,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: GardropColors.espressoMuted,
                    height: 1.5,
                  ),
                ),
                const Spacer(),
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: GardropColors.espressoInk,
                      foregroundColor: GardropColors.espressoSurface,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(
                          GardropRadii.button,
                        ),
                      ),
                    ),
                    onPressed: onNext,
                    child: Text(
                      context.l10n.onboardingStartBtn,
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 1.4,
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

class _SlideTwoPreferences extends StatelessWidget {
  final VoidCallback onNext;

  const _SlideTwoPreferences({required this.onNext});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final profile = context.watch<ProfileProvider>();
    final bottom = MediaQuery.of(context).padding.bottom;

    Widget choiceCard({
      required String label,
      required String subtitle,
      required bool selected,
      required VoidCallback onTap,
    }) {
      return Expanded(
        child: InkWell(
          borderRadius: BorderRadius.circular(GardropRadii.card),
          onTap: () {
            HapticFeedback.selectionClick();
            onTap();
          },
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: selected
                  ? cs.onSurface.withValues(alpha: 0.05)
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(GardropRadii.card),
              border: Border.all(
                color: selected ? cs.onSurface : cs.outlineVariant,
                width: selected ? 1.5 : 1,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: GardropTypography.editorial(
                    context,
                    fontSize: 21,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  subtitle,
                  style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Padding(
      padding: EdgeInsets.fromLTRB(26, 108, 26, bottom + 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Spacer(),
          Text(context.l10n.onboardingPrefEyebrow, style: GardropTypography.eyebrow(context)),
          const SizedBox(height: 10),
          Text(
            context.l10n.onboardingPrefTitle,
            style: GardropTypography.italicEditorial(
              context,
              fontSize: 31,
              fontWeight: FontWeight.w400,
            ).copyWith(height: 1.15),
          ),
          const SizedBox(height: 14),
          Container(width: 28, height: 1.5, color: cs.secondary),
          const SizedBox(height: 24),
          Row(
            children: [
              choiceCard(
                label: context.l10n.commonWomen,
                subtitle: context.l10n.onboardingWomenSub,
                selected: !profile.isMen,
                onTap: () {
                  profile.setGender('women').catchError((_) {});
                },
              ),
              const SizedBox(width: 12),
              choiceCard(
                label: context.l10n.commonMen,
                subtitle: context.l10n.onboardingMenSub,
                selected: profile.isMen,
                onTap: () {
                  profile.setGender('men').catchError((_) {});
                },
              ),
            ],
          ),
          const SizedBox(height: 18),
          AnimatedSize(
            duration: const Duration(milliseconds: 220),
            child: !profile.isMen
                ? Container(
                    decoration: BoxDecoration(
                      border: Border.symmetric(
                        horizontal: BorderSide(color: cs.outlineVariant),
                      ),
                    ),
                    child: SwitchListTile(
                      contentPadding: const EdgeInsets.symmetric(vertical: 4),
                      title: Text(context.l10n.onboardingHijabiTitle),
                      subtitle: Text(
                        context.l10n.onboardingHijabiSub,
                        style: tt.bodySmall?.copyWith(
                          color: cs.onSurfaceVariant,
                        ),
                      ),
                      value: profile.hijabiMode,
                      onChanged: profile.setHijabiMode,
                    ),
                  )
                : const SizedBox.shrink(),
          ),
          const Spacer(),
          SizedBox(
            width: double.infinity,
            height: 48,
            child: FilledButton(
              style: FilledButton.styleFrom(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(GardropRadii.button),
                ),
              ),
              onPressed: onNext,
              child: Text(
                context.l10n.onboardingContinueBtn,
                style: const TextStyle(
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
}

class _SlideThreeKickoff extends StatelessWidget {
  final VoidCallback onAddFirst;
  final VoidCallback onSkipToCloset;

  const _SlideThreeKickoff({
    required this.onAddFirst,
    required this.onSkipToCloset,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final bottom = MediaQuery.of(context).padding.bottom;

    Widget row(String num, String title, String sub) {
      return Container(
        padding: const EdgeInsets.symmetric(vertical: 14),
        decoration: BoxDecoration(
          border: Border(bottom: BorderSide(color: cs.outlineVariant)),
        ),
        child: Row(
          children: [
            SizedBox(
              width: 28,
              child: Text(
                num,
                style: GardropTypography.eyebrow(
                  context,
                  fontSize: 10.5,
                  color: cs.secondary,
                ),
              ),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: GardropTypography.editorial(
                      context,
                      fontSize: 17.5,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    sub,
                    style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    return Padding(
      padding: EdgeInsets.fromLTRB(26, 108, 26, bottom + 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Spacer(),
          Text(context.l10n.onboardingKickoffEyebrow, style: GardropTypography.eyebrow(context)),
          const SizedBox(height: 10),
          Text(
            context.l10n.onboardingKickoffTitle,
            style: GardropTypography.italicEditorial(
              context,
              fontSize: 30,
              fontWeight: FontWeight.w400,
            ).copyWith(height: 1.15),
          ),
          const SizedBox(height: 20),
          row(
            '01',
            context.l10n.onboardingFeat1Title,
            context.l10n.onboardingFeat1Sub,
          ),
          row(
            '02',
            context.l10n.onboardingFeat2Title,
            context.l10n.onboardingFeat2Sub,
          ),
          row(
            '03',
            context.l10n.onboardingFeat3Title,
            context.l10n.onboardingFeat3Sub,
          ),
          const Spacer(),
          SizedBox(
            width: double.infinity,
            height: 48,
            child: FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: cs.secondary,
                foregroundColor: cs.onSecondary,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(GardropRadii.button),
                ),
              ),
              onPressed: onAddFirst,
              icon: const Icon(LucideIcons.plus, size: 17),
              label: Text(context.l10n.onboardingAddFirst),
            ),
          ),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            height: 42,
            child: TextButton(
              onPressed: onSkipToCloset,
              child: Text(
                context.l10n.onboardingSkipToCloset,
                style: tt.labelLarge?.copyWith(color: cs.onSurfaceVariant),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
