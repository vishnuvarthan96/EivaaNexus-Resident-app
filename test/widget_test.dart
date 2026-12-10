import 'dart:convert';

import 'package:eivaanexus_resident/api/api.dart';
import 'package:eivaanexus_resident/main.dart';
import 'package:eivaanexus_resident/state.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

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
    api.onSignedOut = () => signedOut = true;
    await expectLater(api.signIn('9876543210'), throwsA(isA<ApiError>().having((e) => e.message, 'message', contains('not recorded'))));
    expect(signedOut, isFalse);
  });
}
