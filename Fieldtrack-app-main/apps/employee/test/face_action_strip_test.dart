import 'package:employee/home/app_shell.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ft_ui/ft_ui.dart';

Widget _appWithFaceActions({
  required bool enrolled,
  bool checkedIn = false,
  bool statusAvailable = true,
  bool compact = false,
}) {
  return MaterialApp(
    theme: FtTheme.light(),
    home: Scaffold(
      body: FaceActionStrip(
        enrolled: enrolled,
        statusAvailable: statusAvailable,
        checkedIn: checkedIn,
        statusLabel: checkedIn ? 'Present' : 'Not started',
        statusOk: checkedIn,
        subtitle:
            enrolled ? 'Face ready' : 'Ask your administrator to register.',
        onCheckIn: checkedIn ? null : () {},
        onCheckOut: checkedIn ? () {} : null,
        onRetry: statusAvailable ? null : () {},
        compact: compact,
      ),
    ),
  );
}

void main() {
  testWidgets('unenrolled employees are directed to an administrator',
      (tester) async {
    await tester.pumpWidget(_appWithFaceActions(enrolled: false));

    expect(find.text('Ask your administrator to register.'), findsOneWidget);
    expect(find.text('Admin setup required'), findsNothing);
    expect(find.text('Register face'), findsNothing);
    expect(find.text('Check in'), findsNothing);
    expect(find.text('Check out'), findsNothing);
  });

  testWidgets('enrolled employees see check-in and check-out only',
      (tester) async {
    await tester.pumpWidget(_appWithFaceActions(enrolled: true));

    expect(find.text('Register face'), findsNothing);
    expect(find.text('Check in'), findsOneWidget);
    expect(find.text('Check out'), findsOneWidget);
  });

  testWidgets('unavailable face status does not prompt a new registration',
      (tester) async {
    await tester.pumpWidget(_appWithFaceActions(
      enrolled: false,
      statusAvailable: false,
    ));

    expect(find.text('Register face'), findsNothing);
    expect(find.text('Retry face status'), findsOneWidget);
  });

  testWidgets('compact checked-in card shows a single check-out action',
      (tester) async {
    await tester.pumpWidget(_appWithFaceActions(
      enrolled: true,
      checkedIn: true,
      statusAvailable: false,
      compact: true,
    ));

    expect(find.text('Check Out'), findsOneWidget);
    expect(find.text('Check in'), findsNothing);
    expect(find.text('Attendance today'), findsNothing);
  });
}
