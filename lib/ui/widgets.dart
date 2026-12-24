import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../api/api.dart';
import 'theme.dart';

// ---- words and dates ----------------------------------------------------------------------------------------------------

const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
const _days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

DateTime? parseDate(Object? v) => v is String && v.isNotEmpty ? DateTime.tryParse(v)?.toLocal() : null;

/// 10 Dec 2026
String dayText(Object? v) {
  final d = parseDate(v);
  return d == null ? '' : '${d.day} ${_months[d.month - 1]} ${d.year}';
}

String _time(DateTime d) {
  final h = d.hour % 12 == 0 ? 12 : d.hour % 12;
  return '$h:${d.minute.toString().padLeft(2, '0')} ${d.hour < 12 ? 'AM' : 'PM'}';
}

/// 3:05 PM
String timeText(Object? v) {
  final d = parseDate(v);
  return d == null ? '' : _time(d);
}

/// "Today, 3:05 PM", "Yesterday, 9:10 AM" or "8 Dec, 4:00 PM"
String momentText(Object? v) {
  final d = parseDate(v);
  if (d == null) return '';
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final day = DateTime(d.year, d.month, d.day);
  if (day == today) return 'Today, ${_time(d)}';
  if (day == today.subtract(const Duration(days: 1))) return 'Yesterday, ${_time(d)}';
  return '${d.day} ${_months[d.month - 1]}${d.year == now.year ? '' : ' ${d.year}'}, ${_time(d)}';
}

/// The heading of a group of updates: "Today", "Yesterday" or "Mon, 21 Dec" (with the year when it is another year).
String dayHeading(DateTime d, [DateTime? now]) {
  final n = now ?? DateTime.now();
  final today = DateTime(n.year, n.month, n.day);
  final day = DateTime(d.year, d.month, d.day);
  if (day == today) return 'Today';
  if (day == today.subtract(const Duration(days: 1))) return 'Yesterday';
  return '${_days[d.weekday - 1]}, ${d.day} ${_months[d.month - 1]}${d.year == n.year ? '' : ' ${d.year}'}';
}

/// Good morning, good afternoon or good evening, by the phone's clock.
String greeting([DateTime? now]) {
  final h = (now ?? DateTime.now()).hour;
  return h < 12 ? 'Good morning' : (h < 17 ? 'Good afternoon' : 'Good evening');
}

String money(Object? v) {
  final n = v is num ? v : num.tryParse('${v ?? ''}') ?? 0;
  final whole = n.round().abs().toString();
  // Indian grouping: 12,34,567
  String grouped;
  if (whole.length <= 3) {
    grouped = whole;
  } else {
    final last3 = whole.substring(whole.length - 3);
    var rest = whole.substring(0, whole.length - 3);
    final parts = <String>[];
    while (rest.length > 2) {
      parts.insert(0, rest.substring(rest.length - 2));
      rest = rest.substring(0, rest.length - 2);
    }
    if (rest.isNotEmpty) parts.insert(0, rest);
    grouped = '${parts.join(',')},$last3';
  }
  return '₹$grouped';
}

String phoneText(String? p) => p == null || p.length != 10 ? (p ?? '') : '${p.substring(0, 5)} ${p.substring(5)}';

String relationText(String? r) => switch (r) {
      'owner' => 'Owner',
      'co_owner' => 'Co-owner',
      'tenant' => 'Tenant',
      'family' => 'Family member',
      'caretaker' => 'Caretaker',
      _ => 'Resident',
    };

String kindText(String? k) => switch (k) { 'complaint' => 'Complaint', 'request' => 'Request', 'enquiry' => 'Question', _ => 'Request' };

/// A reason the server keeps in the history of a request: it needs a few words, at least three letters.
bool enoughWords(String text) => RegExp(r'\p{L}', unicode: true).allMatches(text).length >= 3;

// ---- the colour a status shows in ---------------------------------------------------------------------------------------

