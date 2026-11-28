import 'package:flutter/material.dart';

import '../core/app_state.dart';
import 'apps_page.dart';
import 'installer_page.dart';
import 'settings_page.dart';

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> with WidgetsBindingObserver {
  int _index = 0;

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

  /// Rafraîchit la liste au retour (installation / désinstallation externe).
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      AppScope.read(context).loadApps();
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    return PopScope(
      canPop: !(s.selecting && _index == 0),
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && s.selecting) s.clearSelection();
      },
      child: Scaffold(
        extendBody: false,
        body: IndexedStack(
          index: _index,
          children: const [AppsPage(), InstallerPage(), SettingsPage()],
        ),
        bottomNavigationBar: NavigationBar(
          selectedIndex: _index,
          animationDuration: const Duration(milliseconds: 400),
          onDestinationSelected: (i) => setState(() => _index = i),
          destinations: [
            NavigationDestination(
              icon: const Icon(Icons.apps_outlined),
              selectedIcon: const Icon(Icons.apps_rounded),
              label: s.tr('tab_apps'),
            ),
            NavigationDestination(
              icon: const Icon(Icons.download_for_offline_outlined),
              selectedIcon: const Icon(Icons.download_for_offline_rounded),
              label: s.tr('tab_installer'),
            ),
            NavigationDestination(
              icon: const Icon(Icons.tune_outlined),
              selectedIcon: const Icon(Icons.tune_rounded),
              label: s.tr('tab_settings'),
            ),
          ],
        ),
      ),
    );
  }
}
