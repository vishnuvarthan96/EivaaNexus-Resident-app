import 'package:material_ui/material_ui.dart';

import 'api/api.dart';

enum Phase { starting, signedOut, signedIn }

/// What the whole app shares: the sign-in and the resident's summary (homes, counts, helpline).
class AppState extends ChangeNotifier {
  AppState(this.api) {
    api.onSignedOut = _ended;
  }

  final Api api;
  Phase phase = Phase.starting;
  Map<String, dynamic>? me;
  Map<String, dynamic>? choices;
  String? endedWhy;
  Object? startError;

  /// Bumped when something changed that lists on other tabs should show (a new request, an answer, a sign-off).
  int changes = 0;

  List<Map<String, dynamic>> get homes => ((me?['homes'] as List?) ?? const []).cast<Map<String, dynamic>>();
  String? get helpline => me?['helpline'] as String?;
  int get unread => (me?['unread_updates'] as num?)?.toInt() ?? 0;
  int get needsYou => (me?['needs_you'] as num?)?.toInt() ?? 0;

  Future<void> start() async {
    if (startError != null) {
      startError = null;
      notifyListeners(); // the wait shows again while it tries once more
    }
    try {
      final ok = await api.restore();
      if (ok) {
        await refreshMe();
        phase = Phase.signedIn;
      } else {
        phase = Phase.signedOut;
      }
    } catch (e) {
      // no connection at start: the saved sign-in is kept, the resident can try again
      startError = e;
      phase = api.hasSession ? Phase.starting : Phase.signedOut;
    }
    notifyListeners();
  }

  Future<void> signIn(String phone, {String? company}) async {
    await api.signIn(phone, company: company);
    endedWhy = null;
    await refreshMe();
    phase = Phase.signedIn;
    notifyListeners();
    api.post('/m/resident/device', {'platform': Api.platform}).ignore();
  }

  Future<void> refreshMe() async {
    me = await api.get('/m/resident/me') as Map<String, dynamic>;
    notifyListeners();
  }

  Future<Map<String, dynamic>> loadChoices() async => choices ??= await api.get('/m/resident/choices') as Map<String, dynamic>;

  /// Lists elsewhere should load again; the summary too.
  void changed() {
    changes++;
    refreshMe().ignore();
    notifyListeners();
  }

  Future<void> signOut() async {
    await api.signOut();
    _reset();
    notifyListeners();
  }

  /// The server ended the sign-in: the sign-in page says why, in the server's words when it gave them.
  void _ended(String? why) {
    if (phase == Phase.signedOut) return;
    endedWhy = why ?? 'Your sign-in has ended. Please sign in again.';
    _reset();
    notifyListeners();
  }

  void _reset() {
    phase = Phase.signedOut;
    me = null;
    choices = null;
  }
}

/// Hands the shared state down the tree.
class Scope extends InheritedNotifier<AppState> {
  const Scope({super.key, required AppState state, required super.child}) : super(notifier: state);
  static AppState of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<Scope>()!.notifier!;
  static AppState read(BuildContext context) => context.getInheritedWidgetOfExactType<Scope>()!.notifier!;
}
