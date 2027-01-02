import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../design_system/gardrop_theme.dart';
import '../l10n/l10n_helper.dart';
import '../providers/billing_provider.dart';
import '../services/analytics_service.dart';
import '../widgets/billing/credit_badge.dart';
import '../widgets/billing/ruella_plus_sheet.dart';
import '../widgets/quick_wear_log_sheet.dart';
import 'add_item/bulk_upload_screen.dart';
import 'outfits/create_outfit_screen.dart';
import 'wardrobe/evaluate_addition_screen.dart';

/// Opens the Warm Atelier quick-create bottom sheet from the center `+` dock button.
Future<void> showQuickCreateSheet(BuildContext context) {
  HapticFeedback.lightImpact();
  AnalyticsService.logEvent('quick_create_opened', category: 'navigation');
  final cs = Theme.of(context).colorScheme;
  final isDark = Theme.of(context).brightness == Brightness.dark;
  final wellBg = isDark
      ? GardropColors.darkStudioWell
      : GardropColors.lightStudioWell;

  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (sheetCtx) {
      Widget actionTile({
        required IconData icon,
        required String title,
        required String subtitle,
        required VoidCallback onTap,
        bool isAi = false,
        Widget? trailingBadge,
      }) {
        final iconColor = isAi ? cs.secondary : cs.onSurface;
        final badgeBg = isAi
            ? cs.secondary.withValues(alpha: 0.14)
            : wellBg;

        return Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Material(
            color: isAi
                ? cs.secondaryContainer.withValues(alpha: 0.35)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(14),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () {
                Navigator.pop(sheetCtx);
                onTap();
              },
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(GardropRadii.card),
                  border: Border.all(
                    color: isAi
                        ? cs.secondary.withValues(alpha: 0.30)
                        : cs.outlineVariant,
                    width: 1,
                  ),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        color: badgeBg,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(icon, size: 20, color: iconColor),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Flexible(
                                child: Text(
                                  title,
                                  style: Theme.of(sheetCtx)
                                      .textTheme
                                      .titleSmall
                                      ?.copyWith(color: cs.onSurface),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              if (isAi) ...[
                                const SizedBox(width: 6),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 1.5,
                                  ),
                                  decoration: BoxDecoration(
                                    color: cs.secondary.withValues(alpha: 0.16),
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Text(
                                    'AI',
                                    style: TextStyle(
                                      color: cs.secondary,
                                      fontSize: 10,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ],
                              if (trailingBadge != null) ...[
                                const SizedBox(width: 6),
                                trailingBadge,
                              ],
                            ],
                          ),
                          const SizedBox(height: 2),
                          Text(
                            subtitle,
                            style: Theme.of(sheetCtx).textTheme.bodySmall
                                ?.copyWith(color: cs.onSurfaceVariant),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                    Icon(
                      LucideIcons.chevronRight,
                      size: 16,
                      color: cs.onSurfaceVariant,
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      }

      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 2, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 0, 4, 14),
                child: Text(
                  sheetCtx.l10n.quickAddTitle,
                  style: GardropTypography.editorial(sheetCtx, fontSize: 21),
                ),
              ),
              actionTile(
                icon: LucideIcons.camera,
                title: sheetCtx.l10n.quickAddItemTitle,
                subtitle: sheetCtx.l10n.quickAddItemSub,
                onTap: () {
                  AnalyticsService.logEvent(
                    'quick_create_selected',
                    category: 'navigation',
                    params: {'action': 'add_item'},
                  );
                  context.push('/add');
                },
              ),
              actionTile(
                icon: LucideIcons.layers,
                title: sheetCtx.l10n.quickAddBulkTitle,
                subtitle: sheetCtx.l10n.quickAddBulkSub,
                trailingBadge: () {
                  final b = BillingProvider.maybeOf(context, listen: false);
                  return (b != null && !b.isPlus) ? const PlusPill() : null;
                }(),
                onTap: () {
                  AnalyticsService.logEvent(
                    'quick_create_selected',
                    category: 'navigation',
                    params: {'action': 'bulk_upload'},
                  );
                  final b = BillingProvider.maybeOf(context, listen: false);
                  if (b != null && b.isEnforced && !b.isPlus) {
                    showRuellaPlusSheet(
                      context,
                      highlightFeature: 'bulk_upload',
                    );
                    return;
                  }
                  Navigator.of(context, rootNavigator: true).push(
                    MaterialPageRoute(
                      settings: const RouteSettings(name: 'bulk_upload'),
                      builder: (_) => const BulkUploadScreen(),
                    ),
                  );
                },
              ),
              actionTile(
                icon: LucideIcons.searchCheck,
                title: sheetCtx.l10n.quickAddEvaluateTitle,
                subtitle: sheetCtx.l10n.quickAddEvaluateSub,
                isAi: true,
                onTap: () {
                  AnalyticsService.logEvent(
                    'quick_create_selected',
                    category: 'navigation',
                    params: {'action': 'evaluate_addition'},
                  );
                  Navigator.of(context, rootNavigator: true).push(
                    MaterialPageRoute(
                      settings: const RouteSettings(name: 'evaluate_addition'),
                      builder: (_) => const EvaluateAdditionScreen(),
                    ),
                  );
                },
              ),
              actionTile(
                icon: LucideIcons.sparkles,
                title: sheetCtx.l10n.quickAddOutfitTitle,
                subtitle: sheetCtx.l10n.quickAddOutfitSub,
                onTap: () {
                  AnalyticsService.logEvent(
                    'quick_create_selected',
                    category: 'navigation',
                    params: {'action': 'create_outfit'},
                  );
                  Navigator.of(context, rootNavigator: true).push(
                    MaterialPageRoute(
                      settings: const RouteSettings(name: 'create_outfit'),
                      builder: (_) => const CreateOutfitScreen(),
                    ),
                  );
                },
              ),
              actionTile(
                icon: LucideIcons.calendarCheck,
                title: sheetCtx.l10n.quickAddWearTodayTitle,
                subtitle: sheetCtx.l10n.quickAddWearTodaySub,
                onTap: () {
                  AnalyticsService.logEvent(
                    'quick_create_selected',
                    category: 'navigation',
                    params: {'action': 'wear_today'},
                  );
                  showQuickWearLogSheet(context);
                },
              ),
            ],
          ),
        ),
      );
    },
  );
}

