import 'package:material_ui/material_ui.dart';

import '../config.dart';
import '../state.dart';
import '../ui/theme.dart';
import '../ui/widgets.dart';
import 'call.dart';

/// Who is signed in, the homes recorded for the number, the helpline and signing out.
class MyHomeTab extends StatelessWidget {
  const MyHomeTab({super.key});

  @override
  Widget build(BuildContext context) {
    final s = Scope.of(context);
    final me = (s.me?['resident'] as Map?)?.cast<String, dynamic>() ?? const {};
    final company = (s.me?['company'] as Map?)?.cast<String, dynamic>() ?? const {};
    return SafeArea(
      child: RefreshIndicator(
        onRefresh: s.refreshMe,
        child: ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 24), children: [
          const PageTitle('My home', padding: EdgeInsets.fromLTRB(4, 14, 0, 10)),
          Card(
            child: ListTile(
              contentPadding: const EdgeInsets.all(14),
              leading: CircleAvatar(
                radius: 24,
                backgroundColor: Palette.teal,
                child: Text(((me['name'] as String?) ?? '?').isEmpty ? '?' : (me['name'] as String)[0].toUpperCase(),
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 18)),
              ),
              title: Text(me['name'] as String? ?? '', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16.5)),
              subtitle: Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text('+91 ${phoneText(me['phone'] as String?)}${company['name'] != null ? '\n${company['name']}' : ''}', style: const TextStyle(height: 1.4)),
              ),
            ),
          ),
          SectionTitle(s.homes.length == 1 ? 'Your home' : 'Your homes'),
          for (final h in s.homes) Padding(padding: const EdgeInsets.only(bottom: 10), child: _HomeCard(h)),
          if (s.helpline != null) ...[
            const SectionTitle('Help'),
            Card(
              child: ListTile(
                leading: const CircleAvatar(backgroundColor: Palette.redBg, child: Icon(Icons.call_rounded, color: Palette.coral, size: 20)),
                title: const Text('Service desk helpline', style: TextStyle(fontWeight: FontWeight.w600)),
                subtitle: Text(s.helpline!),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => callNumber(context, s.helpline!),
              ),
            ),
          ],
          const SizedBox(height: 22),
          OutlinedButton.icon(
            key: const Key('sign-out'),
            icon: const Icon(Icons.logout_rounded),
            label: const Text('Sign out'),
            onPressed: () async {
              final ok = await showDialog<bool>(
                context: context,
                builder: (ctx) => AlertDialog(
                  title: const Text('Sign out on this phone?'),
                  content: const Text('Your requests stay with the service desk. You can sign in again with your mobile number.'),
                  actions: [
                    TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Stay')),
                    FilledButton(key: const Key('sign-out-yes'), onPressed: () => Navigator.pop(ctx, true), child: const Text('Sign out')),
                  ],
                ),
              );
              if (ok == true) await s.signOut();
            },
          ),
          const SizedBox(height: 16),
          const Muted('EivaaNexus Resident · version $appVersion', size: 12, align: TextAlign.center),
        ]),
      ),
    );
  }
}

class _HomeCard extends StatelessWidget {
  const _HomeCard(this.h);
  final Map<String, dynamic> h;
  @override
  Widget build(BuildContext context) {
    final free = h['in_free_repair'] == true;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const Icon(Icons.home_rounded, color: Palette.teal),
            const SizedBox(width: 8),
            Expanded(child: Text('${h['unit_no']}${h['unit_name'] != null ? ' · ${h['unit_name']}' : ''}', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700))),
            Tag(relationText(h['relation'] as String?), fg: Palette.teal, bg: Palette.tealSoft),
          ]),
          const SizedBox(height: 4),
          Muted(h['project_name'] as String? ?? ''),
          const SizedBox(height: 10),
          if (h['handed_over_on'] != null) Text('Handed over on ${dayText(h['handed_over_on'])}', style: const TextStyle(fontSize: 13.5)),
          if (h['free_repair_until'] != null) ...[
            const SizedBox(height: 6),
            Tag(free ? 'Free repairs till ${dayText(h['free_repair_until'])}' : 'Free repair period ended on ${dayText(h['free_repair_until'])}',
                icon: free ? Icons.verified_rounded : Icons.info_outline_rounded, fg: free ? Palette.green : Palette.muted, bg: free ? Palette.greenBg : Palette.grey),
          ],
        ]),
      ),
    );
  }
}
