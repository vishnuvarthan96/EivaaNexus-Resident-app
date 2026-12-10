import 'package:material_ui/material_ui.dart';

import '../state.dart';
import '../ui/widgets.dart';

/// All requests of the resident's homes: the open ones, and the finished ones.
class RequestsTab extends StatefulWidget {
  const RequestsTab({super.key, required this.onOpen, required this.onRaise});
  final void Function(String id) onOpen;
  final VoidCallback onRaise;
  @override
  State<RequestsTab> createState() => _RequestsTabState();
}

class _RequestsTabState extends State<RequestsTab> {
  String _view = 'open';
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
    return SafeArea(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const Padding(padding: EdgeInsets.fromLTRB(20, 14, 20, 10), child: Text('My requests', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800))),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: SegmentedButton<String>(
            segments: const [ButtonSegment(value: 'open', label: Text('Open')), ButtonSegment(value: 'closed', label: Text('Finished'))],
            selected: {_view},
            showSelectedIcon: false,
            onSelectionChanged: (v) => setState(() {
              _view = v.first;
              _rows = _load(s);
            }),
          ),
        ),
        const SizedBox(height: 8),
        Expanded(
          child: RefreshIndicator(
            onRefresh: () async {
              setState(() => _rows = _load(s));
              await _rows;
            },
            child: FutureBuilder<List<Map<String, dynamic>>>(
              future: _rows,
              builder: (context, snap) {
                if (snap.hasError) return ListView(children: [ErrorView(snap.error!, onRetry: () => setState(() => _rows = _load(s)))]);
                if (!snap.hasData) return const Loading();
                final rows = snap.data!;
                if (rows.isEmpty) {
                  return ListView(children: [
                    _view == 'open'
                        ? const EmptyView(icon: Icons.assignment_turned_in_outlined, title: 'No open requests', text: 'Everything you reported is finished.')
                        : const EmptyView(icon: Icons.history_rounded, title: 'Nothing finished yet', text: 'Finished and withdrawn requests are kept here.'),
                    if (_view == 'open') Center(child: OutlinedButton.icon(onPressed: widget.onRaise, icon: const Icon(Icons.add_rounded), label: const Text('Report a problem'))),
                  ]);
                }
                final many = s.homes.length > 1;
                return ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                  itemCount: rows.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (_, i) => RequestTile(rows[i], showHome: many, onTap: () => widget.onOpen(rows[i]['id'] as String)),
                );
              },
            ),
          ),
        ),
      ]),
    );
  }
}
