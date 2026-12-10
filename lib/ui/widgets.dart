import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../api/api.dart';
import 'theme.dart';

// ---- words and dates ----------------------------------------------------------------------------------------------------

const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

DateTime? parseDate(Object? v) => v is String && v.isNotEmpty ? DateTime.tryParse(v)?.toLocal() : null;

/// 10 Dec 2026
String dayText(Object? v) {
  final d = parseDate(v);
  return d == null ? '' : '${d.day} ${_months[d.month - 1]} ${d.year}';
}

/// "Today, 3:05 PM", "Yesterday, 9:10 AM" or "8 Dec, 4:00 PM"
String momentText(Object? v) {
  final d = parseDate(v);
  if (d == null) return '';
  final now = DateTime.now();
  final h = d.hour % 12 == 0 ? 12 : d.hour % 12;
  final time = '$h:${d.minute.toString().padLeft(2, '0')} ${d.hour < 12 ? 'AM' : 'PM'}';
  final today = DateTime(now.year, now.month, now.day);
  final day = DateTime(d.year, d.month, d.day);
  if (day == today) return 'Today, $time';
  if (day == today.subtract(const Duration(days: 1))) return 'Yesterday, $time';
  return '${d.day} ${_months[d.month - 1]}${d.year == now.year ? '' : ' ${d.year}'}, $time';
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

// ---- the colour a status shows in ---------------------------------------------------------------------------------------

({Color fg, Color bg}) statusColours(String? status, {bool needsYou = false}) {
  if (needsYou) return (fg: Palette.coral, bg: Palette.redBg);
  return switch (status) {
    'closed' => (fg: Palette.green, bg: Palette.greenBg),
    'cancelled' || 'rejected' || 'merged' || 'quote_declined' => (fg: Palette.muted, bg: const Color(0xFFEEF1F1)),
    'on_hold' => (fg: Palette.amber, bg: Palette.amberBg),
    'in_progress' || 'assigned' || 'reopened' => (fg: Palette.blue, bg: Palette.blueBg),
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

class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key, this.trailing});
  final String text;
  final Widget? trailing;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 22, 4, 10),
        child: Row(children: [
          Expanded(child: Text(text, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700))),
          ?trailing,
        ]),
      );
}

class Muted extends StatelessWidget {
  const Muted(this.text, {super.key, this.size = 13.5, this.align});
  final String text;
  final double size;
  final TextAlign? align;
  @override
  Widget build(BuildContext context) => Text(text, textAlign: align, style: TextStyle(color: Palette.muted, fontSize: size, height: 1.35));
}

/// A plain box that says what went wrong, with a way to try again.
class ErrorView extends StatelessWidget {
  const ErrorView(this.error, {super.key, this.onRetry});
  final Object error;
  final VoidCallback? onRetry;
  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.cloud_off_rounded, size: 44, color: Palette.muted),
            const SizedBox(height: 12),
            Text('$error', textAlign: TextAlign.center, style: const TextStyle(fontSize: 15)),
            if (onRetry != null) ...[const SizedBox(height: 16), OutlinedButton(onPressed: onRetry, child: const Text('Try again'))],
          ]),
        ),
      );
}

class Loading extends StatelessWidget {
  const Loading({super.key});
  @override
  Widget build(BuildContext context) => const Center(child: Padding(padding: EdgeInsets.all(32), child: CircularProgressIndicator(color: Palette.teal2)));
}

class EmptyView extends StatelessWidget {
  const EmptyView({super.key, required this.icon, required this.title, required this.text});
  final IconData icon;
  final String title;
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 24),
        child: Column(children: [
          CircleAvatar(radius: 30, backgroundColor: Palette.tealSoft, child: Icon(icon, color: Palette.teal, size: 28)),
          const SizedBox(height: 14),
          Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
          const SizedBox(height: 6),
          Muted(text, align: TextAlign.center),
        ]),
      );
}

void say(BuildContext context, String text, {bool bad = false}) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text), backgroundColor: bad ? Palette.red : Palette.ink));
}

/// Runs an action with a spinner on the button's place and shows the server's words when it is refused.
Future<T?> busy<T>(BuildContext context, Future<T> Function() run) async {
  showDialog<void>(context: context, barrierDismissible: false, builder: (_) => const PopScope(canPop: false, child: Loading()));
  try {
    final r = await run();
    if (context.mounted) Navigator.of(context, rootNavigator: true).pop();
    return r;
  } catch (e) {
    if (context.mounted) {
      Navigator.of(context, rootNavigator: true).pop();
      say(context, '$e', bad: true);
    }
    return null;
  }
}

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
          padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(child: Text(r['title'] as String? ?? '', maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w600))),
              const Icon(Icons.chevron_right_rounded, color: Palette.muted),
            ]),
            const SizedBox(height: 4),
            Muted(sub, size: 12.5),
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

/// A photo of a request: fetched with the sign-in, since photos are not open to everyone.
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
  late Future<Uint8List> _bytes;

  @override
  void initState() {
    super.initState();
    final hit = _cache[widget.fileId];
    _bytes = hit != null ? Future.value(hit) : widget.api.bytes('/m/resident/files/${widget.fileId}').then((b) => _cache[widget.fileId] = b);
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
