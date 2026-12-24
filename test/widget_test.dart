import 'dart:convert';

import 'package:eivaanexus_resident/api/api.dart';
import 'package:eivaanexus_resident/main.dart';
import 'package:eivaanexus_resident/screens/raise.dart';
import 'package:eivaanexus_resident/screens/request_detail.dart';
import 'package:eivaanexus_resident/screens/sign_in.dart';
import 'package:eivaanexus_resident/state.dart';
import 'package:eivaanexus_resident/ui/theme.dart';
import 'package:eivaanexus_resident/ui/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';

http.Response json(Object body, [int status = 200]) => http.Response(jsonEncode(body), status, headers: {'content-type': 'application/json'});

const _home = {'unit_id': 'u1', 'unit_no': 'V-12', 'project_name': 'Eivaa Gardens', 'relation': 'owner', 'in_free_repair': true, 'free_repair_until': '2027-06-30'};
const _choices = {
  'kinds': [
    {'code': 'complaint', 'label': 'Something is not working', 'hint': 'A repair'},
    {'code': 'request', 'label': 'A service', 'hint': ''},
  ],
  'areas': [
    {'code': 'kitchen', 'label': 'Kitchen'},
    {'code': 'bathroom', 'label': 'Bathroom'},
  ],
  'disciplines': [
    {'code': 'plumbing', 'label': 'Plumbing'},
  ],
  'equipment': [],
  'max_photos': 8,
  'rating_tags': [],
};

/// A signed-in resident with one home, talking to a made-up server.
Future<AppState> signedIn(Future<http.Response> Function(http.Request req) server) async {
  final api = Api(
    store: MemoryTokenStore()..value = 'r0',
    base: 'http://test',
    client: MockClient((req) async {
      if (req.url.path == '/api/m/resident/refresh') return json({'access_token': 'a1', 'refresh_token': 'r1', 'expires_in': 1800});
      if (req.url.path == '/api/m/resident/me') {
        return json({
          'resident': {'name': 'Asha Raman', 'phone': '5550000001'},
          'homes': [_home],
          'unread_updates': 0,
          'needs_you': 0,
        });
      }
      if (req.url.path == '/api/m/resident/choices') return json(_choices);
      return server(req);
    }),
  );
  final state = AppState(api);
  await state.start();
  return state;
}

Widget host(AppState state, Widget page) => Scope(state: state, child: MaterialApp(theme: appTheme(), home: page));

