import 'package:flutter/material.dart';
import 'package:ft_supabase/ft_supabase.dart';
import 'package:ft_ui/ft_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'auth/login_page.dart';
import 'config/app_config.dart';
import 'dashboard/dashboard_page.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  if (AppConfig.hasSupabase) {
    await FtSupabase.init(
      url: AppConfig.supabaseUrl,
      anonKey: AppConfig.supabaseAnonKey,
    );
  }

  runApp(const FieldTrackApp());
}

class FieldTrackApp extends StatelessWidget {
  const FieldTrackApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'FieldTrack',
      debugShowCheckedModeBanner: false,
      theme: FtTheme.light(),
      home: const _Root(),
    );
  }
}

class _Root extends StatefulWidget {
  const _Root();

  @override
  State<_Root> createState() => _RootState();
}

class _RootState extends State<_Root> {
  @override
  Widget build(BuildContext context) {
    if (!AppConfig.hasSupabase) {
      return Scaffold(
        backgroundColor: FtTheme.slate50,
        body: SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 460),
                child: const FtCard(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      FtBrandLockup(centered: true),
                      SizedBox(height: 20),
                      Icon(
                        Icons.settings_suggest_outlined,
                        color: FtTheme.emeraldDark,
                        size: 38,
                      ),
                      SizedBox(height: 12),
                      Text(
                        'Setup required',
                        style: TextStyle(
                          color: FtTheme.navy,
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      SizedBox(height: 8),
                      Text(
                        'This build is not configured.\n\n'
                        'Build the app with SUPABASE_URL, SUPABASE_ANON_KEY and '
                        'FACE_VERIFY_URL (see README).',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: FtTheme.slate700,
                          height: 1.45,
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

    return StreamBuilder<AuthState>(
      stream: FtSupabase.onAuthStateChange,
      builder: (context, _) {
        final session = FtSupabase.session;
        if (session != null) {
          return DashboardPage(
            key: ValueKey(session.user.id),
            onSignedOut: () => setState(() {}),
          );
        }
        return LoginPage(onLoggedIn: () => setState(() {}));
      },
    );
  }
}
