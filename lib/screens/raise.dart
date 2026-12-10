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
  int _step = 0;
  late Future<Map<String, dynamic>> _choices;

  String? _unit;
  String _kind = 'complaint';
  String? _area;
  String? _discipline;
  String? _equipment;
  final _title = TextEditingController();
  final _description = TextEditingController();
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
    super.dispose();
  }

  String? _check() {
    switch (_step) {
      case 0:
        if (_unit == null) return 'Please choose the home.';
      case 2:
        final t = _title.text.trim();
        if (t.length < 3) return 'Please say in a few words what is wrong.';
        if (t.length > 120) return 'Please keep the short title within 120 characters.';
    }
    return null;
  }

  void _next() {
    final why = _check();
    setState(() => _error = why);
    if (why == null) setState(() => _step++);
  }

  Future<void> _send() async {
    final s = Scope.read(context);
    final nav = Navigator.of(context);
    final r = await busy(context, () async {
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
    });
    if (r == null || !mounted) return;
    final (made, trouble) = r;
    say(context, trouble == null ? 'Sent. Your request number is ${made['document_no']}.' : 'Sent as ${made['document_no']}, but the photos did not go: $trouble You can add them on the request.',
        bad: trouble != null);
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
      setState(() {});
    } catch (e) {
      if (mounted) say(context, 'The photo could not be taken: $e', bad: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = Scope.of(context);
    return PopScope(
      canPop: _step == 0,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) setState(() => _step--);
      },
      child: Scaffold(
        appBar: AppBar(
          leading: IconButton(icon: Icon(_step == 0 ? Icons.close_rounded : Icons.arrow_back_rounded), onPressed: () => _step == 0 ? Navigator.pop(context) : setState(() => _step--)),
          title: const Text('Report a problem'),
          bottom: PreferredSize(preferredSize: const Size.fromHeight(44), child: _StepBar(step: _step, names: _steps)),
        ),
        body: FutureBuilder<Map<String, dynamic>>(
          future: _choices,
          builder: (context, snap) {
            if (snap.hasError) return ErrorView(snap.error!, onRetry: () => setState(() => _choices = s.loadChoices()));
            if (!snap.hasData) return const Loading();
            final c = snap.data!;
            final pages = [_kindPage(s, c), _wherePage(c), _tellPage(c), _reviewPage(s, c)];
            return ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 24), children: [
              pages[_step],
              if (_error != null) ...[
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(color: Palette.redBg, borderRadius: BorderRadius.circular(10)),
                  child: Text(_error!, style: const TextStyle(color: Palette.red)),
                ),
              ],
            ]);
          },
        ),
        bottomNavigationBar: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            child: _step < 3
                ? FilledButton(key: const Key('next'), onPressed: _next, child: const Text('Next'))
                : FilledButton.icon(
                    key: const Key('send'),
                    style: FilledButton.styleFrom(backgroundColor: Palette.coral),
                    onPressed: _send,
                    icon: const Icon(Icons.send_rounded),
                    label: const Text('Send to the service desk')),
          ),
        ),
      ),
    );
  }

  Widget _kindPage(AppState s, Map<String, dynamic> c) {
    final kinds = (c['kinds'] as List).cast<Map<String, dynamic>>();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (s.helpline != null) EmergencyNote(number: s.helpline!),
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
            }),
          ),
      ],
      const SectionTitle('What would you like to tell us?'),
      for (final k in kinds)
        _Choice(
          selected: _kind == k['code'],
          title: k['label'] as String,
          text: k['hint'] as String? ?? '',
          icon: switch (k['code']) { 'complaint' => Icons.build_circle_outlined, 'request' => Icons.event_repeat_rounded, _ => Icons.help_outline_rounded },
          onTap: () => setState(() => _kind = k['code'] as String),
        ),
    ]);
  }

  Widget _wherePage(Map<String, dynamic> c) {
    final areas = (c['areas'] as List).cast<Map<String, dynamic>>();
    final disciplines = (c['disciplines'] as List).cast<Map<String, dynamic>>();
    final equipment = (c['equipment'] as List).cast<Map<String, dynamic>>().where((e) => e['unit_id'] == _unit).toList();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const SectionTitle('Where is it?'),
      _Chips(items: areas, value: _area, onPick: (v) => setState(() => _area = v)),
      const SectionTitle('What is it about?'),
      _Chips(items: disciplines, value: _discipline, onPick: (v) => setState(() => _discipline = v)),
      if (equipment.isNotEmpty) ...[
        const SectionTitle('Is it one of these?'),
        _Chips(
            items: [for (final e in equipment) {'code': e['id'], 'label': '${e['name']}${e['common'] == true ? ' (shared)' : ''}'}],
            value: _equipment,
            onPick: (v) => setState(() => _equipment = v)),
      ],
      const SizedBox(height: 14),
      const Muted('Not sure? Leave it. The service desk will sort it.'),
    ]);
  }

  Widget _tellPage(Map<String, dynamic> c) {
    final max = (c['max_photos'] as num?)?.toInt() ?? 8;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const SectionTitle('In a few words'),
      TextField(
        key: const Key('title'),
        controller: _title,
        maxLength: 120,
        textCapitalization: TextCapitalization.sentences,
        decoration: const InputDecoration(hintText: 'For example: Water leaking under the kitchen sink'),
      ),
      const SectionTitle('More details (if you like)'),
      TextField(
        key: const Key('description'),
        controller: _description,
        maxLines: 5,
        minLines: 3,
        maxLength: 2000,
        textCapitalization: TextCapitalization.sentences,
        decoration: const InputDecoration(hintText: 'Since when, how often, anything you have tried, when someone is at home'),
      ),
      SectionTitle('Photos', trailing: Muted('${_photos.length} of $max', size: 12.5)),
      Wrap(spacing: 10, runSpacing: 10, children: [
        for (var i = 0; i < _photos.length; i++)
          Stack(children: [
            ClipRRect(borderRadius: BorderRadius.circular(10), child: Image.memory(_photos[i].bytes, width: 88, height: 88, fit: BoxFit.cover)),
            Positioned(
              right: 2,
              top: 2,
              child: InkWell(
                onTap: () => setState(() => _photos.removeAt(i)),
                child: const CircleAvatar(radius: 12, backgroundColor: Color(0xAA000000), child: Icon(Icons.close, size: 14, color: Colors.white)),
              ),
            ),
          ]),
        if (_photos.length < max) ...[
          _AddPhoto(icon: Icons.photo_camera_outlined, label: 'Camera', onTap: () => _addPhoto(ImageSource.camera, max)),
          _AddPhoto(icon: Icons.photo_library_outlined, label: 'Gallery', onTap: () => _addPhoto(ImageSource.gallery, max)),
        ],
      ]),
      const SizedBox(height: 8),
      const Muted('A clear photo helps the team bring the right tools and parts on the first visit.'),
    ]);
  }

  Widget _reviewPage(AppState s, Map<String, dynamic> c) {
    String label(String list, String? code) =>
        code == null ? 'Not chosen' : ((c[list] as List).cast<Map<String, dynamic>>().firstWhere((x) => x['code'] == code, orElse: () => {'label': code})['label'] as String);
    final home = s.homes.firstWhere((h) => h['unit_id'] == _unit, orElse: () => {});
    final eq = (c['equipment'] as List).cast<Map<String, dynamic>>().where((e) => e['id'] == _equipment).firstOrNull;
    Widget row(String k, String v) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 7),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            SizedBox(width: 110, child: Muted(k)),
            Expanded(child: Text(v, style: const TextStyle(fontWeight: FontWeight.w600))),
          ]),
        );
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const SectionTitle('Please check before sending'),
      Card(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(children: [
            row('Home', '${home['unit_no'] ?? ''} · ${home['project_name'] ?? ''}'),
            row('Kind', kindText(_kind)),
            row('Where', label('areas', _area)),
            row('About', label('disciplines', _discipline)),
            if (eq != null) row('Equipment', eq['name'] as String),
            row('Problem', _title.text.trim()),
            if (_description.text.trim().isNotEmpty) row('Details', _description.text.trim()),
            row('Photos', _photos.isEmpty ? 'None' : '${_photos.length}'),
          ]),
        ),
      ),
      const SizedBox(height: 14),
      Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: Palette.tealSoft, borderRadius: BorderRadius.circular(12)),
        child: const Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(Icons.info_outline_rounded, color: Palette.teal, size: 20),
          SizedBox(width: 10),
          Expanded(
              child: Text('The service desk looks at every request, decides how soon it is needed and calls you to fix a time for the visit.',
                  style: TextStyle(fontSize: 13.5, height: 1.35))),
        ]),
      ),
    ]);
  }
}

