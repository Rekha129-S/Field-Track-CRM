import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ft_ui/ft_ui.dart';

void main() {
  test('global icon actions use white surfaces and the profile blue', () {
    final theme = FtTheme.light();
    final style = theme.iconButtonTheme.style!;

    expect(theme.iconTheme.color, FtTheme.emeraldDark);
    expect(style.backgroundColor!.resolve(const {}), Colors.white);
    expect(style.foregroundColor!.resolve(const {}), FtTheme.emeraldDark);
  });

  testWidgets('shared icon surfaces honor the requested colors',
      (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: FtIconSurface(
            icon: Icons.person_rounded,
            color: Colors.red,
            background: Colors.red,
          ),
        ),
      ),
    );

    final surface = tester.widget<Container>(
      find.descendant(
        of: find.byType(FtIconSurface),
        matching: find.byType(Container),
      ),
    );
    final icon = tester.widget<Icon>(
      find.descendant(
        of: find.byType(FtIconSurface),
        matching: find.byType(Icon),
      ),
    );

    final decoration = surface.decoration! as BoxDecoration;
    expect(decoration.color, Colors.red);
    expect(decoration.shape, BoxShape.circle);
    expect(icon.color, Colors.red);
  });

  testWidgets('app icons use a white circle and profile blue', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: FtAppIcon(
            Icons.person_rounded,
            size: 24,
            color: Colors.red,
          ),
        ),
      ),
    );

    final icon = tester.widget<Icon>(
      find.descendant(
        of: find.byType(FtAppIcon),
        matching: find.byType(Icon),
      ),
    );
    final surface = tester.widget<DecoratedBox>(
      find.descendant(
        of: find.byType(FtAppIcon),
        matching: find.byType(DecoratedBox),
      ),
    );

    expect(icon.color, Colors.red);
    expect((surface.decoration as BoxDecoration).color, Colors.white);
    expect((surface.decoration as BoxDecoration).shape, BoxShape.circle);
    expect(tester.getSize(find.byType(FtAppIcon)), const Size(24, 24));
  });
}
