import 'package:material_ui/material_ui.dart';

import '../state.dart';
import '../ui/theme.dart';
import '../ui/widgets.dart';

/// What happened lately on the resident's requests. Opening this page marks the updates as read.
class UpdatesTab extends StatefulWidget {
  const UpdatesTab({super.key, required this.onOpen, required this.active});
  final void Function(String id) onOpen;
  final bool active;
  @override
  State<UpdatesTab> createState() => _UpdatesTabState();
}

class _UpdatesTabState extends State<UpdatesTab> {
  Future<List<Map<String, dynamic>>>? _rows;
  int _seen = -1;
  bool _wasActive = false;

  Future<List<Map<String, dynamic>>> _load(AppState s) async {
    final r = await s.api.get('/m/resident/updates') as Map<String, dynamic>;
    final rows = (r['updates'] as List).cast<Map<String, dynamic>>();
    if (rows.any((u) => u['is_new'] == true)) {
      await s.api.post('/m/resident/updates/seen');
      s.refreshMe().ignore();
    }
    return rows;
  }

  @override
  Widget build(BuildContext context) {
    final s = Scope.of(context);
    // loads when the page is opened, and again when something changed
    if (widget.active && (!_wasActive || _seen != s.changes)) {
      _seen = s.changes;
      _rows = _load(s);
    }
    _wasActive = widget.active;
    return SafeArea(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const Padding(padding: EdgeInsets.fromLTRB(20, 14, 20, 6), child: Text('Updates', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800))),
        Expanded(
          child: RefreshIndicator(
            onRefresh: () async {
              setState(() => _rows = _load(s));
              await _rows;
            },
            child: FutureBuilder<List<Map<String, dynamic>>>(
              future: _rows,
              builder: (context, snap) {
                if (_rows == null || (!snap.hasData && !snap.hasError)) return const Loading();
                if (snap.hasError) return ListView(children: [ErrorView(snap.error!, onRetry: () => setState(() => _rows = _load(s)))]);
                final rows = snap.data!;
                if (rows.isEmpty) {
                  return ListView(children: const [EmptyView(icon: Icons.notifications_none_rounded, title: 'No updates yet', text: 'When the team moves your request on, you see it here.')]);
                }
                return ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                  itemCount: rows.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (_, i) {
                    final u = rows[i];
                    final fresh = u['is_new'] == true;
                    return Card(
                      color: fresh ? Palette.tealSoft : null,
                      child: ListTile(
                        onTap: () => widget.onOpen(u['ticket_id'] as String),
                        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                        leading: CircleAvatar(
                          backgroundColor: u['from_you'] == true ? Palette.redBg : Palette.tealSoft,
                          child: Icon(u['from_you'] == true ? Icons.person_rounded : Icons.support_agent_rounded, color: u['from_you'] == true ? Palette.coral : Palette.teal, size: 20),
                        ),
                        title: Text(u['body'] as String? ?? '', maxLines: 3, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 14.5, fontWeight: fresh ? FontWeight.w700 : FontWeight.w500)),
                        subtitle: Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Muted('${u['document_no']} · ${u['title']} · ${momentText(u['occurred_at'])}', size: 12),
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ),
      ]),
    );
  }
}
