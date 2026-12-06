import 'package:employee/home/app_shell.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('More shows responsive tappable module cards', (tester) async {
    var opened = false;

    await tester.pumpWidget(
      MaterialApp(
        home: MoreModulesPage(
          modules: [
            ModuleChip(
              id: 'visits',
              label: 'Visits',
              detail: 'Customer visit history',
              icon: Icons.storefront_rounded,
              onTap: () => opened = true,
            ),
          ],
        ),
      ),
    );

    expect(find.byType(GridView), findsOneWidget);
    expect(find.byType(Card), findsOneWidget);
    expect(find.byType(ListTile), findsNothing);
    expect(find.byIcon(Icons.storefront_rounded), findsOneWidget);
    expect(find.text('Visits'), findsOneWidget);

    await tester.tap(find.text('Visits'));
    expect(opened, isTrue);
  });
}
