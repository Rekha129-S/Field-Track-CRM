import 'package:employee/modules/quotation_page.dart';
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

  testWidgets('quotation examples remain visible while saved data loads',
      (tester) async {
    tester.view.physicalSize = const Size(393, 852);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      const MaterialApp(home: QuotationCreatorPage()),
    );
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('PREVIEW EXAMPLES · NOT SAVED'), findsOneWidget);
    await tester.drag(find.byType(ListView).first, const Offset(0, -900));
    await tester.pump();
    expect(find.text('QT-0024'), findsOneWidget);
  });

  testWidgets('quotation editor exposes selectable and editable details',
      (tester) async {
    tester.view.physicalSize = const Size(393, 852);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      const MaterialApp(home: QuotationCreatorPage()),
    );
    await tester.tap(find.text('Create Quotation').last);
    await tester.pumpAndSettle();

    expect(
      find.byWidgetPredicate(
        (widget) =>
            widget is DropdownButtonFormField<String?> &&
            widget.decoration.labelText == 'Contact',
      ),
      findsOneWidget,
    );
    expect(
      find.byWidgetPredicate(
        (widget) =>
            widget is DropdownButtonFormField<String?> &&
            widget.decoration.labelText == 'Related Lead',
      ),
      findsOneWidget,
    );

    final dealInput = find.ancestor(
      of: find.text('Related Deal'),
      matching: find.byType(TextField),
    );
    expect(dealInput, findsOneWidget);
    expect(tester.widget<TextField>(dealInput).readOnly, isFalse);
    expect(find.text('Quotation Date *'), findsOneWidget);
    expect(find.text('Valid Until *'), findsOneWidget);
    for (final label in [
      'Related Lead',
      'Quotation Date *',
      'Valid Until *',
      'Quotation No. *',
    ]) {
      final labelFinder = find.text(label);
      await tester.ensureVisible(labelFinder);
      await tester.pump();
      final field = find.ancestor(
        of: labelFinder,
        matching: find.byType(InputDecorator),
      );
      expect(tester.getSize(field.first).height, greaterThanOrEqualTo(64));
    }
    expect(tester.takeException(), isNull);
  });

  test('quotation pipeline filters by customer/title and real status', () {
    final sent = _quotation(
      id: 'quote-1',
      customerName: 'Metro Retail',
      title: 'Store launch',
      status: 'sent',
    );
    final accepted = _quotation(
      id: 'quote-2',
      customerName: 'Nova Traders',
      title: 'Supply renewal',
      status: 'accepted',
    );
    final quotations = [sent, accepted];

    expect(
      filterQuotations(quotations, query: 'METRO', status: 'sent'),
      [sent],
    );
    expect(filterQuotations(quotations, query: 'renewal'), [accepted]);
    expect(
      filterQuotations(quotations, status: 'rejected'),
      isEmpty,
    );
  });
}

QuotationItem _quotation({
  required String id,
  required String customerName,
  required String title,
  required String status,
}) {
  return QuotationItem(
    id: id,
    customerName: customerName,
    title: title,
    lines: const [],
    total: 0,
    status: status,
    createdAt: '',
  );
}
