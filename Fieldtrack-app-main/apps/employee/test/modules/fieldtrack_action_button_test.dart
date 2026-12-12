import 'package:employee/modules/fieldtrack_action_button.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('action button matches the Add Visit label-only style',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          floatingActionButton: FieldTrackActionButton(
            label: 'Add Task',
            onPressed: () {},
          ),
        ),
      ),
    );

    final button = find.byType(FloatingActionButton);
    final widget = tester.widget<FloatingActionButton>(button);
    expect(tester.getSize(button), const Size(176, 40));
    expect(widget.backgroundColor, const Color(0xFF1768F2));
    expect(widget.shape, const StadiumBorder());
    expect(find.text('Add Task'), findsOneWidget);
    expect(find.byIcon(Icons.add_rounded), findsNothing);
    final label = tester.widget<Text>(find.text('Add Task'));
    expect(label.style?.fontSize, 14);
    expect(label.style?.fontWeight, FontWeight.w800);
  });
}
