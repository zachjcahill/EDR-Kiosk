import 'package:dartkds/models/modifier_group.dart';
import 'package:dartkds/models/modifier_group_selection.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final sides = ModifierGroup(
    name: 'Sides',
    options: ['Fries', 'Rice'],
    maxSelections: 1,
  );

  final protein = ModifierGroup(
    name: 'Protein',
    options: ['Chicken', 'Pork', 'Tofu'],
    minSelections: 1,
    maxSelections: 1,
  );

  final sauce = ModifierGroup(
    name: 'Sauce',
    options: ['BBQ', 'Ranch'],
    maxSelections: 1,
    defaults: ['BBQ'],
  );

  test('required groups without defaults initialize safely', () {
    final selected = initialModifierSelections([protein]);

    expect(selected, isEmpty);
    expect(modifierGroupsSatisfied([protein], selected), isFalse);
  });

  test('optional groups may have no selections', () {
    expect(modifierGroupsSatisfied([sides], []), isTrue);
    expect(modifierGroupsSatisfied([protein], []), isFalse);
  });

  test('each required group is validated independently', () {
    final groups = [
      protein,
      ModifierGroup(
        name: 'Preparation',
        options: ['Grilled', 'Fried'],
        minSelections: 1,
        maxSelections: 1,
      ),
    ];

    expect(modifierGroupsSatisfied(groups, ['Protein: Chicken']), isFalse);

    expect(
      modifierGroupsSatisfied(groups, [
        'Protein: Chicken',
        'Preparation: Grilled',
      ]),
      isTrue,
    );
  });

  test('defaults apply on new items, not when editing', () {
    expect(initialModifierSelections([sides, sauce]), ['Sauce: BBQ']);

    expect(
      initialModifierSelections([sides, sauce], existingSelections: []),
      isEmpty,
    );
  });

  test('single-choice selections replace previous values', () {
    final selected = toggleGroupChoice(
      group: protein,
      selected: ['Protein: Chicken', 'No Onion'],
      choice: 'Tofu',
      enabled: true,
    );

    expect(selected, contains('Protein: Tofu'));
    expect(selected, isNot(contains('Protein: Chicken')));
    expect(selected, contains('No Onion'));
    expect(modifierGroupsSatisfied([protein], selected), isTrue);
  });

  test('required choices can be temporarily deselected', () {
    final selected = toggleGroupChoice(
      group: protein,
      selected: ['Protein: Chicken'],
      choice: 'Chicken',
      enabled: false,
    );

    expect(selected, isEmpty);
    expect(modifierGroupsSatisfied([protein], selected), isFalse);
  });

  test('maximum selection limits are respected', () {
    final selected = toggleGroupChoice(
      group: sides,
      selected: ['Sides: Fries'],
      choice: 'Rice',
      enabled: true,
    );

    expect(selected, ['Sides: Rice']);
    expect(modifierGroupsSatisfied([sides], selected), isTrue);
  });

  test('existing ticket choices are restored unchanged', () {
    final original = ['Protein: Pork', 'Sides: Rice', 'No Onion'];

    expect(
      initialModifierSelections([protein, sides], existingSelections: original),
      original,
    );
  });
}
