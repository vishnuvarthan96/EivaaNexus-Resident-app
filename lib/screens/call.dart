import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../ui/theme.dart';
import '../ui/widgets.dart';

/// Opens the phone's dialler with the number filled in.
Future<void> callNumber(BuildContext context, String number) async {
  final uri = Uri(scheme: 'tel', path: number.replaceAll(RegExp(r'[^0-9+]'), ''));
  try {
    if (!await launchUrl(uri)) throw Exception();
  } catch (_) {
    if (context.mounted) say(context, 'Please call $number from your phone.', icon: Icons.call_rounded);
  }
}

/// The note at the start of a new request: an emergency is a phone call, not a request.
class EmergencyNote extends StatelessWidget {
  const EmergencyNote({super.key, required this.number});
  final String number;
  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(top: 8),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: Palette.redBg, borderRadius: BorderRadius.circular(14)),
        child: Row(children: [
          const Icon(Icons.warning_amber_rounded, color: Palette.coral),
          const SizedBox(width: 10),
          const Expanded(
            child: Text('Gas smell, fire, flooding or no power? Please call the helpline now instead.', style: TextStyle(fontSize: 13.5, height: 1.35, fontWeight: FontWeight.w600)),
          ),
          const SizedBox(width: 8),
          FilledButton.icon(
            style: FilledButton.styleFrom(backgroundColor: Palette.coral, minimumSize: const Size(40, 40), padding: const EdgeInsets.symmetric(horizontal: 12)),
            onPressed: () => callNumber(context, number),
            icon: const Icon(Icons.call_rounded, size: 18),
            label: const Text('Call'),
          ),
        ]),
      );
}
