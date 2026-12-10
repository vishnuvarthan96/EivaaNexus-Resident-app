import 'package:material_ui/material_ui.dart';

import '../state.dart';
import '../ui/theme.dart';
import '../ui/widgets.dart';

/// The first page: one big way to report a problem, then what waits for the resident and what is going on.
class HomeTab extends StatefulWidget {
  const HomeTab({super.key, required this.onRaise, required this.onOpen, required this.onAll});
  final VoidCallback onRaise;
  final void Function(String id) onOpen;
  final VoidCallback onAll;
  @override
  State<HomeTab> createState() => _HomeTabState();
}

class _HomeTabState extends State<HomeTab> {
  Future<List<Map<String, dynamic>>>? _open;
  int _seen = -1;

  Future<List<Map<String, dynamic>>> _load(AppState s) async {
    final r = await s.api.get('/m/resident/requests?view=open') as Map<String, dynamic>;
    return (r['requests'] as List).cast<Map<String, dynamic>>();
  }

  @override
  Widget build(BuildContext context) {
    final s = Scope.of(context);
    if (_seen != s.changes) {
      _seen = s.changes;
      _open = _load(s);
    }
    final name = (s.me?['resident']?['name'] as String? ?? '').split(' ').first;
    final home = s.homes.isEmpty ? null : s.homes.first;
    return SafeArea(
      child: RefreshIndicator(
        onRefresh: () async {
          setState(() => _open = _load(s));
          await Future.wait([_open!, s.refreshMe()]);
        },
        child: ListView(padding: const EdgeInsets.fromLTRB(16, 12, 16, 24), children: [
          Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(name.isEmpty ? 'Hello' : 'Hello, $name', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
                if (home != null) Muted('${home['unit_no']} · ${home['project_name']}${s.homes.length > 1 ? ' and ${s.homes.length - 1} more' : ''}'),
              ]),
            ),
            CircleAvatar(
              backgroundColor: Palette.tealSoft,
              child: Text(name.isEmpty ? '?' : name[0].toUpperCase(), style: const TextStyle(color: Palette.teal, fontWeight: FontWeight.w800)),
            ),
          ]),
          const SizedBox(height: 16),
          _Hero(onRaise: widget.onRaise, inFreeRepair: home?['in_free_repair'] == true, freeTill: home?['free_repair_until']),
          if (s.helpline != null) ...[const SizedBox(height: 12), _Helpline(s.helpline!)],
          FutureBuilder<List<Map<String, dynamic>>>(
            future: _open,
            builder: (context, snap) {
              if (snap.hasError) return Padding(padding: const EdgeInsets.only(top: 24), child: ErrorView(snap.error!, onRetry: () => setState(() => _open = _load(s))));
              if (!snap.hasData) return const Loading();
              final all = snap.data!;
              final needs = all.where((r) => r['needs_you'] == true).toList();
              final rest = all.where((r) => r['needs_you'] != true).toList();
              final many = s.homes.length > 1;
              return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                if (needs.isNotEmpty) ...[
                  const SectionTitle('Needs your attention'),
                  for (final r in needs) Padding(padding: const EdgeInsets.only(bottom: 10), child: RequestTile(r, showHome: many, onTap: () => widget.onOpen(r['id'] as String))),
                ],
                SectionTitle('Going on now', trailing: TextButton(onPressed: widget.onAll, child: const Text('All requests'))),
                if (rest.isEmpty)
                  const EmptyView(icon: Icons.check_circle_outline_rounded, title: 'Nothing open', text: 'When you report a problem, you can follow it here till it is fixed.')
                else
                  for (final r in rest.take(5)) Padding(padding: const EdgeInsets.only(bottom: 10), child: RequestTile(r, showHome: many, onTap: () => widget.onOpen(r['id'] as String))),
              ]);
            },
          ),
        ]),
      ),
    );
  }
}

class _Hero extends StatelessWidget {
  const _Hero({required this.onRaise, required this.inFreeRepair, this.freeTill});
  final VoidCallback onRaise;
  final bool inFreeRepair;
  final Object? freeTill;
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          gradient: const LinearGradient(colors: [Palette.teal, Palette.teal2], begin: Alignment.topLeft, end: Alignment.bottomRight),
          borderRadius: BorderRadius.circular(18),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Something needs fixing?', style: TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w800)),
          const SizedBox(height: 6),
          const Text('Tell us what is wrong and add a photo. The service desk takes it from there.', style: TextStyle(color: Color(0xFFCFE5E4), fontSize: 14, height: 1.35)),
          if (inFreeRepair) ...[
            const SizedBox(height: 10),
            Tag('Free repair period till ${dayText(freeTill)}', icon: Icons.verified_rounded, fg: Colors.white, bg: const Color(0x33FFFFFF)),
          ],
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              key: const Key('report'),
              style: FilledButton.styleFrom(backgroundColor: Palette.coral, foregroundColor: Colors.white),
              onPressed: onRaise,
              icon: const Icon(Icons.add_rounded),
              label: const Text('Report a problem'),
            ),
          ),
        ]),
      );
}

class _Helpline extends StatelessWidget {
  const _Helpline(this.number);
  final String number;
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: Palette.redBg, borderRadius: BorderRadius.circular(14)),
        child: Row(children: [
          const Icon(Icons.warning_amber_rounded, color: Palette.coral),
          const SizedBox(width: 10),
          Expanded(
            child: Text.rich(TextSpan(children: [
              const TextSpan(text: 'Emergency (gas, fire, flooding, no power)? ', style: TextStyle(fontWeight: FontWeight.w700)),
              const TextSpan(text: 'Please call the helpline '),
              TextSpan(text: number, style: const TextStyle(fontWeight: FontWeight.w800, color: Palette.coral)),
            ]), style: const TextStyle(fontSize: 13.5, height: 1.35)),
          ),
        ]),
      );
}
