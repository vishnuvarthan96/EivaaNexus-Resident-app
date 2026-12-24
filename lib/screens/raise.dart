import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../api/api.dart';
import '../state.dart';
import '../ui/theme.dart';
import '../ui/widgets.dart';
import 'call.dart';

/// Reporting a problem in four short steps: what kind, where, tell us, check and send.
/// There is no step for urgency or a visit time: the service desk sorts every request and fixes the visit with the resident.
class RaiseScreen extends StatefulWidget {
  const RaiseScreen({super.key});
  @override
  State<RaiseScreen> createState() => _RaiseScreenState();
}

class _RaiseScreenState extends State<RaiseScreen> {
  static const _steps = ['What kind', 'Where', 'Tell us', 'Check and send'];

  /// What the server takes (its limits for a title and a long text box).
  static const titleMax = 120, detailsMax = 1000;

  int _step = 0;
  bool _forward = true;
  late Future<Map<String, dynamic>> _choices;

  String? _unit;
  String _kind = 'complaint';
  String? _area;
  String? _discipline;
  String? _equipment;
  final _title = TextEditingController();
  final _description = TextEditingController();
  final _descriptionFocus = FocusNode();
  final _photos = <PhotoFile>[];
  String? _error;

  @override
  void initState() {
    super.initState();
    final s = Scope.read(context);
    _choices = s.loadChoices();
    if (s.homes.length == 1) _unit = s.homes.first['unit_id'] as String;
  }

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    _descriptionFocus.dispose();
    super.dispose();
  }

  /// Something was entered that would be lost by leaving.
  bool get _dirty => _title.text.trim().isNotEmpty || _description.text.trim().isNotEmpty || _photos.isNotEmpty || _area != null || _discipline != null || _equipment != null;

  String? _check() {
    switch (_step) {
      case 0:
        if (_unit == null) return 'Please choose the home.';
      case 2:
        final t = _title.text.trim();
        if (t.length < 3) return 'Please say in a few words what is wrong.';
        if (t.length > titleMax) return 'Please keep the short title within $titleMax characters.';
        if (_description.text.trim().length > detailsMax) return 'Please keep the details within $detailsMax characters.';
    }
    return null;
  }

  void _goTo(int step) {
    if (step == _step) return;
    FocusScope.of(context).unfocus();
    HapticFeedback.selectionClick();
    setState(() {
      _forward = step > _step;
      _step = step;
      _error = null;
    });
  }

  void _next() {
    final why = _check();
    if (why != null) {
      HapticFeedback.mediumImpact();
      setState(() => _error = why);
      return;
    }
    _goTo(_step + 1);
  }

  Future<void> _close() async {
    if (!_dirty || await askLeave(context, title: 'Leave without sending?', text: 'What you entered for this problem will be lost.')) {
      if (mounted) Navigator.pop(context);
    }
  }

  void _back() => _step == 0 ? _close() : _goTo(_step - 1);

  Future<void> _send() async {
    final s = Scope.read(context);
    final nav = Navigator.of(context);
    final r = await busy(
      context,
      label: 'Sending…',
      () async {
        final made = await s.api.post('/m/resident/requests', {
          'unit_id': _unit,
          'ticket_type': _kind,
          'area': ?_area,
          'discipline': ?_discipline,
          'equipment_id': ?_equipment,
          'title': _title.text.trim(),
          if (_description.text.trim().isNotEmpty) 'description': _description.text.trim(),
        }) as Map<String, dynamic>;
        String? photoTrouble;
        if (_photos.isNotEmpty) {
          try {
            await s.api.upload('/m/resident/requests/${made['id']}/photos', _photos);
          } catch (e) {
            photoTrouble = '$e';
          }
        }
        return (made, photoTrouble);
      },
      onError: (e) {
        if (mounted) setState(() => _error = '$e');
      },
    );
    if (r == null || !mounted) return;
    final (made, trouble) = r;
    say(
      context,
      trouble == null ? 'Sent. Your request number is ${made['document_no']}.' : 'Sent as ${made['document_no']}, but the photos did not go: $trouble You can add them on the request.',
      bad: trouble != null,
    );
    nav.pop(made['id'] as String);
  }

  Future<void> _addPhoto(ImageSource source, int max) async {
    final picker = ImagePicker();
    try {
      final List<XFile> picked;
      if (source == ImageSource.camera) {
        final one = await picker.pickImage(source: source, imageQuality: 75, maxWidth: 2000);
        picked = one == null ? [] : [one];
      } else {
        picked = await picker.pickMultiImage(imageQuality: 75, maxWidth: 2000, limit: max - _photos.length);
      }
      for (final f in picked.take(max - _photos.length)) {
        final name = f.name.contains('.') ? f.name : '${f.name}.jpg';
        _photos.add(PhotoFile(name, await f.readAsBytes()));
      }
      if (mounted) setState(() {});
    } catch (e) {
      if (mounted) say(context, 'The photo could not be taken: $e', bad: true);
    }
  }

  void _showPhoto(int i) => showDialog<void>(
    context: context,
    barrierColor: const Color(0xE6000000),
    builder: (ctx) => Stack(
      children: [
        Positioned.fill(
          child: InteractiveViewer(maxScale: 4, child: Center(child: Image.memory(_photos[i].bytes))),
        ),
        Positioned(
          top: MediaQuery.paddingOf(ctx).top + 8,
          right: 8,
          child: IconButton.filledTonal(tooltip: 'Close', onPressed: () => Navigator.pop(ctx), icon: const Icon(Icons.close_rounded)),
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final s = Scope.of(context);
    return PopScope(
      canPop: _step == 0 && !_dirty,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) _back();
      },
      child: Scaffold(
        appBar: AppBar(
          leading: IconButton(tooltip: _step == 0 ? 'Close' : 'Back', icon: Icon(_step == 0 ? Icons.close_rounded : Icons.arrow_back_rounded), onPressed: _back),
          title: const Text('Report a problem'),
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(46),
            child: _StepBar(step: _step, names: _steps, onBackTo: _goTo),
          ),
        ),
        body: FutureBuilder<Map<String, dynamic>>(
          future: _choices,
          builder: (context, snap) {
            if (snap.hasError) {
              return ErrorView(
                snap.error!,
                onRetry: () => setState(() {
                  _choices = s.loadChoices();
                }),
              );
            }
            if (!snap.hasData) return const Skeleton(cards: 3, height: 72, padding: EdgeInsets.fromLTRB(16, 18, 16, 0));
            final c = snap.data!;
            final pages = [_kindPage(s, c), _wherePage(c), _tellPage(c), _reviewPage(s, c)];
            return AnimatedSwitcher(
              duration: const Duration(milliseconds: 220),
              switchInCurve: Curves.easeOutCubic,
              switchOutCurve: Curves.easeInCubic,
              transitionBuilder: (child, a) => FadeTransition(
                opacity: a,
                child: SlideTransition(
                  position: Tween(begin: Offset(_forward ? 0.06 : -0.06, 0), end: Offset.zero).animate(a),
                  child: child,
                ),
              ),
              child: ListView(key: ValueKey(_step), keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag, padding: const EdgeInsets.fromLTRB(16, 4, 16, 24), children: [pages[_step]]),
            );
          },
        ),
        // what is wrong shows just above the button, where it is seen even on a long page
        bottomNavigationBar: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                AnimatedSize(
                  duration: const Duration(milliseconds: 160),
                  child: _error == null
                      ? const SizedBox(width: double.infinity)
                      : Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: NoteBox.bad(_error!, key: const Key('raise-problem')),
                        ),
                ),
                _step < 3
                    ? FilledButton(
                        key: const Key('next'),
                        onPressed: _next,
                        child: Row(mainAxisSize: MainAxisSize.min, children: [Text('Next: ${_steps[_step + 1]}'), const SizedBox(width: 8), const Icon(Icons.arrow_forward_rounded, size: 20)]),
                      )
                    : FilledButton.icon(
                        key: const Key('send'),
                        style: FilledButton.styleFrom(backgroundColor: Palette.coral),
                        onPressed: _send,
                        icon: const Icon(Icons.send_rounded),
                        label: const Text('Send to the service desk'),
                      ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _kindPage(AppState s, Map<String, dynamic> c) {
    final kinds = (c['kinds'] as List).cast<Map<String, dynamic>>();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (s.helpline != null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: EmergencyNote(number: s.helpline!),
          ),
        if (s.homes.length > 1) ...[
          const SectionTitle('Which home?'),
          for (final h in s.homes)
            _Choice(
              selected: _unit == h['unit_id'],
              title: '${h['unit_no']}${h['unit_name'] != null ? ' · ${h['unit_name']}' : ''}',
              text: h['project_name'] as String? ?? '',
              icon: Icons.home_rounded,
              onTap: () => setState(() {
                _unit = h['unit_id'] as String;
                _equipment = null;
                _error = null;
              }),
            ),
        ],
        const SectionTitle('What would you like to tell us?'),
        for (final k in kinds)
          _Choice(
            selected: _kind == k['code'],
            title: k['label'] as String,
            text: k['hint'] as String? ?? '',
            icon: switch (k['code']) {
              'complaint' => Icons.build_circle_outlined,
              'request' => Icons.event_repeat_rounded,
              _ => Icons.help_outline_rounded,
            },
            onTap: () => setState(() => _kind = k['code'] as String),
          ),
      ],
    );
  }

  Widget _wherePage(Map<String, dynamic> c) {
    final areas = (c['areas'] as List).cast<Map<String, dynamic>>();
    final disciplines = (c['disciplines'] as List).cast<Map<String, dynamic>>();
    final equipment = (c['equipment'] as List).cast<Map<String, dynamic>>().where((e) => e['unit_id'] == _unit).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionTitle('Where is it?'),
        _Chips(items: areas, value: _area, onPick: (v) => setState(() => _area = v)),
        const SectionTitle('What is it about?'),
        _Chips(items: disciplines, value: _discipline, onPick: (v) => setState(() => _discipline = v)),
        if (equipment.isNotEmpty) ...[
          const SectionTitle('Is it one of these?'),
          _Chips(
            items: [
              for (final e in equipment) {'code': e['id'], 'label': '${e['name']}${e['common'] == true ? ' (shared)' : ''}'},
            ],
            value: _equipment,
            onPick: (v) => setState(() => _equipment = v),
          ),
        ],
        const SizedBox(height: 18),
        NoteBox('Not sure? Leave it. The service desk will sort it.', icon: Icons.lightbulb_outline_rounded),
      ],
    );
  }

  Widget _tellPage(Map<String, dynamic> c) {
    final max = (c['max_photos'] as num?)?.toInt() ?? 8;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionTitle('In a few words'),
        TextField(
          key: const Key('title'),
          controller: _title,
          maxLength: titleMax,
          textCapitalization: TextCapitalization.sentences,
          textInputAction: TextInputAction.next,
          onSubmitted: (_) => _descriptionFocus.requestFocus(),
          onChanged: (_) {
            if (_error != null) setState(() => _error = null);
          },
          decoration: const InputDecoration(hintText: 'For example: Water leaking under the kitchen sink'),
        ),
        const SectionTitle('More details (if you like)'),
        TextField(
          key: const Key('description'),
          controller: _description,
          focusNode: _descriptionFocus,
          maxLines: 6,
          minLines: 3,
          maxLength: detailsMax,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(hintText: 'Since when, how often, anything you have tried, when someone is at home'),
        ),
        SectionTitle('Photos', trailing: Muted('${_photos.length} of $max', size: 12.5)),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            for (var i = 0; i < _photos.length; i++)
              Stack(
                children: [
                  Semantics(
                    label: 'Photo ${i + 1}, tap to see it larger',
                    button: true,
                    child: GestureDetector(
                      onTap: () => _showPhoto(i),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: Image.memory(_photos[i].bytes, width: 92, height: 92, fit: BoxFit.cover),
                      ),
                    ),
                  ),
                  Positioned(
                    right: 0,
                    top: 0,
                    child: IconButton(
                      tooltip: 'Remove photo',
                      visualDensity: VisualDensity.compact,
                      constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
                      padding: EdgeInsets.zero,
                      onPressed: () => setState(() => _photos.removeAt(i)),
                      icon: const CircleAvatar(
                        radius: 12,
                        backgroundColor: Color(0xAA000000),
                        child: Icon(Icons.close, size: 14, color: Colors.white),
                      ),
                    ),
                  ),
                ],
              ),
            if (_photos.length < max) ...[
              _AddPhoto(icon: Icons.photo_camera_outlined, label: 'Camera', onTap: () => _addPhoto(ImageSource.camera, max)),
              _AddPhoto(icon: Icons.photo_library_outlined, label: 'Gallery', onTap: () => _addPhoto(ImageSource.gallery, max)),
            ],
          ],
        ),
        const SizedBox(height: 10),
        const Muted('A clear photo helps the team bring the right tools and parts on the first visit.'),
      ],
    );
  }

  Widget _reviewPage(AppState s, Map<String, dynamic> c) {
    String label(String list, String? code) =>
        code == null ? 'Not chosen' : ((c[list] as List).cast<Map<String, dynamic>>().firstWhere((x) => x['code'] == code, orElse: () => {'label': code})['label'] as String);
    final home = s.homes.firstWhere((h) => h['unit_id'] == _unit, orElse: () => {});
    final eq = (c['equipment'] as List).cast<Map<String, dynamic>>().where((e) => e['id'] == _equipment).firstOrNull;
    Widget row(String k, String v) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(width: 96, child: Muted(k)),
          Expanded(
            child: Text(v, style: const TextStyle(fontWeight: FontWeight.w600, height: 1.35)),
          ),
        ],
      ),
    );
    Widget part(String title, int step, List<Widget> rows) => Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 6, 6, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    title,
                    style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5, color: Palette.teal),
                  ),
                ),
                TextButton.icon(key: Key('change-$step'), onPressed: () => _goTo(step), icon: const Icon(Icons.edit_outlined, size: 17), label: const Text('Change')),
              ],
            ),
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: Column(children: rows),
            ),
          ],
        ),
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionTitle('Please check before sending'),
        part('What kind', 0, [row('Home', '${home['unit_no'] ?? ''} · ${home['project_name'] ?? ''}'), row('Kind', kindText(_kind))]),
        const SizedBox(height: 10),
        part('Where', 1, [row('Where', label('areas', _area)), row('About', label('disciplines', _discipline)), if (eq != null) row('Equipment', eq['name'] as String)]),
        const SizedBox(height: 10),
        part('Tell us', 2, [
          row('Problem', _title.text.trim()),
          if (_description.text.trim().isNotEmpty) row('Details', _description.text.trim()),
          row('Photos', _photos.isEmpty ? 'None' : '${_photos.length}'),
          if (_photos.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: SizedBox(
                height: 64,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: _photos.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 8),
                  itemBuilder: (_, i) => GestureDetector(
                    onTap: () => _showPhoto(i),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: Image.memory(_photos[i].bytes, width: 64, height: 64, fit: BoxFit.cover),
                    ),
                  ),
                ),
              ),
            ),
        ]),
        const SizedBox(height: 14),
        const NoteBox('The service desk looks at every request, decides how soon it is needed and calls you to fix a time for the visit.'),
      ],
    );
  }
}

