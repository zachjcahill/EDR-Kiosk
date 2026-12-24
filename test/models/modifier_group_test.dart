import 'package:flutter_test/flutter_test.dart';
import 'package:dartkds/models/modifier_group.dart';

void main() {
  test('burger sides can be skipped or selected', () {
    final group = ModifierGroup(
      name: 'Sides',
      options: ['Fries', 'Onion Rings', 'Mixed Vegetables'],
      maxSelections: 1,
    );

    expect(group.isRequired, false);
    expect(group.isValidSelection([]), true);
    expect(group.isValidSelection(['Fries']), true);
    expect(group.isValidSelection(['Fries', 'Onion Rings']), false);
  });

  test('required protein needs exactly one selection', () {
    final group = ModifierGroup(
      name: 'Protein',
      options: ['Chicken', 'Steak', 'Tofu'],
      minSelections: 1,
      maxSelections: 1,
    );

    expect(group.isValidSelection([]), false);
    expect(group.isValidSelection(['Tofu']), true);
    expect(group.isValidSelection(['Tofu', 'Steak']), false);
  });

  test('optional toppings can have no upper limit', () {
    final group = ModifierGroup(
      name: 'Toppings',
      options: ['Bacon', 'Pickles', 'Onions'],
    );

    expect(group.isValidSelection([]), true);
    expect(group.isValidSelection(['Bacon', 'Pickles', 'Onions']), true);
  });

  test('rejects duplicate or unknown selections', () {
    final group = ModifierGroup(name: 'Sides', options: ['Fries', 'Rice']);

    expect(group.isValidSelection(['Fries', 'Fries']), false);
    expect(group.isValidSelection(['Unknown']), false);
  });

  test('round-trips through JSON and formats kitchen choices', () {
    final group = ModifierGroup(
      name: 'Sides',
      options: ['Fries', 'Rice'],
      maxSelections: 1,
      defaults: ['Fries'],
    );

    final restored = ModifierGroup.fromJson(group.toJson());

    expect(restored.defaults, ['Fries']);
    expect(restored.maxSelections, 1);
    expect(restored.kitchenModifiers(['Rice']), ['Sides: Rice']);
  });

  test('rejects invalid configurations', () {
    expect(
      () => ModifierGroup(
        name: 'Protein',
        options: ['Chicken', 'Tofu'],
        minSelections: 3,
      ),
      throwsArgumentError,
    );
  });
}
