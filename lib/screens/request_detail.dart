import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../api/api.dart';
import '../state.dart';
import '../ui/theme.dart';
import '../ui/widgets.dart';

/// One request: where it stands, what waits for the resident (an answer, a quote, a sign-off, a rating), photos and updates.
class RequestScreen extends StatefulWidget {
  const RequestScreen({super.key, required this.id});
  final String id;
  @override
  State<RequestScreen> createState() => _RequestScreenState();
}

class _RequestScreenState extends State<RequestScreen> {
  late Future<Map<String, dynamic>> _data;

  @override
  void initState() {
    super.initState();
    _data = _load();
  }

  Future<Map<String, dynamic>> _load() async {
    final s = Scope.read(context);
    // the lists (rating words, photo limit) come once and are kept
    final both = await Future.wait([s.api.get('/m/resident/requests/${widget.id}'), s.loadChoices()]);
    return both[0] as Map<String, dynamic>;
  }

  void _reload({bool changed = true}) {
    setState(() { _data = _load(); });
    if (changed) Scope.read(context).changed();
  }

  Future<void> _post(String path, Map<String, dynamic> body, String done) async {
    final s = Scope.read(context);
    final ok = await busy(context, () => s.api.post(path, body));
    if (ok != null && mounted) {
      say(context, done);
      _reload();
    }
  }

  /// Asks for a few words; null when the resident steps back. [words]: the server keeps it as a reason and wants at least three letters.
  Future<String?> _ask({required String title, required String hint, required String button, bool danger = false, bool words = false}) =>
      showModalBottomSheet<String>(
        context: context,
        isScrollControlled: true,
        showDragHandle: true,
        builder: (ctx) => _AskSheet(title: title, hint: hint, button: button, danger: danger, words: words),
      );

