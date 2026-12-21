import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import 'constants/theme.dart';
import 'providers/calendar_provider.dart';
import 'providers/wardrobe_provider.dart';
import 'providers/outfit_provider.dart';
import 'providers/custom_tags_provider.dart';
import 'providers/profile_provider.dart';
import 'screens/home_screen.dart';
import 'screens/wardrobe/wardrobe_screen.dart';
import 'screens/outfits/outfits_screen.dart';
import 'screens/stats/stats_screen.dart';
import 'screens/settings/settings_screen.dart';
import 'screens/add_item/add_item_screen.dart';
import 'services/database_service.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await dotenv.load(fileName: '.env');
  await DatabaseService.initialize();
  runApp(const GardropApp());
}

final _router = GoRouter(
  routes: [
    ShellRoute(
      builder: (context, state, child) => HomeShell(child: child),
      routes: [
        GoRoute(path: '/', redirect: (_, _a) => '/wardrobe'),
        GoRoute(path: '/wardrobe', builder: (_, _a) => const WardrobeScreen()),
        GoRoute(path: '/outfits', builder: (_, _a) => const OutfitsScreen()),
        GoRoute(path: '/stats', builder: (_, _a) => const StatsScreen()),
        GoRoute(path: '/settings', builder: (_, _a) => const SettingsScreen()),
      ],
    ),
    GoRoute(path: '/add', builder: (_, _a) => const AddItemScreen()),
  ],
);

class GardropApp extends StatelessWidget {
  const GardropApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => WardrobeProvider()..loadItems()),
        ChangeNotifierProvider(create: (_) => OutfitProvider()..loadOutfits()),
        ChangeNotifierProvider(create: (_) => CalendarProvider()..loadEntries()),
        ChangeNotifierProvider(create: (_) => CustomTagsProvider()..load()),
        ChangeNotifierProvider(create: (_) => ProfileProvider()..load()),
      ],
      child: MaterialApp.router(
        title: 'Gardırop',
        debugShowCheckedModeBanner: false,
        theme: catppuccinLatteTheme(),
        darkTheme: catppuccinMochaTheme(),
        themeMode: ThemeMode.system,
        routerConfig: _router,
      ),
    );
  }
}
