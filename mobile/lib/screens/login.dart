import 'package:flutter/material.dart';

import '../session.dart';
import '../theme.dart';
import '../format.dart';
import '../i18n.dart';
import '../widgets/common.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _user = TextEditingController();
  final _pass = TextEditingController();
  String? _error;
  bool _busy = false;

  Future<void> _submit() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await session.login(_user.text.trim(), _pass.text);
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final dark = Theme.of(context).brightness == Brightness.dark;
    return AppBackground(
      child: Scaffold(
        body: SafeArea(
          child: Stack(children: [
            Align(
              alignment: Alignment.topRight,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  const LangButton(),
                  const SizedBox(width: 8),
                  IconButton.outlined(
                    tooltip: dark ? tr('Light mode') : tr('Dark mode'),
                    onPressed: () => themeController.toggle(Theme.of(context).brightness),
                    icon: Icon(dark ? Icons.light_mode_outlined : Icons.dark_mode_outlined),
                  ),
                ]),
              ),
            ),
            Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(20),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 420),
                  child: GlassCard(
                    padding: const EdgeInsets.fromLTRB(22, 26, 22, 18),
                    child: AutofillGroup(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                        Image.asset('assets/logo.png', height: 150),
                        const SizedBox(height: 14),
                        Text(productName,
                            textAlign: TextAlign.center, style: TextStyle(fontSize: 21, fontWeight: FontWeight.w700)),
                        const SizedBox(height: 4),
                        Text(tr('Welcome back! Please sign in to continue.'),
                            textAlign: TextAlign.center, style: TextStyle(color: p.muted)),
                        const SizedBox(height: 22),
                        if (_error != null) Banner2(_error!),
                        TextField(
                          controller: _user,
                          decoration: InputDecoration(labelText: tr('Username')),
                          autofillHints: const [AutofillHints.username],
                          autocorrect: false,
                          textInputAction: TextInputAction.next,
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: _pass,
                          decoration: InputDecoration(labelText: tr('Password')),
                          obscureText: true,
                          autofillHints: const [AutofillHints.password],
                          onSubmitted: (_) => _submit(),
                        ),
                        const SizedBox(height: 18),
                        FilledButton(onPressed: _busy ? null : _submit, child: Text(_busy ? tr('Signing in…') : tr('Login'))),
                        const SizedBox(height: 8),
                        const SizedBox(height: 6),
                        Text.rich(
                          TextSpan(children: [
                            TextSpan(text: 'Powered by ', style: TextStyle(color: p.muted, fontSize: 12)),
                            TextSpan(text: 'Zayrove Technologies', style: TextStyle(color: p.ink2, fontSize: 12, fontWeight: FontWeight.w600)),
                          ]),
                          textAlign: TextAlign.center,
                        ),
                      ]),
                    ),
                  ),
                ),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}