({Color fg, Color bg}) statusColours(String? status, {bool needsYou = false}) {
  if (needsYou) return (fg: Palette.coral, bg: Palette.redBg);
  return switch (status) {
    'closed' => (fg: Palette.green, bg: Palette.greenBg),
    'cancelled' || 'rejected' || 'merged' || 'quote_declined' => (fg: Palette.muted, bg: Palette.grey),
    'on_hold' => (fg: Palette.amber, bg: Palette.amberBg),
    'in_progress' || 'assigned' || 'reopened' || 'to_allocate' || 'with_planning' => (fg: Palette.blue, bg: Palette.blueBg),
    _ => (fg: Palette.teal, bg: Palette.tealSoft),
  };
}

class Tag extends StatelessWidget {
  const Tag(this.text, {super.key, required this.fg, required this.bg, this.icon});
  final String text;
  final Color fg;
  final Color bg;
  final IconData? icon;

  factory Tag.status(Map<String, dynamic> r) {
    final c = statusColours(r['status'] as String?, needsYou: r['needs_you'] == true && r['status'] != 'closed');
    return Tag(r['status_label'] as String? ?? '', fg: c.fg, bg: c.bg);
  }

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(20)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (icon != null) ...[Icon(icon, size: 14, color: fg), const SizedBox(width: 4)],
          Flexible(child: Text(text, overflow: TextOverflow.ellipsis, style: TextStyle(color: fg, fontSize: 12.5, fontWeight: FontWeight.w700))),
        ]),
      );
}

// ---- building blocks ----------------------------------------------------------------------------------------------------

/// The big title at the top of a tab.
class PageTitle extends StatelessWidget {
  const PageTitle(this.text, {super.key, this.trailing, this.padding = const EdgeInsets.fromLTRB(20, 14, 12, 10)});
  final String text;
  final Widget? trailing;
  final EdgeInsets padding;
  @override
  Widget build(BuildContext context) => Padding(
        padding: padding,
        child: Row(children: [
          Expanded(child: Semantics(header: true, child: Text(text, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800, height: 1.2)))),
          ?trailing,
        ]),
      );
}

class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key, this.trailing});
  final String text;
  final Widget? trailing;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 22, 4, 10),
        child: Row(children: [
          Expanded(child: Semantics(header: true, child: Text(text, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)))),
          ?trailing,
        ]),
      );
}

class Muted extends StatelessWidget {
  const Muted(this.text, {super.key, this.size = 13.5, this.align, this.maxLines});
  final String text;
  final double size;
  final TextAlign? align;
  final int? maxLines;
  @override
  Widget build(BuildContext context) => Text(text,
      textAlign: align, maxLines: maxLines, overflow: maxLines == null ? null : TextOverflow.ellipsis, style: TextStyle(color: Palette.muted, fontSize: size, height: 1.35));
}

/// A coloured box with an icon and a sentence: a note, a warning or what went wrong.
class NoteBox extends StatelessWidget {
  const NoteBox(this.text, {super.key, this.icon = Icons.info_outline_rounded, this.fg = Palette.teal, this.bg = Palette.tealSoft, this.bold = false});
  final String text;
  final IconData icon;
  final Color fg;
  final Color bg;
  final bool bold;
  factory NoteBox.bad(String text, {Key? key}) => NoteBox(text, key: key, icon: Icons.error_outline_rounded, fg: Palette.red, bg: Palette.redBg);
  factory NoteBox.warn(String text) => NoteBox(text, icon: Icons.warning_amber_rounded, fg: Palette.amber, bg: Palette.amberBg);
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(12)),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(icon, color: fg, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text(text, style: TextStyle(fontSize: 14, height: 1.35, color: fg == Palette.red ? Palette.red : Palette.ink, fontWeight: bold ? FontWeight.w600 : FontWeight.w400)),
          ),
        ]),
      );
}

/// A plain page that says what went wrong, with a way to try again. No connection gets its own picture.
class ErrorView extends StatelessWidget {
  const ErrorView(this.error, {super.key, this.onRetry});
  final Object error;
  final VoidCallback? onRetry;
  @override
  Widget build(BuildContext context) {
    final offline = error is ApiError && (error as ApiError).noConnection;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          CircleAvatar(
            radius: 32,
            backgroundColor: offline ? Palette.amberBg : Palette.redBg,
            child: Icon(offline ? Icons.wifi_off_rounded : Icons.error_outline_rounded, size: 30, color: offline ? Palette.amber : Palette.coral),
          ),
          const SizedBox(height: 14),
          Text('$error', textAlign: TextAlign.center, style: const TextStyle(fontSize: 15, height: 1.4)),
          if (onRetry != null) ...[
            const SizedBox(height: 18),
            FilledButton.tonalIcon(onPressed: onRetry, icon: const Icon(Icons.refresh_rounded), label: const Text('Try again')),
          ],
        ]),
      ),
    );
  }
}

