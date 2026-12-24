import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../api/api.dart';
import '../state.dart';
import '../ui/theme.dart';
import '../ui/widgets.dart';

/// Sign-in with the mobile number the service desk recorded for the home. No password: a code by SMS comes later.
class SignInScreen extends StatefulWidget {
  const SignInScreen({super.key});
  @override
  State<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends State<SignInScreen> {
  final _phone = TextEditingController();
  final _company = TextEditingController();
  bool _askCompany = false;
  bool _working = false;
  String? _error;

  @override
  void dispose() {
    _phone.dispose();
    _company.dispose();
    super.dispose();
  }

  Future<void> _go() async {
    final digits = _phone.text.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.length < 10) {
      setState(() => _error = 'Please enter your 10-digit mobile number.');
      return;
    }
    if (_askCompany && _company.text.trim().isEmpty) {
      setState(() => _error = 'Please enter the company code.');
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _working = true;
      _error = null;
    });
    try {
      await Scope.read(context).signIn(digits, company: _askCompany ? _company.text.trim() : null);
    } on ApiError catch (e) {
      if (mounted) {
        setState(() {
          if (e.code == 'company_needed') _askCompany = true;
          _error = e.message;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = Scope.of(context);
    final problem = _error ?? state.endedWhy;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: onTeal,
      child: Scaffold(
        backgroundColor: Palette.teal,
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(22),
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: AutofillGroup(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    const SizedBox(height: 12),
                    Row(children: [
                      Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(color: Palette.coral, borderRadius: BorderRadius.circular(14)),
                        child: const Icon(Icons.home_repair_service_rounded, color: Colors.white),
                      ),
                      const SizedBox(width: 12),
                      const Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('EivaaNexus', style: TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w800)),
                        Text('Home care for residents', style: TextStyle(color: Palette.tealMist, fontSize: 13.5)),
                      ]),
                    ]),
                    const SizedBox(height: 34),
                    const Text('Report a problem at home and follow it till it is fixed.',
                        style: TextStyle(color: Colors.white, fontSize: 25, height: 1.25, fontWeight: FontWeight.w800)),
                    const SizedBox(height: 14),
                    const _Point(icon: Icons.photo_camera_outlined, text: 'Tell us what is wrong, with a photo'),
                    const _Point(icon: Icons.track_changes_rounded, text: 'See every step till the work is done'),
                    const _Point(icon: Icons.verified_outlined, text: 'Agree to quotes and sign off the work'),
                    const SizedBox(height: 22),
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(18),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                          const Text('Sign in', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
                          const SizedBox(height: 4),
                          const Muted('Use the mobile number you gave at hand-over or that the service desk recorded for your home.'),
                          const SizedBox(height: 16),
                          TextField(
                            key: const Key('phone'),
                            controller: _phone,
                            keyboardType: TextInputType.phone,
                            textInputAction: _askCompany ? TextInputAction.next : TextInputAction.done,
                            autofillHints: const [AutofillHints.telephoneNumberNational],
                            inputFormatters: [IndianMobileFormatter()],
                            style: const TextStyle(fontSize: 19, letterSpacing: 1.2, fontWeight: FontWeight.w600),
                            decoration: const InputDecoration(labelText: 'Mobile number', prefixText: '+91  ', hintText: '98765 43210', prefixIcon: Icon(Icons.smartphone_rounded)),
                            onChanged: (_) {
                              if (_error != null) setState(() => _error = null);
                            },
                            onSubmitted: (_) => _askCompany ? null : _go(),
                          ),
                          if (_askCompany) ...[
                            const SizedBox(height: 12),
                            TextField(
                              key: const Key('company'),
                              controller: _company,
                              textCapitalization: TextCapitalization.characters,
                              textInputAction: TextInputAction.done,
                              decoration: const InputDecoration(
                                  labelText: 'Company code', prefixIcon: Icon(Icons.apartment_rounded), helperText: 'Printed on your hand-over papers, or ask the service desk.'),
                              onSubmitted: (_) => _go(),
                            ),
                          ],
                          AnimatedSize(
                            duration: const Duration(milliseconds: 180),
                            child: problem == null ? const SizedBox(width: double.infinity) : Padding(padding: const EdgeInsets.only(top: 12), child: NoteBox.bad(problem, key: const Key('sign-in-problem'))),
                          ),
                          const SizedBox(height: 16),
                          FilledButton(
                            key: const Key('sign-in'),
                            onPressed: _working ? null : _go,
                            child: _working
                                ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.4, color: Colors.white))
                                : const Row(mainAxisSize: MainAxisSize.min, children: [Text('Continue'), SizedBox(width: 8), Icon(Icons.arrow_forward_rounded, size: 20)]),
                          ),
                        ]),
                      ),
                    ),
                    const SizedBox(height: 18),
                    const Text('Your number is not recorded? Please call the service desk and ask them to add it to your home.',
                        textAlign: TextAlign.center, style: TextStyle(color: Palette.tealMist, fontSize: 13, height: 1.4)),
                  ]),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Point extends StatelessWidget {
  const _Point({required this.icon, required this.text});
  final IconData icon;
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Row(children: [
          Icon(icon, color: Palette.tealMist, size: 20),
          const SizedBox(width: 10),
          Expanded(child: Text(text, style: const TextStyle(color: Colors.white, fontSize: 14.5))),
        ]),
      );
}

/// Keeps a mobile number as ten digits shown "98765 43210". A pasted +91 or a leading 0 is dropped.
class IndianMobileFormatter extends TextInputFormatter {
  static String digitsOf(String text) {
    var d = text.replaceAll(RegExp(r'[^0-9]'), '');
    if (d.length == 12 && d.startsWith('91')) {
      d = d.substring(2); // +91 98765 43210, pasted
    } else if (d.length == 11 && d.startsWith('0')) {
      d = d.substring(1); // 098765 43210
    }
    return d.length > 10 ? d.substring(0, 10) : d; // an eleventh digit typed is not taken
  }

  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    final d = digitsOf(newValue.text);
    final shown = d.length > 5 ? '${d.substring(0, 5)} ${d.substring(5)}' : d;
    return TextEditingValue(text: shown, selection: TextSelection.collapsed(offset: shown.length));
  }
}
