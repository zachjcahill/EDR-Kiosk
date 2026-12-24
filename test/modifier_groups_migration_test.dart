import 'dart:io';

import 'package:dartkds/models/database.dart';
import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

class _SeedUser extends QueryExecutorUser {
  @override
  int get schemaVersion => 14;

  @override
  Future<void> beforeOpen(
    QueryExecutor executor,
    OpeningDetails details,
  ) async {}
}

void main() {
  test('v14 menu items survive migration to v15 and reopening', () async {
    final directory = await Directory.systemTemp.createTemp(
      'edr_migration_test_',
    );
    final file = File('${directory.path}/menu.sqlite');

    try {
      // Create a version-14 database containing a legacy menu item.
      final seed = NativeDatabase(file);
      await seed.ensureOpen(_SeedUser());

      await seed.runCustom('''
        CREATE TABLE menu_items (
          id INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT,
          guid TEXT NOT NULL DEFAULT '',
          name TEXT NOT NULL,
          category TEXT NOT NULL,
          default_station TEXT NOT NULL,
          modifiers TEXT NOT NULL,
          price REAL NOT NULL DEFAULT 0.0,
          required_modifiers TEXT,
          tags TEXT,
          stock_quantity INTEGER NOT NULL DEFAULT 0,
          track_stock INTEGER NOT NULL DEFAULT 0,
          one_touch INTEGER NOT NULL DEFAULT 0,
          is_combo INTEGER NOT NULL DEFAULT 0,
          updated_at_ms INTEGER NOT NULL DEFAULT 0
        )
      ''');

      await seed.runCustom('''
        INSERT INTO menu_items (
          guid, name, category, default_station,
          modifiers, required_modifiers, tags,
          stock_quantity, track_stock, one_touch,
          is_combo, updated_at_ms
        ) VALUES (
          'burger-001', 'Cheeseburger', 'Burgers', 'GRILL',
          'No Onion|Extra Cheese', '',
          'Popular', 20, 1, 0, 0, 12345
        )
      ''');

      await seed.runCustom('PRAGMA user_version = 14');
      await seed.close();

      // Opening with the current schema should add the new column.
      final db = KDSDatabase.forTesting(NativeDatabase(file));

      final items = await db.select(db.menuItems).get();

      expect(db.schemaVersion, 15);
      expect(items, hasLength(1));

      final burger = items.single;

      expect(burger.guid, 'burger-001');
      expect(burger.name, 'Cheeseburger');
      expect(burger.category, 'Burgers');
      expect(burger.defaultStation, 'GRILL');
      expect(burger.modifiers, ['No Onion', 'Extra Cheese']);
      expect(burger.requiredModifiers, isEmpty);
      expect(burger.tags, ['Popular']);
      expect(burger.stockQuantity, 20);
      expect(burger.trackStock, true);
      expect(burger.updatedAtMs, 12345);
      expect(burger.modifierGroupsJson, '[]');

      final version = await db.customSelect('PRAGMA user_version').getSingle();

      expect(version.read<int>('user_version'), 15);

      await db.close();

      // Reopening should preserve the upgraded data.
      final reopened = KDSDatabase.forTesting(NativeDatabase(file));

      final reopenedItems = await reopened.select(reopened.menuItems).get();

      expect(reopenedItems, hasLength(1));
      expect(reopenedItems.single.name, 'Cheeseburger');
      expect(reopenedItems.single.modifiers, ['No Onion', 'Extra Cheese']);
      expect(reopenedItems.single.modifierGroupsJson, '[]');

      await reopened.close();
    } finally {
      await directory.delete(recursive: true);
    }
  });
}