class Loading extends StatelessWidget {
  const Loading({super.key});
  @override
  Widget build(BuildContext context) => const Center(child: Padding(padding: EdgeInsets.all(32), child: CircularProgressIndicator(color: Palette.teal2)));
}

/// Grey cards where a list will be, so the page keeps its shape while it loads.
class Skeleton extends StatefulWidget {
  const Skeleton({super.key, this.cards = 3, this.height = 96, this.padding = EdgeInsets.zero});
  final int cards;
  final double height;
  final EdgeInsets padding;
  @override
  State<Skeleton> createState() => _SkeletonState();
}

class _SkeletonState extends State<Skeleton> with SingleTickerProviderStateMixin {
  late final AnimationController _pulse = AnimationController(vsync: this, duration: const Duration(milliseconds: 850))..repeat(reverse: true);

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  Widget _bar(double widthFactor, double height) => FractionallySizedBox(
        widthFactor: widthFactor,
        alignment: Alignment.centerLeft,
        child: Container(height: height, decoration: BoxDecoration(color: Palette.grey, borderRadius: BorderRadius.circular(6))),
      );

  @override
  Widget build(BuildContext context) => Semantics(
        label: 'Loading',
        child: Padding(
          padding: widget.padding,
          child: FadeTransition(
            opacity: Tween<double>(begin: 0.45, end: 1).animate(_pulse),
            child: Column(children: [
              for (var i = 0; i < widget.cards; i++)
                Container(
                  height: widget.height,
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: Palette.line)),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                    _bar(i.isEven ? 0.7 : 0.55, 14),
                    _bar(0.4, 10),
                    _bar(0.28, 18),
                  ]),
                ),
            ]),
          ),
        ),
      );
}

class EmptyView extends StatelessWidget {
  const EmptyView({super.key, required this.icon, required this.title, required this.text, this.action});
  final IconData icon;
  final String title;
  final String text;
  final Widget? action;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 36, horizontal: 24),
        child: Column(children: [
          CircleAvatar(radius: 32, backgroundColor: Palette.tealSoft, child: Icon(icon, color: Palette.teal, size: 30)),
          const SizedBox(height: 14),
          Text(title, textAlign: TextAlign.center, style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w700)),
          const SizedBox(height: 6),
          Muted(text, align: TextAlign.center),
          if (action != null) ...[const SizedBox(height: 16), action!],
        ]),
      );
}

/// A short message at the bottom of the screen: green tick when done, red when refused.
void say(BuildContext context, String text, {bool bad = false, IconData? icon}) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      backgroundColor: bad ? Palette.red : Palette.ink,
      duration: Duration(milliseconds: bad ? 6000 : 3500),
      content: Row(children: [
        Icon(icon ?? (bad ? Icons.error_outline_rounded : Icons.check_circle_rounded), color: bad ? Colors.white : const Color(0xFF8FE3B0), size: 20),
        const SizedBox(width: 10),
        Expanded(child: Text(text)),
      ]),
    ));
}

/// Runs an action behind a small "please wait" card and shows the server's words when it is refused. Null when it failed.
/// [onError] takes the refusal instead of the message at the bottom, for a form that shows it beside its fields.
Future<T?> busy<T>(BuildContext context, Future<T> Function() run, {String label = 'Please wait…', ValueChanged<Object>? onError}) async {
  final nav = Navigator.of(context, rootNavigator: true);
  final route = DialogRoute<void>(
    context: context,
    barrierDismissible: false,
    barrierColor: const Color(0x66000000),
    builder: (_) => PopScope(canPop: false, child: _BusyCard(label: label)),
  );
  nav.push(route);
  // the card goes away by itself only: a sign-out meanwhile may already have cleared the pages above the first
  void close() {
    if (route.isActive) nav.removeRoute(route);
  }

  try {
    final r = await run();
    close();
    HapticFeedback.lightImpact();
    return r;
  } catch (e) {
    close();
    HapticFeedback.mediumImpact();
    if (onError != null) {
      onError(e);
    } else if (context.mounted) {
      say(context, '$e', bad: true);
    }
    return null;
  }
}