class HomeShell extends StatelessWidget {
  final Widget child;
  const HomeShell({super.key, required this.child});

  static const _railRoutes = ['/wardrobe', '/outfits', '/stylist', '/stats'];

  int _mobileIndexFromLocation(String location) {
    if (location.startsWith('/outfits')) return 1;
    if (location.startsWith('/stylist')) return 3;
    if (location.startsWith('/stats')) return 4;
    return 0;
  }

  int _railIndexFromLocation(String location) {
    if (location.startsWith('/outfits')) return 1;
    if (location.startsWith('/stylist')) return 2;
    if (location.startsWith('/stats')) return 3;
    return 0;
  }

  @override
  Widget build(BuildContext context) {
    final location = GoRouterState.of(context).uri.toString();

    return LayoutBuilder(
      builder: (context, constraints) {
        final isDesktop = constraints.maxWidth >= 840;
        final isExtended = constraints.maxWidth >= 1120;

        if (!isDesktop) {
          return Scaffold(
            extendBody: true,
            body: child,
            bottomNavigationBar: _FloatingAtelierDock(
              selectedIndex: _mobileIndexFromLocation(location),
              onSelectRoute: (route) => context.go(route),
              onTapAdd: () => showQuickCreateSheet(context),
            ),
          );
        }

        return Scaffold(
          body: Row(
            children: [
              SafeArea(
                right: false,
                child: NavigationRail(
                  extended: isExtended,
                  minWidth: 76,
                  minExtendedWidth: 210,
                  selectedIndex: _railIndexFromLocation(location),
                  onDestinationSelected: (index) {
                    context.go(_railRoutes[index]);
                  },
                  leading: Padding(
                    padding: const EdgeInsets.fromLTRB(12, 16, 12, 20),
                    child: Column(
                      crossAxisAlignment: isExtended
                          ? CrossAxisAlignment.start
                          : CrossAxisAlignment.center,
                      children: [
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            ClipRRect(
                              borderRadius: BorderRadius.circular(10),
                              child: Image.asset(
                                'assets/branding/ruella_monogram.png',
                                width: 36,
                                height: 36,
                                fit: BoxFit.cover,
                              ),
                            ),
                            if (isExtended) ...[
                              const SizedBox(width: 10),
                              Text(
                                'Ruella',
                                style: GardropTypography.editorial(
                                  context,
                                  fontSize: 20,
                                ),
                              ),
                            ],
                          ],
                        ),
                        const SizedBox(height: 16),
                        if (isExtended)
                          SizedBox(
                            width: 182,
                            child: FilledButton.icon(
                              onPressed: () => showQuickCreateSheet(context),
                              icon: const Icon(LucideIcons.plus, size: 18),
                              label: Text(context.l10n.commonAdd),
                            ),
                          )
                        else
                          FloatingActionButton.small(
                            elevation: 0,
                            onPressed: () => showQuickCreateSheet(context),
                            tooltip: context.l10n.commonAdd,
                            child: const Icon(LucideIcons.plus),
                          ),
                      ],
                    ),
                  ),
                  trailing: Expanded(
                    child: Align(
                      alignment: Alignment.bottomCenter,
                      child: Padding(
                        padding: const EdgeInsets.only(bottom: 16),
                        child: isExtended
                            ? TextButton.icon(
                                onPressed: () => context.push('/settings'),
                                icon: const Icon(LucideIcons.settings, size: 18),
                                label: Text(context.l10n.commonSettings),
                              )
                            : IconButton(
                                onPressed: () => context.push('/settings'),
                                tooltip: context.l10n.commonSettings,
                                icon: const Icon(LucideIcons.settings),
                              ),
                      ),
                    ),
                  ),
                  destinations: [
                    NavigationRailDestination(
                      icon: const Icon(LucideIcons.shirt),
                      label: Text(context.l10n.navWardrobe),
                    ),
                    NavigationRailDestination(
                      icon: const Icon(LucideIcons.layers),
                      label: Text(context.l10n.navOutfits),
                    ),
                    NavigationRailDestination(
                      icon: const Icon(LucideIcons.sparkles),
                      label: Text(context.l10n.navStylist),
                    ),
                    NavigationRailDestination(
                      icon: const Icon(LucideIcons.barChart2),
                      label: Text(context.l10n.navStats),
                    ),
                  ],
                ),
              ),
              VerticalDivider(
                width: 1,
                thickness: 1,
                color: Theme.of(context).colorScheme.outlineVariant,
              ),
              Expanded(child: child),
            ],
          ),
        );
      },
    );
  }
}

