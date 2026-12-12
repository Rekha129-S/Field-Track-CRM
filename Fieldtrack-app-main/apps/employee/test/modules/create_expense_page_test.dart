import 'package:employee/modules/create_flows.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('Add Expense screen matches the phone reference layout', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(393, 852);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      const MaterialApp(
        home: CreateExpensePage(
          attendanceId: 'attendance-id',
          expenseDate: '2026-12-09',
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Add Expense'), findsOneWidget);
    expect(find.text('Track your expenses easily'), findsOneWidget);
    expect(find.text('New expense claim'), findsOneWidget);
    expect(
        find.text('Link it to your attendance · 09 Dec 2026'), findsOneWidget);
    expect(find.text('Choose a Category'), findsOneWidget);
    expect(find.text('Expense Details'), findsOneWidget);
    expect(find.text('Amount (₹)'), findsOneWidget);
    expect(find.text('Description (Optional)'), findsOneWidget);
    expect(find.text('Travel Mode'), findsOneWidget);
    expect(find.text('Expense Date'), findsOneWidget);
    expect(find.text('Attach Receipt (Optional)'), findsOneWidget);
    expect(find.text('JPG, PNG, PDF · Max 5 MB'), findsOneWidget);
    await tester.drag(find.byType(ListView).first, const Offset(0, -1200));
    await tester.pumpAndSettle();
    expect(find.text('Save Expense'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.drag(find.byType(ListView).first, const Offset(0, 1200));
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(find.byType(TextField).first).readOnly,
        isTrue);
    await tester.tap(find.text('Food'));
    await tester.pumpAndSettle();
    expect(find.text('Travel Mode'), findsNothing);
    expect(tester.widget<TextField>(find.byType(TextField).first).readOnly,
        isFalse);
    expect(tester.takeException(), isNull);
  });
}