  Future<void> _addPhotos(int max, int have) async {
    final s = Scope.read(context);
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(leading: const Icon(Icons.photo_camera_outlined), title: const Text('Take a photo'), onTap: () => Navigator.pop(ctx, ImageSource.camera)),
          ListTile(leading: const Icon(Icons.photo_library_outlined), title: const Text('Choose from the gallery'), onTap: () => Navigator.pop(ctx, ImageSource.gallery)),
        ]),
      ),
    );
    if (source == null) return;
    final picker = ImagePicker();
    final files = <XFile>[];
    try {
      if (source == ImageSource.camera) {
        final one = await picker.pickImage(source: source, imageQuality: 75, maxWidth: 2000);
        if (one != null) files.add(one);
      } else {
        files.addAll(await picker.pickMultiImage(imageQuality: 75, maxWidth: 2000, limit: max - have));
      }
    } catch (e) {
      if (mounted) say(context, 'The photo could not be taken: $e', bad: true);
      return;
    }
    if (files.isEmpty || !mounted) return;
    final photos = [for (final f in files.take(max - have)) PhotoFile(f.name.contains('.') ? f.name : '${f.name}.jpg', await f.readAsBytes())];
    if (!mounted) return;
    final ok = await busy(context, () => s.api.upload('/m/resident/requests/${widget.id}/photos', photos));
    if (ok != null && mounted) {
      say(context, photos.length == 1 ? 'Photo added.' : '${photos.length} photos added.');
      _reload(changed: false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Map<String, dynamic>>(
      future: _data,
      builder: (context, snap) {
        final r = snap.data?['request'] as Map<String, dynamic>?;
        return Scaffold(
          appBar: AppBar(title: Text(r?['document_no'] as String? ?? 'Request')),
          body: snap.hasError
              ? ErrorView(snap.error!, onRetry: () => _reload(changed: false))
              : !snap.hasData
                  ? const Skeleton(cards: 3, height: 110, padding: EdgeInsets.fromLTRB(16, 12, 16, 0))
                  : RefreshIndicator(
                      onRefresh: () async {
                        _reload(changed: false);
                        await _data;
                      },
                      child: _body(snap.data!)),
        );
      },
    );
  }

  Widget _body(Map<String, dynamic> d) {
    final s = Scope.of(context);
    final r = d['request'] as Map<String, dynamic>;
    final can = (r['can'] as Map).cast<String, dynamic>();
    final quotes = (d['quotes'] as List).cast<Map<String, dynamic>>();
    final photos = (d['photos'] as List).cast<Map<String, dynamic>>();
    final updates = (d['updates'] as List).cast<Map<String, dynamic>>();
    final status = r['status'] as String?;
    final ended = const {'cancelled', 'rejected', 'merged'}.contains(status);
    final openQuote = quotes.where((q) => q['status'] == 'sent').firstOrNull;
    final max = (s.choices?['max_photos'] as num?)?.toInt() ?? 8;

    return ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 32), children: [
      // ---- what and where
      Text(r['title'] as String? ?? '', style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w800, height: 1.25)),
      const SizedBox(height: 8),
      Wrap(spacing: 8, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
        Tag.status(r),
        Muted([kindText(r['ticket_type'] as String?), r['unit_no'], r['area_label'], r['discipline_label']].whereType<String>().join(' · '), size: 13),
      ]),
      const SizedBox(height: 4),
      Muted('Reported ${momentText(r['created_at'])}', size: 12.5),
      const SizedBox(height: 16),
      if (!ended) _Tracker(step: (r['step'] as num?)?.toInt() ?? 1, closed: status == 'closed'),
      if (ended) NoteBox(r['closed_reason'] as String? ?? r['status_label'] as String, icon: Icons.block_rounded, fg: Palette.muted, bg: Palette.grey),
      if (r['visit_on'] != null && !const {'closed', 'awaiting_signoff'}.contains(status)) ...[
        const SizedBox(height: 12),
        NoteBox('Visit planned on ${dayText(r['visit_on'])}. The team will call before coming.', icon: Icons.event_available_rounded, fg: Palette.blue, bg: Palette.blueBg),
      ],
      if (status == 'on_hold' && r['hold_reason'] != null) ...[
        const SizedBox(height: 12),
        NoteBox('Paused: ${r['hold_reason']}', icon: Icons.pause_circle_outline_rounded, fg: Palette.amber, bg: Palette.amberBg),
      ],

      // ---- what waits for the resident
      if (can['answer'] == true) ...[
        const SectionTitle('The service desk asks'),
        _ActionCard(
          colour: Palette.coral,
          children: [
            Text(r['info_question'] as String? ?? 'Please tell us a little more.', style: const TextStyle(fontSize: 15.5, height: 1.4)),
            const SizedBox(height: 12),
            FilledButton.icon(
              key: const Key('answer'),
              icon: const Icon(Icons.reply_rounded),
              label: const Text('Answer'),
              onPressed: () async {
                final note = await _ask(title: 'Your answer', hint: 'Write your answer', button: 'Send answer');
                if (note != null) await _post('/m/resident/requests/${widget.id}/answer', {'note': note}, 'Answer sent.');
              },
            ),
            if (can['photos'] == true)
              TextButton.icon(onPressed: () => _addPhotos(max, photos.length), icon: const Icon(Icons.add_a_photo_outlined), label: const Text('Add a photo')),
          ],
        ),
      ],
      if (openQuote != null) ...[
        const SectionTitle('Quote for paid work'),
        _QuoteCard(
          q: openQuote,
          onApprove: () async {
            final ok = await showDialog<bool>(
              context: context,
              builder: (ctx) => AlertDialog(
                title: const Text('Agree to this quote?'),
                content: Text('The work costs ${money(openQuote['total_amount'])} with tax. The team plans the visit once you agree.'),
                actions: [
                  TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Not now')),
                  FilledButton(key: const Key('quote-yes'), onPressed: () => Navigator.pop(ctx, true), child: const Text('I agree')),
                ],
              ),
            );
            if (ok == true) await _post('/m/resident/quotes/${openQuote['id']}/decide', {'approve': true}, 'Thank you. The team will plan the work.');
          },
          onDecline: () async {
            final note = await _ask(title: 'Why do you not agree?', hint: 'For example: the price is high, I will get it done myself', button: 'Refuse the quote', danger: true);
            if (note != null) await _post('/m/resident/quotes/${openQuote['id']}/decide', {'approve': false, 'note': note}, 'Told the service desk.');
          },
        ),
      ],
      if (can['sign_off'] == true) ...[
        const SectionTitle('Is the work done?'),
        _ActionCard(colour: Palette.coral, children: [
          const Text('The team says the work is finished. Please check it and tell us.', style: TextStyle(fontSize: 15.5, height: 1.4)),
          const SizedBox(height: 12),
          FilledButton.icon(
            key: const Key('sign-off'),
            style: FilledButton.styleFrom(backgroundColor: Palette.green),
            icon: const Icon(Icons.check_rounded),
            label: const Text('Yes, all good'),
            onPressed: () => _post('/m/resident/requests/${widget.id}/sign-off', {}, 'Thank you. The request is completed.'),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            key: const Key('not-right'),
            icon: const Icon(Icons.undo_rounded),
            label: const Text('No, it is not right'),
            onPressed: () async {
              final note = await _ask(title: 'What is still not right?', hint: 'Tell the team what to look at again', button: 'Send back to the team', danger: true, words: true);
              if (note != null) await _post('/m/resident/requests/${widget.id}/reopen', {'note': note}, 'Sent back. The team will come again.');
            },
          ),
        ]),
      ],
      if (can['rate'] == true) ...[
        const SectionTitle('How was the work?'),
        _RateCard(tags: ((s.choices?['rating_tags'] as List?) ?? const []).cast<Map<String, dynamic>>(), onSend: (stars, tags, review) => _post(
            '/m/resident/requests/${widget.id}/rate', {'rating': stars, 'tags': tags, if (review.isNotEmpty) 'review': review}, 'Thank you for rating.')),
      ],
      if (r['rating'] != null) ...[
        const SectionTitle('Your rating'),
        Row(children: [
          for (var i = 1; i <= 5; i++) Icon(i <= (r['rating'] as num) ? Icons.star_rounded : Icons.star_outline_rounded, color: Palette.amber),
          if (r['review'] != null) ...[const SizedBox(width: 10), Expanded(child: Muted('"${r['review']}"'))],
        ]),
      ],

      // ---- what was said, photos and updates
      if ((r['description'] as String?)?.isNotEmpty == true) ...[
        const SectionTitle('What you told us'),
        Text(r['description'] as String, style: const TextStyle(fontSize: 15, height: 1.45)),
      ],
      if (r['equipment'] != null) ...[const SizedBox(height: 8), Muted('Equipment: ${r['equipment']}')],
      if (photos.isNotEmpty || can['photos'] == true) ...[
        SectionTitle('Photos',
            // With photos the grid ends in an Add tile, so the heading needs no button of its own.
            trailing: can['photos'] == true && photos.isEmpty
                ? TextButton.icon(key: const Key('add-photos'), onPressed: () => _addPhotos(max, photos.length), icon: const Icon(Icons.add_a_photo_outlined, size: 18), label: const Text('Add'))
                : null),
        if (photos.isEmpty) const Muted('No photos yet. A photo helps the team bring the right tools.'),
        if (photos.isNotEmpty)
          GridView.count(
            crossAxisCount: 3,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisSpacing: 8,
            mainAxisSpacing: 8,
            children: [
              for (final p in photos)
                Semantics(
                  button: true,
                  label: 'Photo, tap to see it larger',
                  child: InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => _PhotoView(api: s.api, fileId: p['id'] as String))),
                    child: ClipRRect(borderRadius: BorderRadius.circular(12), child: AuthImage(api: s.api, fileId: p['id'] as String)),
                  ),
                ),
              if (can['photos'] == true && photos.length < max)
                Material(
                  color: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: const BorderSide(color: Palette.line)),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () => _addPhotos(max, photos.length),
                    child: const Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                      Icon(Icons.add_a_photo_outlined, color: Palette.teal2),
                      SizedBox(height: 4),
                      Muted('Add', size: 12),
                    ]),
                  ),
                ),
            ],
          ),
      ],
      if (quotes.any((q) => q['status'] != 'sent')) ...[
        const SectionTitle('Earlier quotes'),
        for (final q in quotes.where((q) => q['status'] != 'sent'))
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Row(children: [
              Expanded(child: Text('${q['document_no']} · ${money(q['total_amount'])}')),
              Tag(q['status'] == 'approved' ? 'Agreed' : 'Refused', fg: q['status'] == 'approved' ? Palette.green : Palette.muted, bg: q['status'] == 'approved' ? Palette.greenBg : Palette.grey),
            ]),
          ),
      ],
      const SectionTitle('Updates'),
      if (updates.isEmpty) const Muted('No updates yet.'),
      for (var i = 0; i < updates.length; i++) _UpdateLine(u: updates[i], last: i == updates.length - 1),

      // ---- ways out
      if (can['reopen'] == true && status == 'closed') ...[
        const SizedBox(height: 20),
        OutlinedButton.icon(
          icon: const Icon(Icons.undo_rounded),
          label: const Text('The problem is back: send to the team again'),
          onPressed: () async {
            final note = await _ask(title: 'What is not right?', hint: 'Tell the team what happened', button: 'Send back to the team', danger: true, words: true);
            if (note != null) await _post('/m/resident/requests/${widget.id}/reopen', {'note': note}, 'Sent back. The team will come again.');
          },
        ),
      ],
      if (can['cancel'] == true) ...[
        const SizedBox(height: 20),
        TextButton.icon(
          key: const Key('withdraw'),
          style: TextButton.styleFrom(foregroundColor: Palette.red),
          icon: const Icon(Icons.close_rounded),
          label: const Text('Withdraw this request'),
          onPressed: () async {
            final note = await _ask(title: 'Withdraw this request?', hint: 'For example: fixed it myself, reported by mistake', button: 'Withdraw', danger: true, words: true);
            if (note != null) await _post('/m/resident/requests/${widget.id}/cancel', {'note': note}, 'Request withdrawn.');
          },
        ),
      ],
    ]);
  }
}

