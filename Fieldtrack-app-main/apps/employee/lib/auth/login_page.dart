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
  bool _showPassword = false;
  bool _rememberMe = false;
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

  Future<void> _sendPasswordReset() async {
    final email = _email.text.trim();
    if (email.isEmpty) {
      setState(() => _error = 'Enter your email address first.');
      return;
    }

    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await Supabase.instance.client.auth.resetPasswordForEmail(email);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
              'If an account exists for this email, a reset link is on its way.'),
        ),
      );
    } catch (error) {
      if (mounted) setState(() => _error = _authError(error));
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
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final wide = constraints.maxWidth >= 760;
            final form = _signInCard(context);
            return SingleChildScrollView(
              padding: EdgeInsets.symmetric(horizontal: wide ? 36 : 0),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight: wide ? constraints.maxHeight : 0,
                ),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 1040),
                    child: wide
                        ? Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              Expanded(child: _brandPanel(context)),
                              const SizedBox(width: 36),
                              SizedBox(
                                width: 400,
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    form,
                                    _LoginFooter(
                                      showRoute: false,
                                      onSignUp: _busy
                                          ? null
                                          : () => setState(() {
                                                _showSignUp = true;
                                                _error = null;
                                              }),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          )
                        : Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              _brandPanel(context),
                              Padding(
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 18),
                                child: form,
                              ),
                              _LoginFooter(
                                onSignUp: _busy
                                    ? null
                                    : () => setState(() {
                                          _showSignUp = true;
                                          _error = null;
                                        }),
                              ),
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

  Widget _brandPanel(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Padding(
          padding: EdgeInsets.fromLTRB(22, 18, 22, 4),
          child: _LoginBrandLockup(),
        ),
        SizedBox(
          height: width < 380 ? 224 : 252,
          child: LayoutBuilder(
            builder: (context, constraints) => Stack(
              clipBehavior: Clip.hardEdge,
              children: [
                Positioned.fill(
                  child: CustomPaint(painter: _LoginHeroPainter()),
                ),
                Positioned(
                  left: 22,
                  top: 28,
                  width: constraints.maxWidth * 0.54,
                  child: RichText(
                    text: TextSpan(
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.onSurface,
                        fontSize: width < 380 ? 25 : 28,
                        fontWeight: FontWeight.w900,
                        height: 1.06,
                        letterSpacing: -0.7,
                      ),
                      children: const [
                        TextSpan(text: 'Manage your\nfield operations,\n'),
                        TextSpan(
                          text: 'anywhere',
                          style: TextStyle(color: FtTheme.emerald),
                        ),
                      ],
                    ),
                  ),
                ),
                Positioned(
                  right: 0,
                  bottom: -2,
                  width: constraints.maxWidth * 0.58,
                  height: constraints.maxHeight,
                  child: const _FieldWorkerIllustration(),
                ),
              ],
            ),
          ),
        ),
        const _LoginFeatureRow(),
      ],
    );
  }

  Widget _signInCard(BuildContext context) => FtCard(
        padding: const EdgeInsets.fromLTRB(22, 24, 22, 18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Welcome back',
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: Theme.of(context).colorScheme.onSurface,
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
            const SizedBox(height: 20),
            TextField(
              controller: _email,
              keyboardType: TextInputType.emailAddress,
              autofillHints: const [AutofillHints.email],
              decoration: const InputDecoration(
                hintText: 'Email',
                prefixIcon: FtAppIcon(Icons.email_outlined),
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _password,
              obscureText: !_showPassword,
              autofillHints: const [AutofillHints.password],
              decoration: InputDecoration(
                hintText: 'Password',
                prefixIcon: const FtAppIcon(Icons.lock_outline_rounded),
                suffixIcon: IconButton(
                  tooltip: _showPassword ? 'Hide password' : 'Show password',
                  onPressed: () =>
                      setState(() => _showPassword = !_showPassword),
                  icon: FtAppIcon(
                    _showPassword
                        ? Icons.visibility_outlined
                        : Icons.visibility_off_outlined,
                  ),
                ),
              ),
              onSubmitted: (_) => _busy ? null : _submit(),
            ),
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(_error!, style: const TextStyle(color: Colors.red)),
            ],
            const SizedBox(height: 8),
            Row(
              children: [
                SizedBox(
                  width: 22,
                  height: 22,
                  child: Checkbox(
                    value: _rememberMe,
                    activeColor: FtTheme.emerald,
                    side: const BorderSide(
                      color: Color(0xFFB9C2D1),
                      width: 1.5,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(4),
                    ),
                    onChanged: _busy
                        ? null
                        : (value) =>
                            setState(() => _rememberMe = value ?? false),
                  ),
                ),
                const SizedBox(width: 6),
                Text(
                  'Remember me',
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurface,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: TextButton(
                      onPressed: _busy ? null : _sendPasswordReset,
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 2),
                        minimumSize: const Size(0, 40),
                        foregroundColor: FtTheme.emerald,
                      ),
                      child: const FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          'Forgot password?',
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            FilledButton(
              onPressed: _busy ? null : _submit,
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(58),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(_busy ? 'Signing in…' : 'Sign In'),
                  const SizedBox(width: 10),
                  const FtAppIcon(Icons.arrow_forward_rounded),
                ],
              ),
            ),
          ],
        ),
      );
}