class _StepBar extends StatelessWidget {
  const _StepBar({required this.step, required this.names});
  final int step;
  final List<String> names;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Step ${step + 1} of ${names.length}: ${names[step]}', style: const TextStyle(fontSize: 13, color: Palette.muted, fontWeight: FontWeight.w600)),
          const SizedBox(height: 8),
          Row(children: [
            for (var i = 0; i < names.length; i++)
              Expanded(
                child: Container(
                  height: 5,
                  margin: EdgeInsets.only(right: i == names.length - 1 ? 0 : 6),
                  decoration: BoxDecoration(color: i <= step ? Palette.teal2 : Palette.line, borderRadius: BorderRadius.circular(3)),
                ),
              ),
          ]),
        ]),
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
        child: Material(
          color: selected ? Palette.tealSoft : Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: BorderSide(color: selected ? Palette.teal2 : Palette.line, width: selected ? 1.6 : 1)),
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(children: [
                Icon(icon, color: selected ? Palette.teal : Palette.muted),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(title, style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700)),
                    if (text.isNotEmpty) Muted(text),
                  ]),
                ),
                Icon(selected ? Icons.check_circle_rounded : Icons.circle_outlined, color: selected ? Palette.teal : Palette.line),
              ]),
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
  Widget build(BuildContext context) => Wrap(spacing: 8, runSpacing: 8, children: [
        for (final i in items)
          ChoiceChip(
            label: Text(i['label'] as String),
            selected: value == i['code'],
            showCheckmark: false,
            labelStyle: TextStyle(fontWeight: value == i['code'] ? FontWeight.w700 : FontWeight.w500, color: value == i['code'] ? Palette.teal : Palette.ink),
            side: BorderSide(color: value == i['code'] ? Palette.teal2 : Palette.line),
            onSelected: (on) => onPick(on ? i['code'] as String : null),
          ),
      ]);
}

class _AddPhoto extends StatelessWidget {
  const _AddPhoto({required this.icon, required this.label, required this.onTap});
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          width: 88,
          height: 88,
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(10), border: Border.all(color: Palette.line)),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [Icon(icon, color: Palette.teal2), const SizedBox(height: 4), Muted(label, size: 12)]),
        ),
      );
}
