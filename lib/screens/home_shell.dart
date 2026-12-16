import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../services/cloud_sync_service.dart';
import '../services/update_manager.dart';
import '../state/app_store.dart';
import '../theme/app_themes.dart';
import '../widgets/add_entry_sheet.dart';
import '../widgets/update_dialog.dart';
import 'dashboard_screen.dart';
import 'dues_screen.dart';
import 'login_screen.dart';
import 'savings_assets_screen.dart';
import 'settings_screen.dart';

class HomeShell extends StatefulWidget {
  final AppStore store;

  const HomeShell({super.key, required this.store});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> with WidgetsBindingObserver {
  int _tabIndex = 0;
  bool _privacyHide = false;
  DateTime? _lastBackPressed;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    Future.delayed(const Duration(seconds: 2), () {
      UpdateManager.instance.checkForUpdate(widget.store.githubRepo, silent: true);
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive || state == AppLifecycleState.paused) {
      setState(() => _privacyHide = true);
      if (widget.store.stealthMode && !widget.store.hideBalances) {
        widget.store.toggleHideBalances();
      }
      if (widget.store.pinHash.isNotEmpty) {
        widget.store.lockApp();
      }
    } else if (state == AppLifecycleState.resumed) {
      setState(() => _privacyHide = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = widget.store;
    final isDark = isDarkThemeMode(store.activeTheme);
    final updater = UpdateManager.instance;
    final cloud = CloudSyncService.instance;
    final titles = const ['আয়-ব্যয়ের হিসাব', 'ধার-দেনা', 'সঞ্চয় ও সম্পদ', 'সেটিংস'];
    final pages = [
      DashboardScreen(store: store, onSelectTab: (i) => setState(() => _tabIndex = i)),
      DuesScreen(store: store),
      SavingsAssetsScreen(store: store),
      SettingsScreen(store: store),
    ];

    Widget scaffold = AppBackground(
      themeMode: store.activeTheme,
      accentKey: store.activeColor,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          scrolledUnderElevation: 0,
          leadingWidth: 50,
          leading: Padding(
            padding: const EdgeInsets.only(left: 14),
            child: Center(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: Image.asset('assets/icon/app_icon.png', width: 30, height: 30),
              ),
            ),
          ),
          title: Text(titles[_tabIndex], style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17.5)),
          actions: [
            // ক্লাউড সিঙ্ক / Google লগইন বাটন
            AnimatedBuilder(
              animation: cloud,
              builder: (_, __) {
                if (cloud.isSignedIn) {
                  return IconButton(
                    tooltip: cloud.statusMessage,
                    onPressed: () {
                      setState(() => _tabIndex = 3);
                    },
                    icon: Icon(
                      cloud.syncStatus == 'syncing'
                          ? Icons.cloud_sync_rounded
                          : cloud.syncStatus == 'error'
                              ? Icons.cloud_off_rounded
                              : Icons.cloud_done_rounded,
                      size: 21,
                      color: cloud.syncStatus == 'synced'
                          ? const Color(0xFF10B981)
                          : (cloud.syncStatus == 'error' ? Colors.amber : null),
                    ),
                  );
                }
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  child: InkWell(
                    onTap: () => Navigator.push(context, fastSlideRoute(LoginScreen(store: store, isModal: true))),
                    borderRadius: BorderRadius.circular(16),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                      decoration: BoxDecoration(
                        color: accentColorFor(store.activeColor).withAlpha(32),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.login_rounded, size: 14, color: accentColorFor(store.activeColor)),
                          const SizedBox(width: 4),
                          Text(
                            'লগইন',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w800,
                              color: accentColorFor(store.activeColor),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
            // স্মার্ট ইন-অ্যাপ আপডেট আইকন
            AnimatedBuilder(
              animation: updater,
              builder: (_, __) => IconButton(
                tooltip: 'আপডেট চেক করুন',
                onPressed: () async {
                  if (updater.hasUpdate || updater.isDownloading) {
                    showInAppUpdateDialog(context);
                  } else {
                    await updater.checkForUpdate(store.githubRepo, silent: false);
                    if (context.mounted) showInAppUpdateDialog(context);
                  }
                },
                icon: Badge(
                  isLabelVisible: updater.hasUpdate,
                  child: Icon(
                    updater.isDownloading ? Icons.downloading_rounded : Icons.system_update_rounded,
                    size: 21,
                  ),
                ),
              ),
            ),
          ],
        ),
        body: IndexedStack(index: _tabIndex, children: pages),
        floatingActionButton: _tabIndex == 0
            ? FloatingActionButton(
                onPressed: () {
                  HapticFeedback.lightImpact();
                  showAddEntryBottomSheet(context, store);
                },
                shape: const CircleBorder(),
                child: const Icon(Icons.add, size: 28),
              )
            : null,
        bottomNavigationBar: Padding(
          padding: const EdgeInsets.fromLTRB(14, 0, 14, 10),
          child: Container(
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF111827).withAlpha(242) : Colors.white.withAlpha(242),
              borderRadius: BorderRadius.circular(24),
              border: Border.all(
                color: isDark ? Colors.white.withAlpha(24) : Colors.black.withAlpha(14),
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withAlpha(isDark ? 85 : 18),
                  blurRadius: 14,
                  offset: const Offset(0, 5),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(24),
              child: NavigationBar(
                height: 60,
                backgroundColor: Colors.transparent,
                elevation: 0,
                selectedIndex: _tabIndex,
                onDestinationSelected: (i) {
                  HapticFeedback.selectionClick();
                  setState(() => _tabIndex = i);
                },
                destinations: const [
                  NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home_rounded), label: 'হোম'),
                  NavigationDestination(icon: Icon(Icons.people_outline), selectedIcon: Icon(Icons.people_rounded), label: 'ধার-দেনা'),
                  NavigationDestination(icon: Icon(Icons.savings_outlined), selectedIcon: Icon(Icons.savings_rounded), label: 'সঞ্চয়'),
                  NavigationDestination(icon: Icon(Icons.settings_outlined), selectedIcon: Icon(Icons.settings_rounded), label: 'সেটিংস'),
                ],
              ),
            ),
          ),
        ),
      ),
    );

    if (_privacyHide) {
      return Stack(
        children: [
          scaffold,
          Positioned.fill(
            child: Container(
              color: const Color(0xFF060A14).withAlpha(235),
              child: const Center(
                child: Icon(Icons.lock_outline_rounded, size: 54, color: Colors.white54),
              ),
            ),
          ),
        ],
      );
    }
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (_tabIndex != 0) {
          setState(() => _tabIndex = 0);
          return;
        }
        final now = DateTime.now();
        if (_lastBackPressed == null || now.difference(_lastBackPressed!) > const Duration(seconds: 2)) {
          _lastBackPressed = now;
          ScaffoldMessenger.of(context)
            ..hideCurrentSnackBar()
            ..showSnackBar(
              const SnackBar(
                content: Text('অ্যাপ থেকে বের হতে আবার ব্যাক চাপুন'),
                duration: Duration(seconds: 2),
                behavior: SnackBarBehavior.floating,
              ),
            );
        } else {
          SystemNavigator.pop();
        }
      },
      child: scaffold,
    );
  }
}
