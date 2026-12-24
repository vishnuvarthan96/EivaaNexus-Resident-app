import 'package:material_ui/material_ui.dart';

import '../state.dart';
import '../ui/theme.dart';
import '../ui/widgets.dart';

/// All requests of the resident's homes: the open ones, and the finished ones. A resident of several homes can look at one home.
class RequestsTab extends StatefulWidget {
  const RequestsTab({super.key, required this.onOpen, required this.onRaise});
  final void Function(String id) onOpen;
  final VoidCallback onRaise;
  @override
  State<RequestsTab> createState() => _RequestsTabState();
}

class _RequestsTabState extends State<RequestsTab> {
  String _view = 'open';
  String? _unit;
  Future<List<Map<String, dynamic>>>? _rows;
  int _seen = -1;

  Future<List<Map<String, dynamic>>> _load(AppState s) async {
    final r = await s.api.get('/m/resident/requests?view=$_view') as Map<String, dynamic>;
    return (r['requests'] as List).cast<Map<String, dynamic>>();
  }

  @override
  Widget build(BuildContext context) {
    final s = Scope.of(context);
    if (_seen != s.changes) {
      _seen = s.changes;
      _rows = _load(s);
    }
    final many = s.homes.length > 1;
    if (_unit != null && !s.homes.any((h) => h['unit_id'] == _unit)) _unit = null;
    return SafeArea(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const PageTitle('My requests'),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: SegmentedButton<String>(
            segments: const [
              ButtonSegment(value: 'open', label: Text('Open'), icon: Icon(Icons.pending_actions_rounded, size: 18)),
              ButtonSegment(value: 'closed', label: Text('Finished'), icon: Icon(Icons.task_alt_rounded, size: 18)),
            ],
            selected: {_view},
            showSelectedIcon: false,
            onSelectionChanged: (v) => setState(() {
              _view = v.first;
              _rows = _load(s);
            }),
          ),
        ),
        if (many)
          SizedBox(
            height: 50,
            child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.fromLTRB(16, 8, 16, 2), children: [
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ChoiceChip(label: const Text('All homes'), selected: _unit == null, showCheckmark: false, onSelected: (_) => setState(() => _unit = null)),
              ),
              for (final h in s.homes)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    avatar: const Icon(Icons.home_rounded, size: 16, color: Palette.teal),
                    label: Text('${h['unit_no']}'),
                    selected: _unit == h['unit_id'],
                    showCheckmark: false,
                    onSelected: (_) => setState(() => _unit = h['unit_id'] as String),
                  ),
                ),
            ]),
          ),
        const SizedBox(height: 6),
        Expanded(
          child: RefreshIndicator(
            onRefresh: () async {
              setState(() { _rows = _load(s); });
              await _rows;
            },
            child: FutureBuilder<List<Map<String, dynamic>>>(
              future: _rows,
              builder: (context, snap) {
                if (snap.hasError) return ListView(children: [ErrorView(snap.error!, onRetry: () => setState(() { _rows = _load(s); }))]);
                if (!snap.hasData) return ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 24), children: const [Skeleton(cards: 4)]);
                final rows = snap.data!.where((r) => _unit == null || r['unit_id'] == _unit).toList();
                if (rows.isEmpty) {
                  return ListView(children: [
                    _view == 'open'
                        ? EmptyView(
                            icon: Icons.assignment_turned_in_outlined,
                            title: 'No open requests',
                            text: 'Everything you reported is finished.',
                            action: OutlinedButton.icon(onPressed: widget.onRaise, icon: const Icon(Icons.add_rounded), label: const Text('Report a problem')),
                          )
                        : const EmptyView(icon: Icons.history_rounded, title: 'Nothing finished yet', text: 'Finished and withdrawn requests are kept here.'),
                  ]);
                }
                return ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                  itemCount: rows.length + 1,
                  separatorBuilder: (_, i) => SizedBox(height: i == 0 ? 6 : 10),
                  itemBuilder: (_, i) => i == 0
                      ? Padding(padding: const EdgeInsets.only(left: 4), child: Muted(rows.length == 1 ? 'One request' : '${rows.length} requests', size: 12.5))
                      : RequestTile(rows[i - 1], showHome: many && _unit == null, onTap: () => widget.onOpen(rows[i - 1]['id'] as String)),
                );
              },
            ),
          ),
        ),
      ]),
    );
  }
}
