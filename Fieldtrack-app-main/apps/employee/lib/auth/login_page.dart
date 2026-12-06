import 'package:flutter/material.dart';
import 'package:ft_supabase/ft_supabase.dart';
import 'package:ft_ui/ft_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'sign_up_page.dart';

class LoginPage extends StatefulWidget {
  const LoginPage({
    super.key,
    required this.onLoggedIn,
  });

  final VoidCallback onLoggedIn;

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  late final TextEditingController _email;
  late final TextEditingController _password;
  bool _busy = false;
  bool _showSignUp = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _email = TextEditingController();
    _password = TextEditingController();
  }

  Future<void> _submit() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await AuthRepository().signIn(
        email: _email.text.trim(),
        password: _password.text,
      );
      widget.onLoggedIn();
    } catch (e) {
      if (mounted) setState(() => _error = _authError(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _authError(Object error) {
    if (error is AuthApiException) {
      final message = error.message.toLowerCase();
      if (message.contains('invalid login credentials')) {
        return 'Email or password is incorrect. New employees can create an '
            'account below.';
      }
      if (message.contains('email not confirmed')) {
        return 'Confirm your email using the link we sent, then sign in again.';
      }
      return error.message;
    }
    if (error is AuthException) return error.message;
    return error.toString().replaceFirst('Exception: ', '');
  }

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_showSignUp) {
      return EmployeeSignUpPage(
        onBack: () => setState(() => _showSignUp = false),
        onLoggedIn: widget.onLoggedIn,
      );
    }

    return Scaffold(
      backgroundColor: FtTheme.slate50,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final wide = constraints.maxWidth >= 760;
            final form = _signInCard(context);
            return SingleChildScrollView(
              padding: EdgeInsets.symmetric(
                horizontal: wide ? 36 : 20,
                vertical: 24,
              ),
              child: ConstrainedBox(
                constraints:
                    BoxConstraints(minHeight: constraints.maxHeight - 48),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 1040),
                    child: wide
                        ? Row(
                            children: [
                              Expanded(child: _brandPanel(context)),
                              const SizedBox(width: 36),
                              SizedBox(width: 400, child: form),
                            ],
                          )
                        : Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              _brandPanel(context),
                              const SizedBox(height: 22),
                              form,
                            ],
                          ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _brandPanel(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const FtBrandLockup(),
          const SizedBox(height: 22),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: const Color(0xFFEAF3FF),
              borderRadius: BorderRadius.circular(FtTheme.cardRadius),
              border: Border.all(color: const Color(0xFFD8E8FC)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Field work, connected.',
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                        color: FtTheme.navy,
                        fontWeight: FontWeight.w900,
                        height: 1.08,
                      ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'One clear workspace for your day in the field.',
                  style: TextStyle(color: FtTheme.slate700, height: 1.4),
                ),
                const SizedBox(height: 16),
                const _BrandFeature(
                  icon: Icons.route_outlined,
                  label: 'Plan and record customer visits',
                ),
                const SizedBox(height: 10),
                const _BrandFeature(
                  icon: Icons.location_searching_rounded,
                  label: 'Keep attendance and location together',
                ),
                const SizedBox(height: 10),
                const _BrandFeature(
                  icon: Icons.groups_2_outlined,
                  label: 'Stay connected to your team',
                ),
              ],
            ),
          ),
        ],
      );

  Widget _signInCard(BuildContext context) => FtCard(
        padding: const EdgeInsets.all(22),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Welcome back',
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: FtTheme.slate900,
                  ),
            ),
            const SizedBox(height: 4),
            Text(
              'Sign in to your FieldTrack employee account.',
              style: Theme.of(context)
                  .textTheme
                  .bodyMedium
                  ?.copyWith(color: FtTheme.slate700),
            ),
            const SizedBox(height: 22),
            TextField(
              controller: _email,
              keyboardType: TextInputType.emailAddress,
              autofillHints: const [AutofillHints.email],
              decoration: const InputDecoration(
                labelText: 'Email',
                prefixIcon: Icon(Icons.email_outlined),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _password,
              obscureText: true,
              autofillHints: const [AutofillHints.password],
              decoration: const InputDecoration(
                labelText: 'Password',
                prefixIcon: Icon(Icons.lock_outline_rounded),
              ),
              onSubmitted: (_) => _busy ? null : _submit(),
            ),
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(_error!, style: const TextStyle(color: Colors.red)),
            ],
            const SizedBox(height: 18),
            FilledButton(
              onPressed: _busy ? null : _submit,
              child: Text(_busy ? 'Signing in…' : 'Sign in'),
            ),
            const SizedBox(height: 8),
            TextButton(
              onPressed: _busy
                  ? null
                  : () => setState(() {
                        _showSignUp = true;
                        _error = null;
                      }),
              child: const Text('New employee? Create an account'),
            ),
          ],
        ),
      );
}

class _BrandFeature extends StatelessWidget {
  const _BrandFeature({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) => Row(
        children: [
          Icon(icon, size: 18, color: FtTheme.emeraldDark),
          const SizedBox(width: 9),
          Expanded(
            child: Text(
              label,
              style: const TextStyle(
                color: FtTheme.slate900,
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      );
}
