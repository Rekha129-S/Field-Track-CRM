import 'package:employee/modules/create_task_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('task form validates fields and offers task shortcuts',
      (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      const MaterialApp(home: CreateTaskPage()),
    );

    expect(find.text('Add Task'), findsOneWidget);
    expect(find.text('Create a new task with details'), findsOneWidget);
    expect(find.text('Task Title *'), findsOneWidget);
    expect(find.text('Notes (Optional)'), findsOneWidget);
    expect(find.text('0/500'), findsOneWidget);
    expect(find.text('High'), findsOneWidget);
    expect(find.text('Medium'), findsOneWidget);
    expect(find.text('Low'), findsOneWidget);
    expect(find.text('Today'), findsOneWidget);
    expect(find.text('Tomorrow'), findsOneWidget);
    expect(find.text('This Week'), findsOneWidget);
    final backIcon = tester.widget<Icon>(
      find.descendant(
        of: find.byTooltip('Back'),
        matching: find.byType(Icon),
      ),
    );
    expect(backIcon.color, Colors.black);
    final addTaskTitle = tester.widget<Text>(find.text('Add Task'));
    expect(addTaskTitle.style?.color, Colors.black);
    expect(addTaskTitle.style?.fontWeight, FontWeight.bold);

    await tester.tap(find.text('Save Task'));
    await tester.pumpAndSettle();

    expect(find.text('Enter a task title'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
