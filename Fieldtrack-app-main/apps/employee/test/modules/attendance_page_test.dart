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

  testWidgets('Attendance header keeps black controls and blue profile', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(home: EmployeeAttendancePage(onOpenProfile: () {})),
    );
    await tester.pumpAndSettle();

    final appBar = tester.widget<AppBar>(find.byType(AppBar));
    expect(appBar.foregroundColor, Colors.black);
    expect(tester.widget<Text>(find.text('Attendance')).style?.color,
        Colors.black);
    expect(find.byTooltip('Back'), findsOneWidget);
    expect(find.byTooltip('Notifications'), findsOneWidget);
    expect(find.byTooltip('Export attendance'), findsOneWidget);
    expect(find.text('Export'), findsOneWidget);
    expect(find.byTooltip('Profile menu'), findsOneWidget);
    expect(
      tester
          .widget<Icon>(
            find.descendant(
              of: find.byType(AppBar),
              matching: find.byIcon(Icons.calendar_month_rounded),
            ),
          )
          .color,
      Colors.black,
    );
    expect(
      tester
          .widget<Icon>(
            find.descendant(
              of: find.byTooltip('Back'),
              matching: find.byType(Icon),
            ),
          )
          .color,
      Colors.black,
    );
    expect(tester.widget<Text>(find.text('Export')).style?.color, Colors.black);
    expect(
      tester.widget<Icon>(find.byIcon(Icons.download_rounded)).color,
      Colors.black,
    );
    expect(
      find.byWidgetPredicate(
        (widget) =>
            widget is CircleAvatar &&
            widget.backgroundColor == const Color(0xFFE5F0FF),
      ),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });
}
