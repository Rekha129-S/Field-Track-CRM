import 'package:employee/modules/leads_page.dart';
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

  testWidgets('Create Lead keeps the form fields and company validation',
      (tester) async {
    tester.view.physicalSize = const Size(393, 852);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      const MaterialApp(
        home: LeadEditorPage(canAssign: false, employees: []),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Create Lead'), findsOneWidget);
    expect(find.text('Client Information'), findsOneWidget);
    expect(find.text('Company / Client Name *'), findsOneWidget);
    expect(find.text('Enter company or client name'), findsOneWidget);
    expect(find.text('Contact Person'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('Save Lead'));
    await tester.pumpAndSettle();

    expect(find.text('Enter a company or client name'), findsOneWidget);
  });
}
