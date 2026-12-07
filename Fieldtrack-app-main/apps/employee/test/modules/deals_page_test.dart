import 'package:employee/modules/crm_hrm_pages.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('Deals and Pipeline has a working top-left back button',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const DealsPage(),
                ),
              ),
              child: const Text('Open deals'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open deals'));
    await tester.pumpAndSettle();

    expect(find.text('Deals & Pipeline'), findsOneWidget);
    expect(find.byTooltip('Back'), findsOneWidget);

    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();

    expect(find.text('Open deals'), findsOneWidget);
  });
}
