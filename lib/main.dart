import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'api/api.dart';
import 'screens/shell.dart';
import 'screens/sign_in.dart';
import 'state.dart';
import 'ui/theme.dart';
import 'ui/widgets.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(ResidentApp(state: AppState(Api())..start()));
}

class ResidentApp extends StatelessWidget {
  const ResidentApp({super.key, required this.state});
  final AppState state;

  @override
  Widget build(BuildContext context) => Scope(
        state: state,
        child: MaterialApp(
          title: 'EivaaNexus Resident',
          debugShowCheckedModeBanner: false,
          theme: appTheme(),
          home: const _Gate(),
        ),
      );
}

/// Shows the sign-in, the app, or a wait while a saved sign-in is renewed.
class _Gate extends StatefulWidget {
  const _Gate();
  @override
  State<_Gate> createState() => _GateState();
}

class _GateState extends State<_Gate> {
  Phase? _was;

  @override
  Widget build(BuildContext context) {
    final s = Scope.of(context);
    // When the sign-in ends while a request is open, the pages above go too, so the sign-in page is what shows.
    if (_was == Phase.signedIn && s.phase == Phase.signedOut) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) Navigator.of(context).popUntil((r) => r.isFirst);
      });
    }
    _was = s.phase;
    return switch (s.phase) {
      Phase.signedIn => const Shell(),
      Phase.signedOut => const SignInScreen(),
      Phase.starting => AnnotatedRegion<SystemUiOverlayStyle>(
          value: s.startError == null ? onTeal : onLight,
          child: Scaffold(
            backgroundColor: s.startError == null ? Palette.teal : Palette.bg,
            body: s.startError == null ? const Center(child: CircularProgressIndicator(color: Colors.white)) : ErrorView(s.startError!, onRetry: s.start),
          ),
        ),
    };
  }
}
