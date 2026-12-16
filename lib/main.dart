import 'package:flutter/material.dart';
import 'screens/home_shell.dart';
import 'screens/lock_screen.dart';
import 'screens/login_screen.dart';
import 'services/cloud_sync_service.dart';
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
    final cloud = CloudSyncService.instance;
    return AnimatedBuilder(
      animation: Listenable.merge([store, cloud]),
      builder: (context, _) {
        Widget home;
        if (store.isLocked) {
          home = LockScreen(store: store);
        } else if (!cloud.isSignedIn && !store.guestModeSkippedLogin) {
          home = LoginScreen(store: store);
        } else {
          home = HomeShell(store: store);
        }

        return MaterialApp(
          title: 'আয়-ব্যয়ের হিসাব',
          debugShowCheckedModeBanner: false,
          theme: buildAppTheme(store.activeTheme, store.activeColor),
          home: home,
        );
      },
    );
  }
}
