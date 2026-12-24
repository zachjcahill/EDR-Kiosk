import 'dart:convert';

import 'package:dartkds/data/drift_host_store.dart';
import 'package:dartkds/data/host_store.dart';
import 'package:dartkds/models/database.dart';
import 'package:dartkds/services/host_server.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

class _UnusedServer implements HostServer {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  test(
    'backup round-trip and legacy import preserve modifier groups',
    () async {
      final sourceDb = KDSDatabase.forTesting(NativeDatabase.memory());
      var sourceClosed = false;

      final source = DriftHostStore(db: sourceDb, server: _UnusedServer());

      final groups = jsonEncode([
        {
          'name': 'Sides',
          'options': ['Fries', 'Onion Rings'],
          'minSelections': 0,
          'maxSelections': 1,
          'defaults': <String>[],
        },
      ]);

      try {
        await source.saveMenuItem(
          MenuItemDraft(
            name: 'Cheeseburger',
            category: 'Burgers',
            defaultStation: 'Main Station',
            modifiers: const ['No Onion'],
            requiredModifiers: const [],
            modifierGroupsJson: groups,
            tags: const [],
            price: 0,
            stockQuantity: 0,
            trackStock: false,
            oneTouch: false,
          ),
        );

        // Export includes the new field.
        final backup = await source.exportLibrary();
        final exportedItem =
            (backup['menuItems'] as List).single as Map<String, dynamic>;

        expect(exportedItem['modifierGroupsJson'], groups);

        // Close the source before opening the destination.
        await sourceDb.close();
        sourceClosed = true;

        final targetDb = KDSDatabase.forTesting(NativeDatabase.memory());
        addTearDown(targetDb.close);

        final target = DriftHostStore(db: targetDb, server: _UnusedServer());

        // Restore into a separate empty database.
        await target.importLibrary(backup);

        var restored = (await target.getMenuItems()).single;
        expect(restored.name, 'Cheeseburger');
        expect(restored.modifiers, ['No Onion']);
        expect(restored.modifierGroupsJson, groups);

        // Simulate a backup created before structured groups existed.
        final legacyBackup =
            jsonDecode(jsonEncode(backup)) as Map<String, dynamic>;
        final oldItem =
            (legacyBackup['menuItems'] as List).single as Map<String, dynamic>;
        oldItem.remove('modifierGroupsJson');
        oldItem['category'] = 'Sandwiches';

        await target.importLibrary(legacyBackup);

        restored = (await target.getMenuItems()).single;

        // The legacy import may update ordinary menu fields,
        // but must not erase the new group configuration.
        expect(restored.category, 'Sandwiches');
        expect(restored.modifierGroupsJson, groups);

        // A new item imported without groups gets the default [].
        oldItem['name'] = 'Plain Burger';
        oldItem['guid'] = 'plain-burger';
        await target.importLibrary(legacyBackup);

        final plain = (await target.getMenuItems()).singleWhere(
          (item) => item.name == 'Plain Burger',
        );

        expect(plain.modifierGroupsJson, '[]');
      } finally {
        if (!sourceClosed) {
          await sourceDb.close();
        }
      }
    },
  );
}
