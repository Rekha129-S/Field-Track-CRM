import 'package:employee/home/app_shell.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ft_ui/ft_ui.dart';

void main() {
  testWidgets('main navigation stays visible and reports selected module',
      (tester) async {
    var selectedIndex = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          bottomNavigationBar: FieldTrackMainNavigationBar(
            selectedIndex: 2,
            onDestinationSelected: (index) => selectedIndex = index,
          ),
        ),
      ),
    );

    for (final label in ['Home', 'Leads', 'Visits', 'Deals', 'More']) {
      expect(find.text(label), findsOneWidget);
    }

    await tester.tap(find.text('Deals'));
    expect(selectedIndex, 3);
  });

  testWidgets('More module tiles use a compact height', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: MoreModulesPage(
          modules: [
            ModuleChip(
              id: 'clients',
              label: 'Clients',
              icon: Icons.business_rounded,
              onTap: _noop,
              detail: 'Customer profiles and locations',
            ),
          ],
        ),
      ),
    );

    expect(tester.getSize(find.byType(Card).first).height, lessThan(110));
    expect(find.text('Customer profiles and locations'), findsNothing);
  });

  testWidgets('More modules show three columns on a phone', (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        home: MoreModulesPage(
          modules: List.generate(
            6,
            (index) => ModuleChip(
              id: 'module-$index',
              label: 'Module $index',
              icon: Icons.business_rounded,
              onTap: _noop,
            ),
          ),
        ),
      ),
    );

    final cards = tester.widgetList<Card>(find.byType(Card)).toList();
    expect(cards, hasLength(6));
    final top = cards.take(3).map((card) {
      final rect = tester.getRect(find.byWidget(card));
      return rect.top;
    }).toSet();
    final secondRow = cards.skip(3).map((card) {
      final rect = tester.getRect(find.byWidget(card));
      return rect.top;
    }).toSet();
    expect(top, hasLength(1));
    expect(secondRow, hasLength(1));
    expect(secondRow.single, greaterThan(top.single));
  });

  testWidgets('profile menu supports custom blue avatar colors',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          appBar: AppBar(
            actions: const [
              FtProfileMenuButton(
                displayName: 'Rekha',
                onOpenProfile: _noop,
                avatarBackgroundColor: Colors.blue,
                avatarForegroundColor: Colors.white,
              ),
            ],
          ),
        ),
      ),
    );

    final avatar = tester.widget<CircleAvatar>(find.byType(CircleAvatar));
    final initial = tester.widget<Text>(find.text('R'));
    expect(avatar.backgroundColor, Colors.blue);
    expect(initial.style?.color, Colors.white);
  });

  testWidgets('back button uses profile blue on a white app bar',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: FtTheme.light(),
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => Navigator.of(context).push<void>(
                MaterialPageRoute<void>(
                  builder: (_) => Scaffold(
                    appBar: AppBar(
                      backgroundColor: Colors.white,
                      foregroundColor: Colors.black,
                      iconTheme:
                          const IconThemeData(color: FtTheme.emeraldDark),
                    ),
                  ),
                ),
              ),
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();

    final backIcon = find.byIcon(Icons.arrow_back);
    expect(backIcon, findsOneWidget);
    expect(IconTheme.of(tester.element(backIcon)).color, FtTheme.emeraldDark);
  });
}

void _noop() {}
