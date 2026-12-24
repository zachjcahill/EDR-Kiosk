import 'dart:convert';

import 'package:dartkds/models/database.dart';
import 'package:dartkds/services/host_server.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

void main() {
  test('REST menu operations preserve structured modifier groups', () async {
    final db = KDSDatabase.forTesting(NativeDatabase.memory());
    final server = HostServer();
    final client = http.Client();

    try {
      await server.start(db, port: 0);

      final base = Uri.parse('http://127.0.0.1:${server.port}');

      final groups = jsonEncode([
        {
          'name': 'Sides',
          'options': ['Fries', 'Onion Rings', 'Mixed Vegetables'],
          'minSelections': 0,
          'maxSelections': 1,
          'defaults': <String>[],
        },
      ]);

      // 1. Create a burger with optional side selections.
      final create = await client.post(
        base.resolve('/api/menu'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'name': 'EDR Test Burger',
          'category': 'Burgers',
          'defaultStation': 'Main Station',
          'modifiers': ['No Onion'],
          'requiredModifiers': <String>[],
          'modifierGroupsJson': groups,
        }),
      );

      expect(create.statusCode, 200, reason: create.body);

      final created = jsonDecode(create.body) as Map<String, dynamic>;
      final id = (created['id'] as num).toInt();

      // 2. GET must return the saved groups.
      final listing = await client.get(base.resolve('/api/menu'));

      expect(listing.statusCode, 200, reason: listing.body);

      final items = jsonDecode(listing.body) as List;
      final burger = items.cast<Map<String, dynamic>>().singleWhere(
        (item) => item['id'] == id,
      );

      expect(burger['name'], 'EDR Test Burger');
      expect(burger['modifierGroupsJson'], groups);
      expect(burger['modifiers'], ['No Onion']);

      // 3. A legacy update must not erase modifier groups.
      final update = await client.put(
        base.resolve('/api/menu/$id'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'name': 'EDR Test Burger Revised'}),
      );

      expect(update.statusCode, 200, reason: update.body);

      final afterUpdate = await client.get(base.resolve('/api/menu'));
      final updatedItems = jsonDecode(afterUpdate.body) as List;

      final updatedBurger = updatedItems
          .cast<Map<String, dynamic>>()
          .singleWhere((item) => item['id'] == id);

      expect(updatedBurger['name'], 'EDR Test Burger Revised');
      expect(updatedBurger['modifierGroupsJson'], groups);

      // 4. A library export must retain the groups.
      final export = await client.get(base.resolve('/api/library/export'));

      expect(export.statusCode, 200, reason: export.body);

      final backup = jsonDecode(export.body) as Map<String, dynamic>;
      final exportedItems = backup['menuItems'] as List;

      final exportedBurger = exportedItems
          .cast<Map<String, dynamic>>()
          .singleWhere((item) => item['name'] == 'EDR Test Burger Revised');

      expect(exportedBurger['modifierGroupsJson'], groups);
    } finally {
      client.close();
      await server.stop();
      await db.close();
    }
  });
}
