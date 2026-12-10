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

  void go(int tab) => setState(() => _tab = tab);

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
    return Scaffold(
      body: IndexedStack(index: _tab, children: pages),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (i) => i == 1 ? openRaise() : go(i),
        destinations: [
          const NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home_rounded), label: 'Home'),
          const NavigationDestination(icon: Icon(Icons.add_circle_rounded, color: Palette.coral, size: 30), label: 'Report'),
          NavigationDestination(
              icon: Badge(isLabelVisible: state.needsYou > 0, label: Text('${state.needsYou}'), child: const Icon(Icons.assignment_outlined)),
              selectedIcon: const Icon(Icons.assignment_rounded),
              label: 'Requests'),
          NavigationDestination(
              icon: Badge(isLabelVisible: state.unread > 0, label: Text('${state.unread}'), child: const Icon(Icons.notifications_none_rounded)),
              selectedIcon: const Icon(Icons.notifications_rounded),
              label: 'Updates'),
          const NavigationDestination(icon: Icon(Icons.person_outline_rounded), selectedIcon: Icon(Icons.person_rounded), label: 'My home'),
        ],
      ),
    );
  }
}
