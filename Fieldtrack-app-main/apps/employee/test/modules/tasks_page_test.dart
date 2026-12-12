import 'package:employee/modules/lists_pages.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ft_supabase/ft_supabase.dart';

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

  testWidgets('Tasks list fits a phone and exposes status filters', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const MaterialApp(home: TasksPage()));
    await tester.pumpAndSettle();

    expect(find.text('Tasks'), findsOneWidget);
    expect(find.byTooltip('Back'), findsOneWidget);
    expect(find.text('Add Task'), findsOneWidget);
    expect(find.text('My Tasks'), findsOneWidget);
    expect(find.text('All'), findsOneWidget);
    expect(find.text('Pending'), findsOneWidget);
    expect(find.text('In Progress'), findsOneWidget);
    expect(find.text('Completed'), findsOneWidget);
    final backIcon = tester.widget<Icon>(
      find.descendant(
        of: find.byTooltip('Back'),
        matching: find.byType(Icon),
      ),
    );
    expect(backIcon.color, Colors.black);

    await tester.tap(find.text('In Progress'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
