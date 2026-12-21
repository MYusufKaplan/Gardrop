import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';

class HomeShell extends StatelessWidget {
  final Widget child;
  const HomeShell({super.key, required this.child});

  static const _mobileRoutes = ['/wardrobe', '/outfits', '/add', '/stats', '/settings'];
  static const _railRoutes = ['/wardrobe', '/outfits', '/stats', '/settings'];

  int _mobileIndexFromLocation(String location) {
    if (location.startsWith('/outfits')) return 1;
    if (location.startsWith('/stats')) return 3;
    if (location.startsWith('/settings')) return 4;
    return 0;
  }

  int _railIndexFromLocation(String location) {
    if (location.startsWith('/outfits')) return 1;
    if (location.startsWith('/stats')) return 2;
    if (location.startsWith('/settings')) return 3;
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
            body: child,
            bottomNavigationBar: NavigationBar(
              selectedIndex: _mobileIndexFromLocation(location),
              onDestinationSelected: (index) {
                if (index == 2) {
                  context.push('/add');
                  return;
                }
                context.go(_mobileRoutes[index]);
              },
              destinations: const [
                NavigationDestination(
                  icon: Icon(LucideIcons.shirt),
                  label: 'Gardırop',
                ),
                NavigationDestination(
                  icon: Icon(LucideIcons.sparkles),
                  label: 'Kombinler',
                ),
                NavigationDestination(
                  icon: Icon(LucideIcons.plusCircle, size: 32),
                  label: 'Ekle',
                ),
                NavigationDestination(
                  icon: Icon(LucideIcons.barChart2),
                  label: 'İstatistik',
                ),
                NavigationDestination(
                  icon: Icon(LucideIcons.settings),
                  label: 'Ayarlar',
                ),
              ],
            ),
          );
        }

        return Scaffold(
          body: Row(
            children: [
              NavigationRail(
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
                          Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: Theme.of(
                                context,
                              ).colorScheme.primary.withValues(alpha: 0.16),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Icon(
                              LucideIcons.shirt,
                              color: Theme.of(context).colorScheme.primary,
                              size: 22,
                            ),
                          ),
                          if (isExtended) ...[
                            const SizedBox(width: 10),
                            Text(
                              'Gardırop',
                              style: Theme.of(context).textTheme.titleMedium
                                  ?.copyWith(fontWeight: FontWeight.bold),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 16),
                      if (isExtended)
                        SizedBox(
                          width: 182,
                          child: FilledButton.icon(
                            onPressed: () => context.push('/add'),
                            icon: const Icon(LucideIcons.plus, size: 18),
                            label: const Text('Kıyafet Ekle'),
                          ),
                        )
                      else
                        FloatingActionButton.small(
                          elevation: 0,
                          onPressed: () => context.push('/add'),
                          tooltip: 'Kıyafet Ekle',
                          child: const Icon(LucideIcons.plus),
                        ),
                    ],
                  ),
                ),
                destinations: const [
                  NavigationRailDestination(
                    icon: Icon(LucideIcons.shirt),
                    label: Text('Gardırop'),
                  ),
                  NavigationRailDestination(
                    icon: Icon(LucideIcons.sparkles),
                    label: Text('Kombinler'),
                  ),
                  NavigationRailDestination(
                    icon: Icon(LucideIcons.barChart2),
                    label: Text('İstatistik'),
                  ),
                  NavigationRailDestination(
                    icon: Icon(LucideIcons.settings),
                    label: Text('Ayarlar'),
                  ),
                ],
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
