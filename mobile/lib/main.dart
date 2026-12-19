import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'app/l10n/app_localizations.dart';
import 'app/providers/app_providers.dart';
import 'app/theme/app_theme.dart';
import 'core/config/supabase_config.dart';
import 'features/ai_assistant/ai_assistant_sheet.dart';
import 'features/auth/auth_screen.dart';
import 'features/community/community_screen.dart';
import 'features/discovery/explore_screen.dart';
import 'features/follow/my_masjids_screen.dart';
import 'features/home/home_screen.dart';
import 'features/profile/profile_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    await Supabase.initialize(
      url: SupabaseConfig.url,
      publishableKey: SupabaseConfig.publishableKey,
    );
  } catch (_) {
    // Fallback to local repository in automated test runs if Supabase init is skipped.
  }
  runApp(const ProviderScope(child: SmartMasjidNetworkApp()));
}

class SmartMasjidNetworkApp extends ConsumerWidget {
  const SmartMasjidNetworkApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(appSessionProvider);
    final showMainShell = session.user != null || session.isGuestBrowsing;

    return MaterialApp(
      title: 'Smart Masjid Network',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: ThemeMode.light,
      locale: session.locale,
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: session.isLoading
          ? const Scaffold(body: Center(child: CircularProgressIndicator()))
          : showMainShell
              ? const MainNavigationShell()
              : const AuthScreen(),
    );
  }
}

class MainNavigationShell extends StatefulWidget {
  const MainNavigationShell({super.key});

  @override
  State<MainNavigationShell> createState() => _MainNavigationShellState();
}

class _MainNavigationShellState extends State<MainNavigationShell> {
  int _tabIndex = 0;

  void _openAiAssistant() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (_) => const AiAssistantSheet(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final screens = [
      HomeScreen(
        onOpenExplore: () => setState(() => _tabIndex = 1),
        onOpenMyMasjids: () => setState(() => _tabIndex = 2),
        onOpenCommunity: () => setState(() => _tabIndex = 3),
        onOpenProfile: () => setState(() => _tabIndex = 4),
        onOpenAiAssistant: _openAiAssistant,
      ),
      const ExploreScreen(),
      MyMasjidsScreen(onExploreTap: () => setState(() => _tabIndex = 1)),
      const CommunityScreen(),
      const ProfileScreen(),
    ];

    return Scaffold(
      body: IndexedStack(index: _tabIndex, children: screens),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tabIndex,
        onDestinationSelected: (i) => setState(() => _tabIndex = i),
        destinations: [
          NavigationDestination(
            icon: const Icon(Icons.home_outlined),
            selectedIcon: const Icon(Icons.home_rounded),
            label: l10n.t('navHome'),
          ),
          NavigationDestination(
            icon: const Icon(Icons.explore_outlined),
            selectedIcon: const Icon(Icons.explore_rounded),
            label: l10n.t('navExplore'),
          ),
          NavigationDestination(
            icon: const Icon(Icons.mosque_outlined),
            selectedIcon: const Icon(Icons.mosque_rounded),
            label: l10n.t('navMyMasjids'),
          ),
          NavigationDestination(
            icon: const Icon(Icons.groups_outlined),
            selectedIcon: const Icon(Icons.groups_rounded),
            label: l10n.t('navCommunity'),
          ),
          NavigationDestination(
            icon: const Icon(Icons.person_outline),
            selectedIcon: const Icon(Icons.person_rounded),
            label: l10n.t('navProfile'),
          ),
        ],
      ),
    );
  }
}
