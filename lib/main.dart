import 'package:flutter/material.dart';
import 'screens/home_shell.dart';
import 'screens/lock_screen.dart';
import 'state/app_store.dart';
import 'theme/app_themes.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final store = AppStore();
  await store.init();
  runApp(AyBayApp(store: store));
}

class AyBayApp extends StatelessWidget {
  final AppStore store;

  const AyBayApp({super.key, required this.store});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: store,
      builder: (context, _) {
        return MaterialApp(
          title: 'আয়-ব্যয়ের হিসাব',
          debugShowCheckedModeBanner: false,
          theme: buildAppTheme(store.activeTheme, store.activeColor),
          home: store.isLocked ? LockScreen(store: store) : HomeShell(store: store),
        );
      },
    );
  }
}
