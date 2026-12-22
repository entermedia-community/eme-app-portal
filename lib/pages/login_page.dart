import 'package:eme_app_sdk/eme_app_sdk.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class LoginPage extends ConsumerStatefulWidget {
  const LoginPage({super.key});
  @override
  ConsumerState<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends ConsumerState<LoginPage> {
  final _email = TextEditingController();
  final _code = TextEditingController();

  @override
  void dispose() {
    _email.dispose();
    _code.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authProvider);
    final notifier = ref.read(authProvider.notifier);
    final codeStep = auth.isCodeSent;
    final busy = auth.isLoading;

    return Scaffold(
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 380),
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('Sign in', style: Theme.of(context).textTheme.headlineMedium),
                const SizedBox(height: 24),
                if (!codeStep)
                  TextField(
                    controller: _email,
                    keyboardType: TextInputType.emailAddress,
                    autofillHints: const [AutofillHints.email],
                    decoration: const InputDecoration(labelText: 'Email'),
                    onSubmitted: (_) => _sendCode(notifier),
                  )
                else ...[
                  Text('We emailed a code to ${auth.email ?? _email.text}'),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _code,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Verification code'),
                    onSubmitted: (_) => _login(notifier, auth.email),
                  ),
                ],
                if (auth.status == AuthStatus.needRegistration)
                  const Padding(
                    padding: EdgeInsets.only(top: 12),
                    child: Text('No account found for this email.'),
                  ),
                if (auth.errorMessage != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Text(auth.errorMessage!,
                        style: TextStyle(color: Theme.of(context).colorScheme.error)),
                  ),
                const SizedBox(height: 20),
                FilledButton(
                  onPressed: busy
                      ? null
                      : () => codeStep ? _login(notifier, auth.email) : _sendCode(notifier),
                  child: busy
                      ? const SizedBox(
                          height: 20, width: 20,
                          child: CircularProgressIndicator(strokeWidth: 2))
                      : Text(codeStep ? 'Sign in' : 'Email me a code'),
                ),
                if (codeStep)
                  TextButton(
                    onPressed: busy ? null : notifier.resetFlow,
                    child: const Text('Use a different email'),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _sendCode(AuthNotifier notifier) {
    final email = _email.text.trim();
    if (email.isNotEmpty) notifier.sendUserCode(email: email);
  }

  void _login(AuthNotifier notifier, String? email) {
    final code = _code.text.trim();
    if (code.isNotEmpty) notifier.loginWithCode(email: email ?? _email.text, code: code);
  }
}
