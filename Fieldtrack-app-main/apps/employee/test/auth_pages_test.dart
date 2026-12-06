import 'package:employee/auth/login_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('employee can open signup and see password mismatch feedback',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(home: LoginPage(onLoggedIn: () {})),
    );

    await tester.tap(find.text('New employee? Create an account'));
    await tester.pumpAndSettle();

    expect(find.text('Create employee account'), findsOneWidget);
    final fields = find.byType(TextField);
    await tester.enterText(fields.at(0), 'New Employee');
    await tester.enterText(fields.at(1), 'FT-202');
    await tester.enterText(fields.at(2), 'new.employee@example.com');
    await tester.enterText(fields.at(3), 'password-one');
    await tester.enterText(fields.at(4), 'password-two');
    await tester.ensureVisible(find.text('Create account'));
    await tester.tap(find.text('Create account'));
    await tester.pump();

    expect(find.text('The passwords do not match.'), findsOneWidget);
  });
}
