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
    setState(() {
      _working = true;
      _error = null;
    });
    try {
      await Scope.read(context).signIn(digits, company: _askCompany ? _company.text.trim() : null);
    } on ApiError catch (e) {
      setState(() {
        if (e.code == 'company_needed') _askCompany = true;
        _error = e.message;
      });
    } catch (e) {
      setState(() => _error = '$e');
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = Scope.of(context);
    return Scaffold(
      backgroundColor: Palette.teal,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(22),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                const SizedBox(height: 12),
                Row(children: [
                  Container(
                    width: 46,
                    height: 46,
                    decoration: BoxDecoration(color: Palette.coral, borderRadius: BorderRadius.circular(12)),
                    child: const Icon(Icons.home_repair_service_rounded, color: Colors.white),
                  ),
                  const SizedBox(width: 12),
                  const Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('EivaaNexus', style: TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w800)),
                    Text('Home care for residents', style: TextStyle(color: Color(0xFFB9D6D6), fontSize: 13.5)),
                  ]),
                ]),
                const SizedBox(height: 34),
                const Text('Report a problem at home and follow it till it is fixed.',
                    style: TextStyle(color: Colors.white, fontSize: 24, height: 1.25, fontWeight: FontWeight.w700)),
                const SizedBox(height: 26),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(18),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      const Text('Sign in', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                      const SizedBox(height: 4),
                      const Muted('Use the mobile number you gave at hand-over or that the service desk recorded for your home.'),
                      const SizedBox(height: 16),
                      TextField(
                        key: const Key('phone'),
                        controller: _phone,
                        keyboardType: TextInputType.phone,
                        autofillHints: const [AutofillHints.telephoneNumber],
                        inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9 +]')), LengthLimitingTextInputFormatter(16)],
                        style: const TextStyle(fontSize: 18, letterSpacing: 1),
                        decoration: const InputDecoration(labelText: 'Mobile number', prefixText: '+91  ', hintText: '98765 43210'),
                        onSubmitted: (_) => _go(),
                      ),
                      if (_askCompany) ...[
                        const SizedBox(height: 12),
                        TextField(
                          key: const Key('company'),
                          controller: _company,
                          textCapitalization: TextCapitalization.characters,
                          decoration: const InputDecoration(labelText: 'Company code', helperText: 'Printed on your hand-over papers, or ask the service desk.'),
                          onSubmitted: (_) => _go(),
                        ),
                      ],
                      if (_error != null || state.endedWhy != null) ...[
                        const SizedBox(height: 12),
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(color: Palette.redBg, borderRadius: BorderRadius.circular(10)),
                          child: Text(_error ?? state.endedWhy!, style: const TextStyle(color: Palette.red, fontSize: 14)),
                        ),
                      ],
                      const SizedBox(height: 16),
                      FilledButton(
                        key: const Key('sign-in'),
                        onPressed: _working ? null : _go,
                        child: _working
                            ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.4, color: Colors.white))
                            : const Text('Continue'),
                      ),
                    ]),
                  ),
                ),
                const SizedBox(height: 18),
                const Text('Your number is not recorded? Please call the service desk and ask them to add it to your home.',
                    textAlign: TextAlign.center, style: TextStyle(color: Color(0xFFB9D6D6), fontSize: 13, height: 1.4)),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}
