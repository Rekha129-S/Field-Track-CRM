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

  testWidgets('Expenses header uses white styling and keeps profile actions', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(home: ExpensesPage(onOpenProfile: () {})),
    );
    await tester.pumpAndSettle();

    final appBar = tester.widget<AppBar>(find.byType(AppBar));
    expect(appBar.backgroundColor, Colors.white);
    expect(appBar.foregroundColor, Colors.black);
    expect(find.text('Expenses'), findsOneWidget);
    expect(find.text('Track and manage your expenses'), findsOneWidget);
    expect(find.text('My Expenses'), findsOneWidget);
    expect(find.text('This Month'), findsOneWidget);
    expect(find.text('Keep your expenses organized!'), findsOneWidget);
    expect(find.text('Add new expenses or track your pending ones.'),
        findsOneWidget);
    expect(find.byTooltip('Back'), findsOneWidget);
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
    expect(find.byTooltip('Notifications'), findsOneWidget);
    expect(find.byTooltip('Profile menu'), findsOneWidget);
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