/// A few words for the service desk. With [words], the button waits for at least three letters, as the server keeps it as a reason.
class _AskSheet extends StatefulWidget {
  const _AskSheet({required this.title, required this.hint, required this.button, required this.danger, required this.words});
  final String title;
  final String hint;
  final String button;
  final bool danger;
  final bool words;
  @override
  State<_AskSheet> createState() => _AskSheetState();
}

class _AskSheetState extends State<_AskSheet> {
  final _text = TextEditingController();

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  bool get _ready => widget.words ? enoughWords(_text.text) : _text.text.trim().isNotEmpty;

  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.fromLTRB(18, 0, 18, MediaQuery.viewInsetsOf(context).bottom + 18),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(widget.title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
          const SizedBox(height: 12),
          TextField(
            key: const Key('ask'),
            controller: _text,
            autofocus: true,
            minLines: 3,
            maxLines: 6,
            maxLength: 1000,
            textCapitalization: TextCapitalization.sentences,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              hintText: widget.hint,
              helperText: widget.words && !_ready ? 'Please write it in a few words.' : null,
            ),
          ),
          const SizedBox(height: 8),
          FilledButton(
            key: const Key('ask-send'),
            style: widget.danger ? FilledButton.styleFrom(backgroundColor: Palette.coral) : null,
            onPressed: _ready ? () => Navigator.pop(context, _text.text.trim()) : null,
            child: Text(widget.button),
          ),
        ]),
      );
}