/// Where the resident is in the four steps. A step already done can be tapped to go back to it.
class _StepBar extends StatelessWidget {
  const _StepBar({required this.step, required this.names, required this.onBackTo});
  final int step;
  final List<String> names;
  final ValueChanged<int> onBackTo;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Step ${step + 1} of ${names.length}: ${names[step]}',
          style: const TextStyle(fontSize: 13, color: Palette.muted, fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            for (var i = 0; i < names.length; i++)
              Expanded(
                child: Semantics(
                  button: i < step,
                  label: i < step ? 'Back to ${names[i]}' : null,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: i < step ? () => onBackTo(i) : null,
                    child: Padding(
                      padding: EdgeInsets.only(right: i == names.length - 1 ? 0 : 6, top: 6, bottom: 6),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 250),
                        height: 5,
                        decoration: BoxDecoration(color: i <= step ? Palette.teal2 : Palette.line, borderRadius: BorderRadius.circular(3)),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ],
    ),
  );
}

class _Choice extends StatelessWidget {
  const _Choice({required this.selected, required this.title, required this.text, required this.icon, required this.onTap});
  final bool selected;
  final String title;
  final String text;
  final IconData icon;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Semantics(
      selected: selected,
      child: Material(
        color: selected ? Palette.tealSoft : Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: selected ? Palette.teal2 : Palette.line, width: selected ? 1.6 : 1),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: () {
            HapticFeedback.selectionClick();
            onTap();
          },
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                Icon(icon, color: selected ? Palette.teal : Palette.muted),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700)),
                      if (text.isNotEmpty) Muted(text),
                    ],
                  ),
                ),
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 150),
                  child: Icon(selected ? Icons.check_circle_rounded : Icons.circle_outlined, key: ValueKey(selected), color: selected ? Palette.teal : Palette.line),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

class _Chips extends StatelessWidget {
  const _Chips({required this.items, required this.value, required this.onPick});
  final List<Map<String, dynamic>> items;
  final String? value;
  final ValueChanged<String?> onPick;
  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 8,
    runSpacing: 8,
    children: [
      for (final i in items)
        ChoiceChip(
          label: Text(i['label'] as String),
          selected: value == i['code'],
          showCheckmark: false,
          labelStyle: TextStyle(fontWeight: value == i['code'] ? FontWeight.w700 : FontWeight.w500, color: value == i['code'] ? Palette.teal : Palette.ink),
          side: BorderSide(color: value == i['code'] ? Palette.teal2 : Palette.line),
          onSelected: (on) {
            HapticFeedback.selectionClick();
            onPick(on ? i['code'] as String : null);
          },
        ),
    ],
  );
}

class _AddPhoto extends StatelessWidget {
  const _AddPhoto({required this.icon, required this.label, required this.onTap});
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Material(
    color: Colors.white,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(12),
      side: const BorderSide(color: Palette.line),
    ),
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: SizedBox(
        width: 92,
        height: 92,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: Palette.teal2),
            const SizedBox(height: 4),
            Muted(label, size: 12),
          ],
        ),
      ),
    ),
  );
}
