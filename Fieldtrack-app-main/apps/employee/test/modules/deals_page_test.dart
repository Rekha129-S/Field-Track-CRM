import 'package:employee/modules/crm_hrm_pages.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('Deals dashboard shows the pipeline overview and deal cards',
      (tester) async {
    tester.view.physicalSize = const Size(393, 852);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      const MaterialApp(home: DealsPage()),
    );

    expect(find.text('Deals Pipeline'), findsOneWidget);
    expect(find.text('Total Deals'), findsOneWidget);
    expect(find.text('All Deals (3)'), findsOneWidget);
    expect(find.text('Search deals by name, customer...'), findsOneWidget);
    expect(find.text('₹5.0 L'), findsOneWidget);
    expect(find.text('Owner: Rekha Patil'), findsNWidgets(3));
    expect(find.text('TechVista Solutions'), findsOneWidget);
    expect(find.text('Add Deal'), findsOneWidget);
    expect(find.byIcon(Icons.add_rounded), findsNothing);
    expect(find.byIcon(Icons.swap_vert_rounded), findsNothing);
    expect(find.byIcon(Icons.trending_up_rounded), findsNothing);
  });

  testWidgets('pipeline metrics show deals for the selected stage',
      (tester) async {
    tester.view.physicalSize = const Size(393, 852);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const MaterialApp(home: DealsPage()));

    await tester.tap(find.byKey(const ValueKey('pipeline_metric_won')));
    await tester.pumpAndSettle();
    expect(find.text('Premium Software Package'), findsOneWidget);
    expect(find.text('Enterprise Solution'), findsNothing);
    expect(find.text('Cloud Services'), findsNothing);

    await tester.tap(find.byKey(const ValueKey('pipeline_metric_in_progress')));
    await tester.pumpAndSettle();
    expect(find.text('Enterprise Solution'), findsOneWidget);
    expect(find.text('Premium Software Package'), findsNothing);

    await tester.tap(find.byKey(const ValueKey('pipeline_metric_lost')));
    await tester.pumpAndSettle();
    expect(find.text('Cloud Services'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('pipeline_metric_value')));
    await tester.pumpAndSettle();
    expect(find.text('Premium Software Package'), findsOneWidget);
    expect(find.text('Cloud Services'), findsOneWidget);
  });

  testWidgets('Deals and Pipeline has a working top-left back button',
      (tester) async {
    tester.view.physicalSize = const Size(393, 852);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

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
    final backIcon = find.descendant(
      of: find.byTooltip('Back'),
      matching: find.byIcon(Icons.arrow_back_rounded),
    );
    expect(tester.widget<Icon>(backIcon).color, Colors.black);

    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();

    expect(find.text('Open deals'), findsOneWidget);
  });

  testWidgets('Add Deal form matches the responsive create layout',
      (tester) async {
    tester.view.physicalSize = const Size(768, 832);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const MaterialApp(home: DealsPage()));
    await tester.tap(find.text('Add Deal'));
    await tester.pumpAndSettle();

    expect(find.byTooltip('Back'), findsOneWidget);
    final backIcon = find.descendant(
      of: find.byTooltip('Back'),
      matching: find.byIcon(Icons.arrow_back_rounded),
    );
    expect(tester.widget<Icon>(backIcon).color, Colors.black);
    expect(find.text('Add a new sales opportunity.'), findsOneWidget);
    expect(find.text('Deal Name *'), findsOneWidget);
    expect(find.text('Client / Company *'), findsOneWidget);
    expect(find.text('Products'), findsOneWidget);
    expect(find.text('Tags (comma separated)'), findsOneWidget);
    expect(find.text('Notes'), findsOneWidget);
    expect(find.text('Create Deal'), findsOneWidget);

    await tester.drag(find.byType(ListView).first, const Offset(0, -1200));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(find.text('Add Deal'), findsOneWidget);
  });

  testWidgets('Creating a deal returns to the pipeline with local notice',
      (tester) async {
    tester.view.physicalSize = const Size(768, 832);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const MaterialApp(home: DealsPage()));
    await tester.tap(find.text('Add Deal'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('deal_name')),
      'Widget Test Deal',
    );
    await tester.tap(find.byKey(const ValueKey('deal_company')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('TechVista Solutions').last);
    await tester.pumpAndSettle();
    await tester.drag(find.byType(ListView).first, const Offset(0, -1200));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Create Deal'));
    await tester.pumpAndSettle();

    expect(
      find.text('Deal added to this preview only; not saved.'),
      findsOneWidget,
    );
  });
}