class _LoginBrandLockup extends StatelessWidget {
  const _LoginBrandLockup();

  @override
  Widget build(BuildContext context) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color: const Color(0xFF1557D5),
              borderRadius: BorderRadius.circular(16),
            ),
            child: const Icon(
              Icons.location_on_rounded,
              color: Colors.white,
              size: 31,
            ),
          ),
          const SizedBox(width: 11),
          Flexible(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'FieldTrack',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurface,
                    fontSize: 23,
                    height: 1,
                    fontWeight: FontWeight.w900,
                    letterSpacing: -.6,
                  ),
                ),
                SizedBox(height: 4),
                Text(
                  'by OnTym',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ],
      );
}

class _LoginFeatureRow extends StatelessWidget {
  const _LoginFeatureRow();

  @override
  Widget build(BuildContext context) => const Padding(
        padding: EdgeInsets.fromLTRB(14, 8, 14, 18),
        child: Row(
          children: [
            Expanded(
              child: _LoginFeature(
                icon: Icons.groups_2_outlined,
                title: 'HRM',
                subtitle: 'People & Attendance',
              ),
            ),
            _FeatureDivider(),
            Expanded(
              child: _LoginFeature(
                icon: Icons.handshake_outlined,
                title: 'CRM',
                subtitle: 'Leads, Deals & Quotes',
              ),
            ),
            _FeatureDivider(),
            Expanded(
              child: _LoginFeature(
                icon: Icons.location_on_outlined,
                title: 'Field Visits',
                subtitle: 'Plan, Track & Record',
              ),
            ),
          ],
        ),
      );
}

class _LoginFeature extends StatelessWidget {
  const _LoginFeature({
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  final IconData icon;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) => Column(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: const Color(0xFFE5F0FF),
              borderRadius: BorderRadius.circular(14),
            ),
            child: FtAppIcon(icon, color: FtTheme.emerald, size: 25),
          ),
          const SizedBox(height: 6),
          Text(
            title,
            textAlign: TextAlign.center,
            maxLines: 1,
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurface,
              fontSize: 14,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              subtitle,
              textAlign: TextAlign.center,
              maxLines: 1,
              style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                  fontSize: 10),
            ),
          ),
        ],
      );
}

class _FeatureDivider extends StatelessWidget {
  const _FeatureDivider();

  @override
  Widget build(BuildContext context) => Container(
        width: 1,
        height: 66,
        margin: const EdgeInsets.symmetric(horizontal: 4),
        color: const Color(0xFFD9E2EF),
      );
}

class _LoginFooter extends StatelessWidget {
  const _LoginFooter({
    required this.onSignUp,
    this.showRoute = true,
  });

  final VoidCallback? onSignUp;
  final bool showRoute;