class _Tracker extends StatelessWidget {
  const _Tracker({required this.step, required this.closed});
  final int step;
  final bool closed;
  static const _names = ['Received', 'With the team', 'Work', 'Done'];
  @override
  Widget build(BuildContext context) => Card(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(10, 14, 10, 12),
          child: Row(children: [
            for (var i = 0; i < 4; i++) ...[
              Expanded(
                child: Column(children: [
                  CircleAvatar(
                    radius: 14,
                    backgroundColor: i + 1 < step || closed ? Palette.green : (i + 1 == step ? Palette.teal2 : Palette.line),
                    child: i + 1 < step || closed
                        ? const Icon(Icons.check_rounded, size: 16, color: Colors.white)
                        : Text('${i + 1}', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: i + 1 == step ? Colors.white : Palette.muted)),
                  ),
                  const SizedBox(height: 6),
                  Text(_names[i],
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 12, fontWeight: i + 1 == step ? FontWeight.w700 : FontWeight.w500, color: i + 1 <= step ? Palette.ink : Palette.muted)),
                ]),
              ),
            ],
          ]),
        ),
      );
}

class _ActionCard extends StatelessWidget {
  const _ActionCard({required this.colour, required this.children});
  final Color colour;
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => Card(
        clipBehavior: Clip.antiAlias,
        child: Container(
          decoration: BoxDecoration(border: Border(left: BorderSide(color: colour, width: 4))),
          padding: const EdgeInsets.all(14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
        ),
      );
}

class _QuoteCard extends StatelessWidget {
  const _QuoteCard({required this.q, required this.onApprove, required this.onDecline});
  final Map<String, dynamic> q;
  final VoidCallback onApprove;
  final VoidCallback onDecline;
  @override
  Widget build(BuildContext context) {
    final lines = (q['lines'] as List).cast<Map<String, dynamic>>();
    Widget sum(String k, Object? v, {bool bold = false}) => Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Row(children: [
            Expanded(child: Text(k, style: TextStyle(fontWeight: bold ? FontWeight.w800 : FontWeight.w500))),
            Text(money(v), style: TextStyle(fontWeight: bold ? FontWeight.w800 : FontWeight.w600, fontSize: bold ? 17 : 14)),
          ]),
        );
    return _ActionCard(colour: Palette.coral, children: [
      Row(children: [
        Expanded(child: Text('${q['document_no']}', style: const TextStyle(fontWeight: FontWeight.w700))),
        Muted('Valid till ${dayText(q['valid_till'])}', size: 12.5),
      ]),
      if (q['note'] != null) ...[const SizedBox(height: 6), Muted(q['note'] as String)],
      const SizedBox(height: 10),
      for (final l in lines)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 5),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(l['description'] as String? ?? ''),
                Muted('${_qty(l['qty'])} ${l['uom'] ?? ''} × ${money(l['rate'])}', size: 12),
              ]),
            ),
            Text(money(l['amount'])),
          ]),
        ),
      const Divider(height: 18),
      sum('Work', q['basic_amount']),
      sum('Tax', q['tax_amount']),
      sum('To pay', q['total_amount'], bold: true),
      const SizedBox(height: 14),
      if (q['can_decide'] == true) ...[
        FilledButton(key: const Key('quote-agree'), style: FilledButton.styleFrom(backgroundColor: Palette.green), onPressed: onApprove, child: const Text('I agree')),
        const SizedBox(height: 8),
        OutlinedButton(key: const Key('quote-refuse'), onPressed: onDecline, child: const Text('I do not agree')),
      ] else
        Muted(q['why_not'] as String? ?? 'The owner of the home decides on this quote.'),
    ]);
  }

  static String _qty(Object? v) {
    final n = v is num ? v : num.tryParse('$v') ?? 0;
    return n == n.roundToDouble() ? n.toInt().toString() : n.toString();
  }
}

