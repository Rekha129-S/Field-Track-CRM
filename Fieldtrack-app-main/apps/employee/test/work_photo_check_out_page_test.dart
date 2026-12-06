import 'package:employee/attendance/work_photo_check_out_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('checkout is photo-only and requires an uploaded photo',
      (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: WorkPhotoCheckOutPage(
          attendanceId: 'test-attendance',
          displayName: 'Test Employee',
        ),
      ),
    );

    expect(find.text('Checkout photo'), findsOneWidget);
    expect(find.text('Capture photo'), findsOneWidget);
    expect(find.text('Submit photo'), findsOneWidget);
    expect(find.text('Check out'), findsNWidgets(2));
    expect(find.textContaining('Face verification is not required'),
        findsOneWidget);
    expect(find.text('Face verification required'), findsNothing);
    expect(find.text('Verify face'), findsNothing);

    final checkoutButton = tester.widget<FilledButton>(
      find.widgetWithText(FilledButton, 'Check out'),
    );
    expect(checkoutButton.onPressed, isNull);
  });
}