  @override
  Widget build(BuildContext context) => Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
            child: Row(
              children: [
                const Expanded(child: Divider()),
                Flexible(
                  child: TextButton(
                    onPressed: onSignUp,
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                    ),
                    child: const FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        'New employee? Create an account',
                        textAlign: TextAlign.center,
                        maxLines: 1,
                      ),
                    ),
                  ),
                ),
                const Expanded(child: Divider()),
              ],
            ),
          ),
          if (showRoute)
            SizedBox(
              height: 72,
              child: Stack(
                children: [
                  Positioned.fill(
                    child: CustomPaint(painter: _LoginRoutePainter()),
                  ),
                  const Positioned(
                    left: 46,
                    bottom: 8,
                    child: FtAppIcon(
                      Icons.location_on_rounded,
                      color: FtTheme.emerald,
                      size: 36,
                    ),
                  ),
                  const Positioned(
                    right: 70,
                    bottom: 7,
                    child: FtAppIcon(
                      Icons.directions_car_filled_rounded,
                      color: Color(0xFF3B82F6),
                      size: 42,
                    ),
                  ),
                ],
              ),
            ),
        ],
      );
}

class _LoginHeroPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final background = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFFFAFCFF), Color(0xFFEAF4FF)],
      ).createShader(Offset.zero & size);
    canvas.drawRect(Offset.zero & size, background);

    final glow = Paint()
      ..color = const Color(0xFFDCEBFF).withValues(alpha: .72);
    canvas.drawCircle(
      Offset(size.width * .93, size.height * .32),
      size.height * .64,
      glow,
    );

    final skyline = Paint()..color = const Color(0xFFD7E8FC);
    for (final building in [
      Rect.fromLTWH(size.width * .58, size.height * .56, 20, size.height * .44),
      Rect.fromLTWH(size.width * .66, size.height * .42, 27, size.height * .58),
      Rect.fromLTWH(size.width * .77, size.height * .62, 18, size.height * .38),
      Rect.fromLTWH(size.width * .86, size.height * .48, 25, size.height * .52),
      Rect.fromLTWH(size.width * .95, size.height * .67, 16, size.height * .33),
    ]) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(building, const Radius.circular(3)),
        skyline,
      );
    }

    final hill = Path()
      ..moveTo(0, size.height * .9)
      ..quadraticBezierTo(
        size.width * .28,
        size.height * .72,
        size.width * .52,
        size.height * .91,
      )
      ..quadraticBezierTo(
        size.width * .77,
        size.height * 1.06,
        size.width,
        size.height * .82,
      )
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(hill, Paint()..color = const Color(0xFFDCEBFF));
  }

  @override
  bool shouldRepaint(covariant _LoginHeroPainter oldDelegate) => false;
}

class _FieldWorkerIllustration extends StatelessWidget {
  const _FieldWorkerIllustration();

  @override
  Widget build(BuildContext context) => ClipRect(
        child: Align(
          alignment: Alignment.bottomRight,
          child: Image.asset(
            'assets/login/field_worker_transparent.png',
            fit: BoxFit.contain,
            alignment: Alignment.bottomRight,
            filterQuality: FilterQuality.high,
          ),
        ),
      );
}

class _LoginRoutePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final hill = Path()
      ..moveTo(0, size.height * .55)
      ..quadraticBezierTo(
        size.width * .24,
        size.height * .05,
        size.width * .5,
        size.height * .58,
      )
      ..quadraticBezierTo(
        size.width * .78,
        size.height * 1.02,
        size.width,
        size.height * .34,
      )
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(hill, Paint()..color = const Color(0xFFE4F1FF));

    final road = Path()
      ..moveTo(size.width * .13, size.height * .71)
      ..cubicTo(
        size.width * .32,
        size.height * .88,
        size.width * .43,
        size.height * .4,
        size.width * .68,
        size.height * .62,
      );
    canvas.drawPath(
      road,
      Paint()
        ..color = const Color(0xFF3B82F6)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
  }

  @override
  bool shouldRepaint(covariant _LoginRoutePainter oldDelegate) => false;
}
