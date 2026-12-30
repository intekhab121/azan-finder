import 'dart:async';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'app/l10n/app_localizations.dart';
import 'app/providers/app_providers.dart';
import 'app/theme/app_theme.dart';
import 'core/config/supabase_config.dart';
import 'core/services/fcm_push_service.dart';
import 'core/widgets/announcement_feed_widgets.dart';
import 'features/auth/auth_screen.dart';
import 'features/community/community_screen.dart';
import 'features/home/home_screen.dart';
import 'features/permissions/permissions_setup_screen.dart';
import 'features/profile/profile_screen.dart';
import 'features/skills/skills_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    await Firebase.initializeApp();
    FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);
    await FcmPushService.instance.initialize();
  } catch (_) {
    // Graceful skip in test or non-Firebase environments.
  }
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
    final hasEntered = session.user != null ||
        (session.isGuestBrowsing && session.hasLoggedInOnce);
    final needsPermissions =
        session.user != null && !session.permissionsPrompted;

    Widget homeWidget;
    if (session.isLoading) {
      homeWidget = const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    } else if (!hasEntered) {
      homeWidget = const AuthScreen();
    } else if (needsPermissions) {
      homeWidget = const PermissionsSetupScreen();
    } else {
      homeWidget = const MainNavigationShell();
    }

    return MaterialApp(
      title: 'Majlis',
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
      home: homeWidget,
    );
  }
}

class MainNavigationShell extends ConsumerStatefulWidget {
  const MainNavigationShell({super.key});

  @override
  ConsumerState<MainNavigationShell> createState() =>
      _MainNavigationShellState();
}

class _MainNavigationShellState extends ConsumerState<MainNavigationShell> {
  static const _shareChannel = MethodChannel('com.smartmasjid/share');
  int _tabIndex = 0;

  @override
  void initState() {
    super.initState();
    _shareChannel.setMethodCallHandler((call) async {
      if (call.method == 'onDeepLink' && call.arguments is String) {
        await _handleSharedLink(call.arguments as String);
      }
    });
    FcmPushService.instance.bindNavigation((routeTarget, announcementId) {
      if (!mounted) return;
      if (routeTarget == 'academic') {
        setState(() => _tabIndex = 1);
      } else if (announcementId.isNotEmpty) {
        unawaited(_openAnnouncementById(announcementId));
      } else {
        setState(() => _tabIndex = 2);
      }
    });
    unawaited(_checkInitialShareLink());
  }

  Future<void> _checkInitialShareLink() async {
    try {
      final link =
          await _shareChannel.invokeMethod<String>('getInitialShareLink');
      if (link != null && link.isNotEmpty) {
        await _handleSharedLink(link);
      }
    } catch (_) {}
  }

  Future<void> _openAnnouncementById(String postId) async {
    if (!mounted || postId.isEmpty) return;
    setState(() => _tabIndex = 2);
    try {
      final feed = await ref
          .read(repositoryProvider)
          .getAnnouncementsFeed(limit: 50);
      final match = feed.where((a) => a.announcementId == postId).firstOrNull;
      if (match != null && mounted) {
        showAnnouncementDetailDialog(context, match);
      }
    } catch (_) {}
  }

  Future<void> _handleSharedLink(String rawLink) async {
    final uri = Uri.tryParse(rawLink.trim());
    if (uri == null || !mounted) return;
    String? postId = uri.queryParameters['id'] ?? uri.queryParameters['post'];
    if ((postId == null || postId.isEmpty) && uri.pathSegments.isNotEmpty) {
      postId = uri.pathSegments.last;
    }
    if (postId == null || postId.isEmpty) return;
    await _openAnnouncementById(postId);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final screens = [
      HomeScreen(
        onOpenAcademic: () => setState(() => _tabIndex = 1),
        onOpenCommunity: () => setState(() => _tabIndex = 2),
        onOpenProfile: () => setState(() => _tabIndex = 3),
        onOpenSettings: () => setState(() => _tabIndex = 3),
      ),
      const SkillsScreen(embeddedInTab: true),
      const CommunityScreen(),
      const ProfileScreen(),
    ];

    return PopScope(
      canPop: _tabIndex == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _tabIndex != 0) {
          setState(() => _tabIndex = 0);
        }
      },
      child: Scaffold(
        backgroundColor: AppColors.canvas,
        body: IndexedStack(
          index: _tabIndex,
          children: [
            for (var i = 0; i < screens.length; i++)
              TickerMode(enabled: _tabIndex == i, child: screens[i]),
          ],
        ),
        bottomNavigationBar: _FloatingAndalusianNavBar(
          selectedIndex: _tabIndex,
          onSelect: (i) => setState(() => _tabIndex = i),
          items: [
            (
              icon: Icons.home_outlined,
              selectedIcon: Icons.home_rounded,
              label: l10n.t('navHome'),
            ),
            (
              icon: Icons.school_outlined,
              selectedIcon: Icons.school_rounded,
              label: l10n.t('navAcademic'),
            ),
            (
              icon: Icons.groups_outlined,
              selectedIcon: Icons.groups_rounded,
              label: l10n.t('navCommunity'),
            ),
            (
              icon: Icons.person_outline,
              selectedIcon: Icons.person_rounded,
              label: l10n.t('navProfile'),
            ),
          ],
        ),
      ),
    );
  }
}

class _FloatingAndalusianNavBar extends StatelessWidget {
  final int selectedIndex;
  final ValueChanged<int> onSelect;
  final List<({IconData icon, IconData selectedIcon, String label})> items;

  const _FloatingAndalusianNavBar({
    required this.selectedIndex,
    required this.onSelect,
    required this.items,
  });

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Container(
        margin: const EdgeInsets.fromLTRB(16, 4, 16, 12),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(32),
          border: Border.all(
            color: AppColors.softBorder.withValues(alpha: 0.9),
          ),
          boxShadow: [
            BoxShadow(
              color: AppColors.primaryDeep.withValues(alpha: 0.12),
              blurRadius: 20,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            for (var i = 0; i < items.length; i++)
              Expanded(
                child: InkWell(
                  borderRadius: BorderRadius.circular(24),
                  onTap: () => onSelect(i),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 220),
                    curve: Curves.easeOutCubic,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: i == selectedIndex
                          ? AppColors.primarySage
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(24),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          i == selectedIndex
                              ? items[i].selectedIcon
                              : items[i].icon,
                          size: 21,
                          color: i == selectedIndex
                              ? Colors.white
                              : AppColors.textSecondary,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          items[i].label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: i == selectedIndex
                                ? FontWeight.w700
                                : FontWeight.w600,
                            color: i == selectedIndex
                                ? Colors.white
                                : AppColors.textSecondary,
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
    );
  }
}