class _RateCard extends StatefulWidget {
  const _RateCard({required this.tags, required this.onSend});
  final List<Map<String, dynamic>> tags;
  final Future<void> Function(int stars, List<String> tags, String review) onSend;
  @override
  State<_RateCard> createState() => _RateCardState();
}

class _RateCardState extends State<_RateCard> {
  int _stars = 0;
  final _picked = <String>{};
  final _review = TextEditingController();

  @override
  void dispose() {
    _review.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _ActionCard(colour: Palette.amber, children: [
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          for (var i = 1; i <= 5; i++)
            IconButton(
              key: Key('star-$i'),
              iconSize: 38,
              onPressed: () => setState(() => _stars = i),
              icon: Icon(i <= _stars ? Icons.star_rounded : Icons.star_outline_rounded, color: Palette.amber),
            ),
        ]),
        if (_stars > 0) ...[
          if (widget.tags.isNotEmpty)
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final t in widget.tags)
                FilterChip(
                  label: Text(t['label'] as String),
                  selected: _picked.contains(t['code']),
                  onSelected: (on) => setState(() => on ? _picked.add(t['code'] as String) : _picked.remove(t['code'])),
                ),
            ]),
          const SizedBox(height: 10),
          TextField(controller: _review, maxLines: 3, maxLength: 1000, decoration: const InputDecoration(hintText: 'Anything you would like to say (if you like)')),
          FilledButton(key: const Key('rate'), onPressed: () => widget.onSend(_stars, _picked.toList(), _review.text.trim()), child: const Text('Send rating')),
        ],
      ]);
}

class _UpdateLine extends StatelessWidget {
  const _UpdateLine({required this.u, required this.last});
  final Map<String, dynamic> u;
  final bool last;
  @override
  Widget build(BuildContext context) {
    final mine = u['from_you'] == true;
    return IntrinsicHeight(
      child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        SizedBox(
          width: 22,
          child: Column(children: [
            const SizedBox(height: 4),
            Container(width: 11, height: 11, decoration: BoxDecoration(shape: BoxShape.circle, color: mine ? Palette.coral : Palette.teal2)),
            if (!last) Expanded(child: Container(width: 2, color: Palette.line)),
          ]),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(bottom: 16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Muted('${mine ? 'You' : 'Service desk'} · ${momentText(u['occurred_at'])}', size: 12),
              const SizedBox(height: 2),
              Text(u['body'] as String? ?? '', style: const TextStyle(fontSize: 14.5, height: 1.4)),
            ]),
          ),
        ),
      ]),
    );
  }
}

class _PhotoView extends StatelessWidget {
  const _PhotoView({required this.api, required this.fileId});
  final Api api;
  final String fileId;
  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: Colors.black,
        appBar: AppBar(backgroundColor: Colors.black, foregroundColor: Colors.white),
        body: InteractiveViewer(child: Center(child: AuthImage(api: api, fileId: fileId, fit: BoxFit.contain))),
      );
}
