import 'package:employee/modules/crm_hrm_pages.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('HRM dashboard shows screenshot modules and blue profile', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      const MaterialApp(home: HrmPage()),
    );
    await tester.pumpAndSettle();

    expect(
      tester.widget<Scaffold>(find.byType(Scaffold).first).backgroundColor,
      Colors.white,
    );
    expect(find.text('Human Resource Management'), findsOneWidget);
    expect(find.text('Welcome to HRM 👋'), findsOneWidget);
    expect(find.byTooltip('Back'), findsOneWidget);
    final backIcon = tester.widget<Icon>(
      find.byIcon(Icons.arrow_back_rounded),
    );
    expect(backIcon.color, Colors.black);
    expect(find.text('Present'), findsWidgets);
    final statLabels = ['Present', 'On Leave', 'Absent', 'Total Employees'];
    final statCards = statLabels.map((label) {
      final text = tester.widget<Text>(find.text(label).first);
      expect(text.style?.color, Colors.black);
      expect(text.style?.fontWeight, FontWeight.w800);

      final card = find
          .ancestor(
            of: find.text(label).first,
            matching: find.byWidgetPredicate(
              (widget) =>
                  widget is Container &&
                  widget.decoration is BoxDecoration &&
                  (widget.decoration! as BoxDecoration).borderRadius ==
                      BorderRadius.circular(14),
            ),
          )
          .first;
      final decoration =
          tester.widget<Container>(card).decoration! as BoxDecoration;
      expect(decoration.color, Colors.white);
      return tester.getSize(card);
    }).toList();
    expect(statCards.toSet(), hasLength(1));
    expect(find.text('Attendance'), findsOneWidget);
    expect(find.text('Leave'), findsNWidgets(2));
    expect(find.text('Payslips'), findsOneWidget);
    expect(find.text('Employees'), findsOneWidget);

    final overviewTitle = tester.widget<Text>(
      find.text('This Month Overview'),
    );
    expect(overviewTitle.maxLines, 1);
    final weekday = tester.widget<Text>(find.text('Mon'));
    expect(weekday.maxLines, 1);
    expect(weekday.softWrap, isFalse);
    expect(
      tester.getTopLeft(find.text('Attendance Rate')).dy,
      greaterThan(tester.getTopLeft(find.text('92%')).dy),
    );

    final avatar = tester.widget<CircleAvatar>(
      find
          .byWidgetPredicate(
            (widget) =>
                widget is CircleAvatar &&
                widget.backgroundColor == const Color(0xFFE5F0FF),
          )
          .first,
    );
    expect(avatar.backgroundColor, const Color(0xFFE5F0FF));
  });

  testWidgets('Payslips header and help card fit a phone screen', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      const MaterialApp(home: PayslipsPage()),
    );
    await tester.pumpAndSettle();

    expect(find.text('Payslips'), findsNWidgets(2));
    expect(find.byTooltip('Notifications'), findsOneWidget);
    await tester.drag(find.byType(ListView), const Offset(0, -1800));
    await tester.pumpAndSettle();
    expect(tester.widget<Text>(find.text('Need Help?')).maxLines, 1);
    expect(
      tester.widget<Text>(find.text('Contact HR for assistance')).maxLines,
      1,
    );
  });
}
