import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../state/app_store.dart';
import '../theme/app_themes.dart';
import '../widgets/add_entry_sheet.dart';
import 'dashboard_screen.dart';
import 'dues_screen.dart';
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
  bool _privacyBlur = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive || state == AppLifecycleState.paused) {
      setState(() => _privacyBlur = true);
      if (widget.store.stealthMode && !widget.store.hideBalances) {
        widget.store.toggleHideBalances();
      }
      if (widget.store.pinHash.isNotEmpty) {
        widget.store.lockApp();
      }
    } else if (state == AppLifecycleState.resumed) {
      setState(() => _privacyBlur = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = widget.store;
    final titles = const ['আয়-ব্যয়ের হিসাব', 'ধার-দেনা', 'সঞ্চয় ও সম্পদ', 'সেটিংস'];
    final pages = [
      DashboardScreen(store: store, onSelectTab: (i) => setState(() => _tabIndex = i)),
      DuesScreen(store: store),
      SavingsAssetsScreen(store: store),
      SettingsScreen(store: store),
    ];

    Widget scaffold = AppBackground(
      themeMode: store.activeTheme,
      accent: accentColorFor(store.activeColor),
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          scrolledUnderElevation: 0,
          leadingWidth: 54,
          leading: Padding(
            padding: const EdgeInsets.only(left: 14),
            child: Center(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Image.asset('assets/icon/app_icon.png', width: 34, height: 34),
              ),
            ),
          ),
          title: Text(titles[_tabIndex], style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 18)),
          actions: [
            IconButton(
              tooltip: 'ব্যালেন্স লুকান/দেখুন',
              onPressed: store.toggleHideBalances,
              icon: Icon(store.hideBalances ? Icons.visibility_off_outlined : Icons.visibility_outlined),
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
          padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(28),
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
              child: NavigationBar(
                height: 66,
                backgroundColor: isDarkThemeMode(store.activeTheme)
                    ? const Color(0xFF0F172A).withAlpha(200)
                    : Colors.white.withAlpha(210),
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

    if (_privacyBlur) {
      return Stack(
        children: [
          scaffold,
          Positioned.fill(
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
              child: Container(color: Colors.black.withAlpha(110)),
            ),
          ),
        ],
      );
    }
    return scaffold;
  }
}
