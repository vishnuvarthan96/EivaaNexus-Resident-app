import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../state.dart';
import '../ui/theme.dart';
import 'home.dart';
import 'my_home.dart';
import 'raise.dart';
import 'request_detail.dart';
import 'requests.dart';
import 'updates.dart';

/// The app after sign-in: five places at the bottom. "Report" opens the steps of a new request over everything.
/// The phone's back button on another tab comes back to Home first, so the app is not left by mistake.
class Shell extends StatefulWidget {
  const Shell({super.key});
  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  int _tab = 0;

  Future<void> openRaise() async {
    final id = await Navigator.of(context).push<String>(MaterialPageRoute(fullscreenDialog: true, builder: (_) => const RaiseScreen()));
    if (id != null && mounted) {
      Scope.read(context).changed();
      openRequest(id);
    }
  }

  void openRequest(String id) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => RequestScreen(id: id)));

  void go(int tab) {
    if (tab != _tab) HapticFeedback.selectionClick();
    setState(() => _tab = tab);
  }

  @override
  Widget build(BuildContext context) {
    final state = Scope.of(context);
    final pages = [
      HomeTab(onRaise: openRaise, onOpen: openRequest, onAll: () => go(2)),
      const SizedBox.shrink(),
      RequestsTab(onOpen: openRequest, onRaise: openRaise),
      UpdatesTab(onOpen: openRequest, active: _tab == 3),
      const MyHomeTab(),
    ];
    return PopScope(
      canPop: _tab == 0,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) go(0);
      },
      child: Scaffold(
        body: IndexedStack(index: _tab, children: pages),
        bottomNavigationBar: NavigationBar(
          selectedIndex: _tab,
          onDestinationSelected: (i) => i == 1 ? openRaise() : go(i),
          destinations: [
            const NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home_rounded), label: 'Home'),
            const NavigationDestination(
                icon: _ReportIcon(), tooltip: 'Report a problem', label: 'Report'),
            NavigationDestination(
                icon: Badge(isLabelVisible: state.needsYou > 0, backgroundColor: Palette.coral, label: Text('${state.needsYou}'), child: const Icon(Icons.assignment_outlined)),
                selectedIcon: Badge(isLabelVisible: state.needsYou > 0, backgroundColor: Palette.coral, label: Text('${state.needsYou}'), child: const Icon(Icons.assignment_rounded)),
                label: 'Requests'),
            NavigationDestination(
                icon: Badge(isLabelVisible: state.unread > 0, backgroundColor: Palette.coral, label: Text('${state.unread}'), child: const Icon(Icons.notifications_none_rounded)),
                selectedIcon: const Icon(Icons.notifications_rounded),
                label: 'Updates'),
            const NavigationDestination(icon: Icon(Icons.person_outline_rounded), selectedIcon: Icon(Icons.person_rounded), label: 'My home'),
          ],
        ),
      ),
    );
  }
}

/// The coral round "+" in the middle of the bar: the one big action of the app.
class _ReportIcon extends StatelessWidget {
  const _ReportIcon();
  @override
  Widget build(BuildContext context) => Container(
        width: 40,
        height: 32,
        decoration: BoxDecoration(color: Palette.coral, borderRadius: BorderRadius.circular(12)),
        child: const Icon(Icons.add_rounded, color: Colors.white, size: 24),
      );
}
