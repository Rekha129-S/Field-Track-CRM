import 'package:employee/profile/profile_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ft_supabase/ft_supabase.dart';
import 'package:ft_ui/ft_ui.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/shared_preferences'),
      (call) async => call.method == 'getAll' ? <String, Object>{} : null,
    );
    await FtSupabase.init(
      url: 'https://example.supabase.co',
      anonKey: 'test-key',
    );
  });

  testWidgets('dark theme is applied to shared cards and input fields',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: FtTheme.light(),
        darkTheme: FtTheme.dark(),
        themeMode: ThemeMode.dark,
        home: const Scaffold(
          body: FtCard(
            child: TextField(decoration: InputDecoration(labelText: 'Name')),
          ),
        ),
      ),
    );

    final card = tester.widget<Material>(
      find.descendant(
        of: find.byType(FtCard),
        matching: find.byType(Material),
      ),
    );
    expect(card.color, const Color(0xFF172033));

    final inputDecorator = tester.widget<InputDecorator>(
      find.byType(InputDecorator),
    );
    expect(
      inputDecorator.decoration.fillColor,
      const Color(0xFF1E293B),
    );
  });

  testWidgets('profile theme and settings rows respond to taps',
      (tester) async {
    tester.view.physicalSize = const Size(393, 852);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    var notificationsOpened = false;
    await tester.pumpWidget(
      MaterialApp(
        theme: FtTheme.light(),
        darkTheme: FtTheme.dark(),
        themeMode: ThemeMode.dark,
        home: ProfilePage(
          profile: null,
          face: null,
          onOpenLiveTracking: () {},
          onSignOut: () {},
          onOpenNotifications: () => notificationsOpened = true,
          onThemePreferenceChanged: (_) {},
          onLanguagePreferenceChanged: (_) {},
        ),
      ),
    );

    final profileScaffold = tester.widget<Scaffold>(find.byType(Scaffold));
    expect(profileScaffold.backgroundColor, const Color(0xFF0B1220));

    await tester.dragUntilVisible(
      find.text('Theme'),
      find.byType(ListView),
      const Offset(0, -350),
    );
    await tester.tap(find.text('Theme'));
    await tester.pumpAndSettle();
    expect(find.text('Light'), findsNWidgets(2));
    expect(find.text('Dark'), findsOneWidget);
    await tester.tap(find.text('Dark'));
    await tester.pumpAndSettle();
    expect(find.text('Sign in to save this preference.'), findsOneWidget);

    await tester.dragUntilVisible(
      find.text('Notifications'),
      find.byType(ListView),
      const Offset(0, -350),
    );
    await tester.tap(find.text('Notifications'));
    await tester.pumpAndSettle();
    expect(notificationsOpened, isTrue);

    await tester.dragUntilVisible(
      find.text('Privacy & Security'),
      find.byType(ListView),
      const Offset(0, -350),
    );
    await tester.tap(find.text('Privacy & Security'));
    await tester.pumpAndSettle();
    expect(find.text('Face registration'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
