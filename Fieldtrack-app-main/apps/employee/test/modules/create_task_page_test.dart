import 'package:employee/modules/create_task_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('task form validates a title and offers task priorities',
      (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: CreateTaskPage()),
    );

    expect(find.text('Create a task'), findsOneWidget);
    expect(find.text('Add task'), findsOneWidget);
    expect(find.text('Task title *'), findsOneWidget);
    expect(find.text('High'), findsOneWidget);
    expect(find.text('Medium'), findsOneWidget);
    expect(find.text('Low'), findsOneWidget);

    await tester.tap(find.text('Save task'));
    await tester.pumpAndSettle();

    expect(find.text('Enter a task title'), findsOneWidget);
  });
}