void main() {
  testWidgets('a resident without a saved sign-in sees the sign-in page', (tester) async {
    final api = Api(client: MockClient((_) async => http.Response('{}', 200)), store: MemoryTokenStore(), base: 'http://test');
    final state = AppState(api);
    await tester.pumpWidget(ResidentApp(state: state));
    await state.start();
    await tester.pump();
    expect(find.text('Sign in'), findsOneWidget);
    expect(find.text('Continue'), findsOneWidget);
  });

  test('a run-out sign-in is renewed once and the call is sent again', () async {
    var renewals = 0;
    final store = MemoryTokenStore()..value = 'old';
    final api = Api(
      store: store,
      base: 'http://test',
      client: MockClient((req) async {
        if (req.url.path == '/api/m/resident/refresh') {
          renewals++;
          return http.Response(jsonEncode({'access_token': 'a$renewals', 'refresh_token': 'r$renewals', 'expires_in': 900}), 200);
        }
        if (req.headers['Authorization'] == 'Bearer a1') return http.Response(jsonEncode({'ok': true}), 200);
        return http.Response(jsonEncode({'error': {'message': 'Please sign in.'}}), 401);
      }),
    );
    expect(await api.restore(), isTrue);
    expect(store.value, 'r1');
    expect(await api.get('/m/resident/me'), {'ok': true});
    expect(renewals, 1);
  });

  test('a refusal comes back in the server\'s words', () async {
    final api = Api(
      store: MemoryTokenStore(),
      base: 'http://test',
      client: MockClient((_) async => http.Response(jsonEncode({'error': {'message': 'This mobile number is not recorded for any home.'}}), 401)),
    );
    var signedOut = false;
    api.onSignedOut = (_) => signedOut = true;
    await expectLater(api.signIn('9876543210'), throwsA(isA<ApiError>().having((e) => e.message, 'message', contains('not recorded'))));
    expect(signedOut, isFalse);
  });

  testWidgets('when the server ends the sign-in, the sign-in page says why in its words', (tester) async {
    const why = 'You were signed out because this login was used on another device. Please sign in again.';
    late AppState state;
    await tester.runAsync(() async {
      var first = true;
      state = await signedIn((req) async {
        // the renewal on a refused call is refused too, with the same words
        if (first) {
          first = false;
          return json({'error': {'message': why, 'code': 'signed_in_elsewhere'}}, 401);
        }
        return json({'error': {'message': why, 'code': 'signed_in_elsewhere'}}, 401);
      });
    });
    expect(state.phase, Phase.signedIn);
    await tester.pumpWidget(ResidentApp(state: state));
    await tester.pump();
    await tester.runAsync(() async {
      await expectLater(state.api.get('/m/resident/requests'), throwsA(isA<ApiError>()));
    });
    await tester.pumpAndSettle();
    expect(state.phase, Phase.signedOut);
    expect(find.text(why), findsOneWidget);
  });

  testWidgets('withdrawing a request needs a few words, as the server keeps the reason', (tester) async {
    final sent = <String, dynamic>{};
    final state = await signedIn((req) async {
      if (req.url.path == '/api/m/resident/requests/t1' && req.method == 'GET') {
        return json({
          'request': {
            'id': 't1', 'document_no': 'SR-0007', 'title': 'Tap leaking', 'status': 'new', 'status_label': 'Received', 'step': 1, 'ticket_type': 'complaint',
            'unit_no': 'V-12', 'created_at': '2026-12-24T09:00:00Z', 'can': {'cancel': true, 'photos': true},
          },
          'quotes': [],
          'photos': [],
          'updates': [],
        });
      }
      if (req.url.path == '/api/m/resident/requests/t1/cancel') {
        sent.addAll(jsonDecode(req.body) as Map<String, dynamic>);
        return json({'ok': true});
      }
      return json({}, 404);
    });
    await tester.pumpWidget(host(state, const RequestScreen(id: 't1')));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.byKey(const Key('withdraw')), 200);
    await tester.tap(find.byKey(const Key('withdraw')));
    await tester.pumpAndSettle();
    FilledButton send() => tester.widget<FilledButton>(find.byKey(const Key('ask-send')));
    expect(send().onPressed, isNull);
    await tester.enterText(find.byKey(const Key('ask')), 'ok');
    await tester.pump();
    expect(send().onPressed, isNull, reason: 'two letters are not taken');
    expect(find.text('Please write it in a few words.'), findsOneWidget);
    await tester.enterText(find.byKey(const Key('ask')), 'Fixed it myself');
    await tester.pump();
    expect(send().onPressed, isNotNull);
    await tester.tap(find.byKey(const Key('ask-send')));
    await tester.pumpAndSettle();
    expect(sent['note'], 'Fixed it myself');
  });

  testWidgets('leaving the report steps with something chosen asks first', (tester) async {
    final state = await signedIn((req) async => json({}, 404));
    await tester.pumpWidget(host(state, Builder(
      builder: (context) => Scaffold(
        body: Center(
          child: FilledButton(
            onPressed: () => Navigator.of(context).push(MaterialPageRoute(fullscreenDialog: true, builder: (_) => const RaiseScreen())),
            child: const Text('open'),
          ),
        ),
      ),
    )));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.text('Report a problem'), findsOneWidget);

    // nothing chosen yet: closing just closes
    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();
    expect(find.text('Report a problem'), findsNothing);

    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('next')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Kitchen'));
    await tester.pump();
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();
    expect(find.text('Leave without sending?'), findsOneWidget);
    await tester.tap(find.byKey(const Key('keep-editing')));
    await tester.pumpAndSettle();
    expect(find.text('Report a problem'), findsOneWidget);
    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('leave')));
    await tester.pumpAndSettle();
    expect(find.text('Report a problem'), findsNothing);
  });

  testWidgets('the details box takes what the server takes, and the review can go back to a step', (tester) async {
    final state = await signedIn((req) async => json({}, 404));
    await tester.pumpWidget(host(state, const RaiseScreen()));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('next')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('next')));
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(find.byKey(const Key('description'))).maxLength, 1000);
    expect(tester.widget<TextField>(find.byKey(const Key('title'))).maxLength, 120);
    await tester.tap(find.byKey(const Key('next')));
    await tester.pumpAndSettle();
    expect(find.text('Please say in a few words what is wrong.'), findsOneWidget);
    await tester.enterText(find.byKey(const Key('title')), 'Water leaking under the sink');
    await tester.tap(find.byKey(const Key('next')));
    await tester.pumpAndSettle();
    expect(find.text('Please check before sending'), findsOneWidget);
    await tester.tap(find.byKey(const Key('change-1')));
    await tester.pumpAndSettle();
    expect(find.text('Where is it?'), findsOneWidget);
  });

  test('new steps of a request show in the colour of work under way', () {
    for (final s in ['with_planning', 'to_allocate', 'assigned', 'in_progress']) {
      expect(statusColours(s).fg, Palette.blue, reason: s);
    }
    expect(statusColours('closed').fg, Palette.green);
    expect(statusColours('new', needsYou: true).fg, Palette.coral);
  });

  test('a reason needs at least three letters, in any script', () {
    expect(enoughWords('ok'), isFalse);
    expect(enoughWords('1 2 3 4'), isFalse);
    expect(enoughWords('Fixed'), isTrue);
    expect(enoughWords('சரி ஆனது'), isTrue);
  });

  test('a pasted number with +91 or a leading 0 becomes ten digits', () {
    final f = IndianMobileFormatter();
    String typed(String text) => f.formatEditUpdate(TextEditingValue.empty, TextEditingValue(text: text)).text;
    expect(typed('+91 98765 43210'), '98765 43210');
    expect(typed('098765 43210'), '98765 43210');
    expect(typed('9876543210'), '98765 43210');
    expect(typed('98765432109'), '98765 43210');
  });

  test('a day heading says today, yesterday or the day', () {
    final now = DateTime(2026, 12, 24, 15);
    expect(dayHeading(DateTime(2026, 12, 24, 8), now), 'Today');
    expect(dayHeading(DateTime(2026, 12, 23, 22), now), 'Yesterday');
    expect(dayHeading(DateTime(2026, 12, 21, 10), now), 'Mon, 21 Dec');
    expect(dayHeading(DateTime(2025, 12, 21, 10), now), 'Sun, 21 Dec 2025');
  });
}
