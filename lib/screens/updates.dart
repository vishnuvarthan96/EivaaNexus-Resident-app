import 'package:material_ui/material_ui.dart';

import '../state.dart';
import '../ui/theme.dart';
import '../ui/widgets.dart';

/// What happened lately on the resident's requests, newest first and grouped by day. Opening this page marks the updates as read.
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
      // marked as read on the server; this page still shows them as new till it loads again
      s.api.post('/m/resident/updates/seen').then((_) => s.refreshMe()).ignore();
    }
    return rows;
  }

  /// One heading per day, then that day's updates.
  static List<Object> _grouped(List<Map<String, dynamic>> rows) {
    final out = <Object>[];
    String? last;
    for (final u in rows) {
      final d = parseDate(u['occurred_at']);
      final h = d == null ? 'Earlier' : dayHeading(d);
      if (h != last) {
        out.add(h);
        last = h;
      }
      out.add(u);
    }
    return out;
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
        const PageTitle('Updates'),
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
                if (_rows == null || !snap.hasData) return ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 24), children: const [Skeleton(cards: 5, height: 80)]);
                final rows = snap.data!;
                if (rows.isEmpty) {
                  return ListView(children: const [EmptyView(icon: Icons.notifications_none_rounded, title: 'No updates yet', text: 'When the team moves your request on, you see it here.')]);
                }
                final items = _grouped(rows);
                return ListView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                  itemCount: items.length,
                  itemBuilder: (_, i) {
                    final item = items[i];
                    if (item is String) {
                      return Padding(
                        padding: EdgeInsets.fromLTRB(4, i == 0 ? 2 : 16, 4, 8),
                        child: Text(item, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: Palette.muted, letterSpacing: 0.2)),
                      );
                    }
                    return Padding(padding: const EdgeInsets.only(bottom: 8), child: _UpdateCard(item as Map<String, dynamic>, onTap: () => widget.onOpen(item['ticket_id'] as String)));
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

class _UpdateCard extends StatelessWidget {
  const _UpdateCard(this.u, {required this.onTap});
  final Map<String, dynamic> u;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final fresh = u['is_new'] == true;
    final mine = u['from_you'] == true;
    return Card(
      color: fresh ? const Color(0xFFF2FAF9) : null,
      shape: fresh ? RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: const BorderSide(color: Palette.tealMist)) : null,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 10, 12),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            CircleAvatar(
              radius: 18,
              backgroundColor: mine ? Palette.redBg : Palette.tealSoft,
              child: Icon(mine ? Icons.person_rounded : Icons.support_agent_rounded, color: mine ? Palette.coral : Palette.teal, size: 19),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Expanded(child: Muted('${u['document_no']} · ${u['title']}', size: 12, maxLines: 1)),
                  const SizedBox(width: 6),
                  Muted(timeText(u['occurred_at']), size: 12),
                ]),
                const SizedBox(height: 3),
                Text(u['body'] as String? ?? '',
                    maxLines: 3, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 14.5, height: 1.35, fontWeight: fresh ? FontWeight.w700 : FontWeight.w500)),
              ]),
            ),
            if (fresh) ...[
              const SizedBox(width: 6),
              Container(width: 9, height: 9, margin: const EdgeInsets.only(top: 4), decoration: const BoxDecoration(color: Palette.coral, shape: BoxShape.circle)),
            ],
          ]),
        ),
      ),
    );
  }
}