class _FloatingAtelierDock extends StatelessWidget {
  final int selectedIndex;
  final ValueChanged<String> onSelectRoute;
  final VoidCallback onTapAdd;

  const _FloatingAtelierDock({
    required this.selectedIndex,
    required this.onSelectRoute,
    required this.onTapAdd,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final glassBg = isDark
        ? const Color(0xDD1C1916)
        : const Color(0xDEFAF8F4);
    final glassBorder = isDark
        ? Colors.white.withValues(alpha: 0.10)
        : const Color(0xFF1A1918).withValues(alpha: 0.09);

    Widget navItem({
      required int index,
      required IconData icon,
      required String label,
      required String route,
      bool isAi = false,
    }) {
      final selected = selectedIndex == index;
      final activeColor = isAi ? cs.secondary : cs.onSurface;
      final inactiveColor = isAi
          ? cs.secondary.withValues(alpha: 0.78)
          : cs.onSurfaceVariant;
      final fg = selected ? activeColor : inactiveColor;

      return Expanded(
        child: InkWell(
          onTap: () {
            if (!selected) {
              HapticFeedback.selectionClick();
              onSelectRoute(route);
            }
          },
          splashColor: Colors.transparent,
          highlightColor: Colors.transparent,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 19, color: fg),
              const SizedBox(height: 2.5),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  fontSize: 9.8,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                  color: fg,
                ),
              ),
              const SizedBox(height: 2),
              AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                width: selected ? 4 : 0,
                height: selected ? 4 : 0,
                decoration: BoxDecoration(
                  color: isAi ? cs.secondary : cs.onSurface,
                  shape: BoxShape.circle,
                ),
              ),
            ],
          ),
        ),
      );
    }

    return SafeArea(
      top: false,
      minimum: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      child: Container(
        height: 58,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(999),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: isDark ? 0.45 : 0.14),
              blurRadius: 24,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(999),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              decoration: BoxDecoration(
                color: glassBg,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: glassBorder, width: 1),
              ),
              child: Row(
                children: [
                  navItem(
                    index: 0,
                    icon: LucideIcons.shirt,
                    label: context.l10n.navWardrobe,
                    route: '/wardrobe',
                  ),
                  navItem(
                    index: 1,
                    icon: LucideIcons.layers,
                    label: context.l10n.navOutfitShort,
                    route: '/outfits',
                  ),
                  SizedBox(
                    width: 48,
                    child: Center(
                      child: Material(
                        color: cs.primary,
                        shape: const CircleBorder(),
                        clipBehavior: Clip.antiAlias,
                        child: InkWell(
                          onTap: onTapAdd,
                          child: SizedBox(
                            width: 38,
                            height: 38,
                            child: Icon(
                              LucideIcons.plus,
                              color: cs.onPrimary,
                              size: 20,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  navItem(
                    index: 3,
                    icon: LucideIcons.sparkles,
                    label: context.l10n.navStylist,
                    route: '/stylist',
                    isAi: true,
                  ),
                  navItem(
                    index: 4,
                    icon: LucideIcons.barChart2,
                    label: context.l10n.navStats,
                    route: '/stats',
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
