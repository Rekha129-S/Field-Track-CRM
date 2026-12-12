import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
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

class FieldTrackApp extends StatefulWidget {
  const FieldTrackApp({super.key});

  @override
  State<FieldTrackApp> createState() => _FieldTrackAppState();
}

class _FieldTrackAppState extends State<FieldTrackApp> {
  ThemeMode _themeMode = ThemeMode.light;
  Locale _locale = const Locale('en');
  StreamSubscription<AuthState>? _authSubscription;

  @override
  void initState() {
    super.initState();
    if (AppConfig.hasSupabase) {
      _applyPreferences(FtSupabase.user);
      _authSubscription = FtSupabase.onAuthStateChange.listen(
        (state) => _applyPreferences(state.session?.user),
      );
    }
  }

  @override
  void dispose() {
    _authSubscription?.cancel();
    super.dispose();
  }

  void _applyPreferences(User? user) {
    final metadata = user?.userMetadata ?? const <String, dynamic>{};
    final themeMode = metadata['theme_preference'] == 'Dark'
        ? ThemeMode.dark
        : ThemeMode.light;
    final locale = _localeFor(metadata['language_preference'] as String?);
    if (themeMode == _themeMode && locale == _locale) return;
    setState(() {
      _themeMode = themeMode;
      _locale = locale;
    });
  }

  Locale _localeFor(String? language) {
    final languageCode = switch (language) {
      'Hindi' => 'hi',
      'Kannada' => 'kn',
      'Tamil' => 'ta',
      _ => 'en',
    };
    return Locale(languageCode);
  }

  void _setThemePreference(String preference) {
    setState(() {
      _themeMode = preference == 'Dark' ? ThemeMode.dark : ThemeMode.light;
    });
  }

  void _setLanguagePreference(String preference) {
    setState(() => _locale = _localeFor(preference));
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Fildo',
      debugShowCheckedModeBanner: false,
      theme: FtTheme.light(),
      darkTheme: FtTheme.dark(),
      themeMode: _themeMode,
      locale: _locale,
      supportedLocales: const [
        Locale('en'),
        Locale('hi'),
        Locale('kn'),
        Locale('ta'),
      ],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: _Root(
        onThemePreferenceChanged: _setThemePreference,
        onLanguagePreferenceChanged: _setLanguagePreference,
      ),
    );
  }
}

class _Root extends StatefulWidget {
  const _Root({
    required this.onThemePreferenceChanged,
    required this.onLanguagePreferenceChanged,
  });

  final ValueChanged<String> onThemePreferenceChanged;
  final ValueChanged<String> onLanguagePreferenceChanged;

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
                child: FtCard(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      FtBrandLockup(centered: true),
                      SizedBox(height: 20),
                      FtAppIcon(
                        Icons.settings_suggest_outlined,
                        color: FtTheme.emeraldDark,
                        size: 38,
                      ),
                      SizedBox(height: 12),
                      Text(
                        'Setup required',
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.onSurface,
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
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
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
            onThemePreferenceChanged: widget.onThemePreferenceChanged,
            onLanguagePreferenceChanged: widget.onLanguagePreferenceChanged,
            onSignedOut: () => setState(() {}),
          );
        }
        return LoginPage(onLoggedIn: () => setState(() {}));
      },
    );
  }
}