class _BusyCard extends StatelessWidget {
  const _BusyCard({required this.label});
  final String label;
  @override
  Widget build(BuildContext context) => Center(
        child: Material(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 18),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.6, color: Palette.teal2)),
              const SizedBox(width: 14),
              Text(label, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: Palette.ink)),
            ]),
          ),
        ),
      );
}

/// Asks before a page with typed work is left. True to leave.
Future<bool> askLeave(BuildContext context, {String title = 'Leave without sending?', String text = 'What you entered on this page will be lost.'}) async =>
    await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Text(text),
        actions: [
          TextButton(key: const Key('keep-editing'), onPressed: () => Navigator.pop(ctx, false), child: const Text('Keep editing')),
          FilledButton(key: const Key('leave'), style: FilledButton.styleFrom(backgroundColor: Palette.coral), onPressed: () => Navigator.pop(ctx, true), child: const Text('Leave')),
        ],
      ),
    ) ??
    false;

/// The card of one request in a list.
class RequestTile extends StatelessWidget {
  const RequestTile(this.r, {super.key, required this.onTap, this.showHome = false});
  final Map<String, dynamic> r;
  final VoidCallback onTap;
  final bool showHome;

  @override
  Widget build(BuildContext context) {
    final needs = r['needs_you'] == true;
    final sub = [r['document_no'], if (showHome) r['unit_no'], r['area_label'] ?? r['discipline_label']].whereType<String>().join(' · ');
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Container(
          decoration: needs ? const BoxDecoration(border: Border(left: BorderSide(color: Palette.coral, width: 4))) : null,
          padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(child: Text(r['title'] as String? ?? '', maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700, height: 1.3))),
              const Icon(Icons.chevron_right_rounded, color: Palette.muted),
            ]),
            const SizedBox(height: 3),
            Muted(sub, size: 12.5, maxLines: 1),
            const SizedBox(height: 10),
            Row(children: [
              Flexible(child: Tag.status(r)),
              const SizedBox(width: 8),
              Expanded(child: Muted(momentText(r['last_update_at'] ?? r['created_at']), size: 12, align: TextAlign.right)),
            ]),
          ]),
        ),
      ),
    );
  }
}

/// A photo of a request: fetched with the sign-in, since photos are not open to everyone. The last few are kept in memory.
class AuthImage extends StatefulWidget {
  const AuthImage({super.key, required this.api, required this.fileId, this.fit = BoxFit.cover});
  final Api api;
  final String fileId;
  final BoxFit fit;
  @override
  State<AuthImage> createState() => _AuthImageState();
}

class _AuthImageState extends State<AuthImage> {
  static final _cache = <String, Uint8List>{};
  static const _keep = 40;
  late Future<Uint8List> _bytes;

  @override
  void initState() {
    super.initState();
    final hit = _cache.remove(widget.fileId);
    if (hit != null) _cache[widget.fileId] = hit; // the newest stays longest
    _bytes = hit != null
        ? Future.value(hit)
        : widget.api.bytes('/m/resident/files/${widget.fileId}').then((b) {
            _cache[widget.fileId] = b;
            while (_cache.length > _keep) {
              _cache.remove(_cache.keys.first);
            }
            return b;
          });
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<Uint8List>(
        future: _bytes,
        builder: (context, s) {
          if (s.hasData) return Image.memory(s.data!, fit: widget.fit, gaplessPlayback: true, errorBuilder: (_, _, _) => const _Broken());
          if (s.hasError) return const _Broken();
          return const ColoredBox(color: Palette.tealSoft, child: Center(child: SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))));
        },
      );
}

class _Broken extends StatelessWidget {
  const _Broken();
  @override
  Widget build(BuildContext context) => const ColoredBox(color: Palette.tealSoft, child: Center(child: Icon(Icons.broken_image_outlined, color: Palette.muted)));
}
