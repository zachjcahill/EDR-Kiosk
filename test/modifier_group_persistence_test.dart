import 'dart:convert';

import 'package:dartkds/data/drift_host_store.dart';
import 'package:dartkds/data/host_store.dart';
import 'package:dartkds/models/database.dart';
import 'package:dartkds/services/host_server.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

/// The menu-saving operation does not use the network server.
class _UnusedServer implements HostServer {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  test('menu edits preserve structured modifier groups', () async {
    final db = KDSDatabase.forTesting(NativeDatabase.memory());
    final store = DriftHostStore(db: db, server: _UnusedServer());

    MenuItemDraft draft({int? id, required String name, String? groups}) {
      return MenuItemDraft(
        id: id,
        name: name,
        category: 'Burgers',
        defaultStation: 'GRILL',
        modifiers: const ['No Onion'],
        requiredModifiers: const [],
        modifierGroupsJson: groups,
        tags: const [],
        price: 0,
        stockQuantity: 0,
        trackStock: false,
        oneTouch: false,
      );
    }

    final sideGroups = jsonEncode([
      {
        'name': 'Sides',
        'options': ['Fries', 'Onion Rings', 'Mixed Vegetables'],
        'minSelections': 0,
        'maxSelections': 1,
        'defaults': <String>[],
      },
    ]);

    final sauceGroups = jsonEncode([
      {
        'name': 'Sauces',
        'options': ['Ranch', 'BBQ'],
        'minSelections': 0,
        'maxSelections': 2,
        'defaults': <String>[],
      },
    ]);

    try {
      // 1. Create an item with structured groups.
      await store.saveMenuItem(draft(name: 'Cheeseburger', groups: sideGroups));

      var items = await store.getMenuItems();
      expect(items, hasLength(1));
      expect(items.single.modifierGroupsJson, sideGroups);

      final id = items.single.id;

      // 2. Edit the name without supplying modifier groups.
      await store.saveMenuItem(draft(id: id, name: 'Canyon Cheeseburger'));

      items = await store.getMenuItems();
      expect(items, hasLength(1));
      expect(items.single.name, 'Canyon Cheeseburger');
      expect(items.single.modifierGroupsJson, sideGroups);
      expect(items.single.modifiers, ['No Onion']);

      // 3. Explicitly replace the modifier groups.
      await store.saveMenuItem(
        draft(id: id, name: 'Canyon Cheeseburger', groups: sauceGroups),
      );

      items = await store.getMenuItems();
      expect(items.single.modifierGroupsJson, sauceGroups);

      // 4. Explicitly clear the groups.
      await store.saveMenuItem(
        draft(id: id, name: 'Canyon Cheeseburger', groups: '[]'),
      );

      items = await store.getMenuItems();
      expect(items.single.modifierGroupsJson, '[]');
      expect(items.single.modifiers, ['No Onion']);
    } finally {
      await db.close();
    }
  });
}
