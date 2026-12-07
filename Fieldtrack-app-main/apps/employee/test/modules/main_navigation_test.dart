import 'package:employee/home/app_shell.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('main navigation stays visible and reports selected module',
      (tester) async {
    var selectedIndex = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          bottomNavigationBar: FieldTrackMainNavigationBar(
            selectedIndex: 2,
            onDestinationSelected: (index) => selectedIndex = index,
          ),
        ),
      ),
    );

    for (final label in ['Home', 'Leads', 'Visits', 'Deals', 'More']) {
      expect(find.text(label), findsOneWidget);
    }

    await tester.tap(find.text('Deals'));
    expect(selectedIndex, 3);
  });
}
