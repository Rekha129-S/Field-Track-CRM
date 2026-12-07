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

  testWidgets('More modules open in a compact selectable bottom sheet',
      (tester) async {
    ModuleChip? selected;
    final modules = [
      ModuleChip(
        id: 'clients',
        label: 'Clients',
        icon: Icons.people_rounded,
        onTap: () {},
      ),
      ModuleChip(
        id: 'expenses',
        label: 'Expenses',
        icon: Icons.receipt_long_rounded,
        onTap: () {},
      ),
      ModuleChip(
        id: 'reports',
        label: 'Reports',
        icon: Icons.bar_chart_rounded,
        onTap: () {},
      ),
    ];

    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: ElevatedButton(
                onPressed: () {
                  showModalBottomSheet<ModuleChip>(
                    context: context,
                    isScrollControlled: true,
                    builder: (_) => MoreModulesBottomSheet(modules: modules),
                  ).then((module) => selected = module);
                },
                child: const Text('Open More'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open More'));
    await tester.pumpAndSettle();

    expect(find.text('Explore FieldTrack'), findsOneWidget);
    expect(find.byType(Card), findsNWidgets(3));
    expect(tester.getSize(find.byType(MoreModulesBottomSheet)).height,
        lessThan(500));

    final cardSize = tester.getSize(find.byType(Card).first);
    expect(cardSize.height, 124);

    await tester.tap(find.text('Clients'));
    await tester.pumpAndSettle();
    expect(selected?.id, 'clients');
  });
}
