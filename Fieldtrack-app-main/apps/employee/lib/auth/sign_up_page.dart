import 'package:flutter/material.dart';
import 'package:ft_supabase/ft_supabase.dart';
import 'package:ft_ui/ft_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class EmployeeSignUpPage extends StatefulWidget {
  const EmployeeSignUpPage({
    super.key,
    required this.onBack,
    required this.onLoggedIn,
  });

  final VoidCallback onBack;
  final VoidCallback onLoggedIn;

  @override
  State<EmployeeSignUpPage> createState() => _EmployeeSignUpPageState();
}

class _EmployeeSignUpPageState extends State<EmployeeSignUpPage> {
  final _name = TextEditingController();
  final _employeeCode = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirmPassword = TextEditingController();
  bool _busy = false;
  String? _error;
  String? _message;

  @override
  void dispose() {
    _name.dispose();
    _employeeCode.dispose();
    _email.dispose();
    _password.dispose();
    _confirmPassword.dispose();
    super.dispose();
  }

  Future<void> _signUp() async {
    final name = _name.text.trim();
    final employeeCode = _employeeCode.text.trim();
    final email = _email.text.trim();
    final password = _password.text;
    if (name.isEmpty || employeeCode.isEmpty || email.isEmpty) {
      setState(() {
        _error = 'Enter your name, employee ID, and email.';
        _message = null;
      });
      return;
    }
    if (password.length < 8) {
      setState(() {
        _error = 'Use a password with at least 8 characters.';
        _message = null;
      });
      return;
    }
    if (password != _confirmPassword.text) {
      setState(() {
        _error = 'The passwords do not match.';
        _message = null;
      });
      return;
    }

    setState(() {
      _busy = true;
      _error = null;
      _message = null;
    });
    try {
      final response = await AuthRepository().signUpEmployee(
        fullName: name,
        employeeCode: employeeCode,
        email: email,
        password: password,
      );
      if (!mounted) return;
      if (response.user == null) {
        setState(() {
          _busy = false;
          _error =
              'Supabase did not create an account. Check the email and employee ID, '
              'or contact your manager.';
        });
        return;
      }
      if (response.session != null) {
        widget.onLoggedIn();
        return;
      }
      setState(() {
        _busy = false;
        _password.clear();
        _confirmPassword.clear();
        _message =
            'Account created. Check your email to confirm it, then sign in.';
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = error is AuthException ? error.message : error.toString();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Back to sign in',
          onPressed: _busy ? null : widget.onBack,
          icon: const FtAppIcon(Icons.arrow_back),
        ),
        title: const Text('Create employee account'),
      ),
      body: Container(
        color: FtTheme.slate50,
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 480),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const FtBrandLockup(centered: true),
                    const SizedBox(height: 18),
                    FtCard(
                      padding: const EdgeInsets.all(22),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            'Employee details',
                            style: Theme.of(context)
                                .textTheme
                                .titleLarge
                                ?.copyWith(fontWeight: FontWeight.w800),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Your Fildo account, attendance, and face registration '
                            'are linked to this email and employee ID.',
                            style: TextStyle(
                              color: Theme.of(context)
                                  .colorScheme
                                  .onSurfaceVariant,
                              height: 1.4,
                            ),
                          ),
                          const SizedBox(height: 18),
                          TextField(
                            controller: _name,
                            enabled: !_busy,
                            textCapitalization: TextCapitalization.words,
                            autofillHints: const [AutofillHints.name],
                            decoration: const InputDecoration(
                              labelText: 'Full name',
                              prefixIcon:
                                  FtAppIcon(Icons.person_outline_rounded),
                            ),
                          ),
                          const SizedBox(height: 12),
                          TextField(
                            controller: _employeeCode,
                            enabled: !_busy,
                            textCapitalization: TextCapitalization.characters,
                            decoration: const InputDecoration(
                              labelText: 'Employee ID',
                              hintText: 'For example, FT-100',
                              prefixIcon: FtAppIcon(Icons.badge_outlined),
                            ),
                          ),
                          const SizedBox(height: 12),
                          TextField(
                            controller: _email,
                            enabled: !_busy,
                            keyboardType: TextInputType.emailAddress,
                            autofillHints: const [AutofillHints.newUsername],
                            decoration: const InputDecoration(
                              labelText: 'Email',
                              prefixIcon: FtAppIcon(Icons.email_outlined),
                            ),
                          ),
                          const SizedBox(height: 12),
                          TextField(
                            controller: _password,
                            enabled: !_busy,
                            obscureText: true,
                            autofillHints: const [AutofillHints.newPassword],
                            decoration: const InputDecoration(
                              labelText: 'Password (at least 8 characters)',
                              prefixIcon: FtAppIcon(Icons.lock_outline_rounded),
                            ),
                          ),
                          const SizedBox(height: 12),
                          TextField(
                            controller: _confirmPassword,
                            enabled: !_busy,
                            obscureText: true,
                            decoration: const InputDecoration(
                              labelText: 'Confirm password',
                              prefixIcon: FtAppIcon(Icons.lock_reset_rounded),
                            ),
                            onSubmitted: (_) => _busy ? null : _signUp(),
                          ),
                          if (_error != null) ...[
                            const SizedBox(height: 12),
                            Text(
                              _error!,
                              style: const TextStyle(color: Colors.red),
                            ),
                          ],
                          if (_message != null) ...[
                            const SizedBox(height: 12),
                            Text(
                              _message!,
                              style: const TextStyle(
                                color: FtTheme.emeraldDark,
                              ),
                            ),
                          ],
                          const SizedBox(height: 18),
                          FilledButton(
                            onPressed: _busy ? null : _signUp,
                            child: Text(
                              _busy ? 'Creating account…' : 'Create account',
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
