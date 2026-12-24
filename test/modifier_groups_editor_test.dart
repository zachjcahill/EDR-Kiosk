import 'package:dartkds/models/modifier_group.dart';
import 'package:dartkds/ui/host/widgets/modifier_groups_editor.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Future<void> showEditor(
    WidgetTester tester,
    List<ModifierGroup> initial, {
    required void Function(List<ModifierGroup>) onChanged,
  }) async {
    tester.view.physicalSize = const Size(1000, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    var groups = List<ModifierGroup>.of(initial);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: StatefulBuilder(
              builder: (context, setState) => ModifierGroupsEditor(
                groups: groups,
                onChanged: (next) {
                  setState(() => groups = next);
                  onChanged(next);
                },
              ),
            ),
          ),
        ),
      ),
    );

    await tester.pumpAndSettle();
  }

  testWidgets('manager can add and edit a modifier group', (tester) async {
    List<ModifierGroup> saved = [];

    await showEditor(tester, [], onChanged: (groups) => saved = groups);

    await tester.tap(find.text('ADD MODIFIER GROUP'));
    await tester.pumpAndSettle();

    final fields = find.byType(TextFormField);
    expect(fields, findsNWidgets(5));

    await tester.enterText(fields.at(0), 'Side Choice');
    await tester.enterText(
      fields.at(1),
      'Fries, Onion Rings, Mixed Vegetables',
    );
    await tester.enterText(fields.at(2), '0');
    await tester.enterText(fields.at(3), '1');

    await tester.tap(find.text('SAVE GROUP'));
    await tester.pumpAndSettle();

    expect(saved, hasLength(1));
    expect(saved.single.name, 'Side Choice');
    expect(saved.single.minSelections, 0);
    expect(saved.single.maxSelections, 1);
    expect(saved.single.options, ['Fries', 'Onion Rings', 'Mixed Vegetables']);

    await tester.tap(find.byTooltip('Edit group'));
    await tester.pumpAndSettle();

    final editFields = find.byType(TextFormField);

    await tester.enterText(editFields.at(0), 'Side Selection');
    await tester.enterText(editFields.at(4), 'Fries');

    await tester.tap(find.text('SAVE GROUP'));
    await tester.pumpAndSettle();

    expect(saved, hasLength(1));
    expect(saved.single.name, 'Side Selection');
    expect(saved.single.defaults, ['Fries']);
  });

  testWidgets('manager can reorder, remove, and cancel group edits', (
    tester,
  ) async {
    List<ModifierGroup> saved = [];

    await showEditor(tester, [
      ModifierGroup(
        name: 'Sides',
        options: ['Fries', 'Rice'],
        maxSelections: 1,
      ),
      ModifierGroup(
        name: 'Sauces',
        options: ['BBQ', 'Ranch'],
        maxSelections: 1,
      ),
    ], onChanged: (groups) => saved = groups);

    await tester.tap(find.byTooltip('Move group up').last);
    await tester.pumpAndSettle();

    expect(saved.map((g) => g.name).toList(), ['Sauces', 'Sides']);

    await tester.tap(find.byTooltip('Edit group').first);
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byType(TextFormField).first,
      'Changed but not saved',
    );

    await tester.tap(find.text('CANCEL'));
    await tester.pumpAndSettle();

    expect(saved.first.name, 'Sauces');

    await tester.tap(find.byTooltip('Remove group').first);
    await tester.pumpAndSettle();

    expect(saved, hasLength(1));
    expect(saved.single.name, 'Sides');
  });

  testWidgets('invalid group limits prevent saving', (tester) async {
    List<ModifierGroup> saved = [];

    await showEditor(tester, [], onChanged: (groups) => saved = groups);

    await tester.tap(find.text('ADD MODIFIER GROUP'));
    await tester.pumpAndSettle();

    final fields = find.byType(TextFormField);

    await tester.enterText(fields.at(0), 'Protein');
    await tester.enterText(fields.at(1), 'Chicken, Pork');
    await tester.enterText(fields.at(2), '2');
    await tester.enterText(fields.at(3), '1');

    await tester.tap(find.text('SAVE GROUP'));
    await tester.pumpAndSettle();

    expect(saved, isEmpty);
    expect(find.text('Invalid selection limits.'), findsOneWidget);
  });
}
