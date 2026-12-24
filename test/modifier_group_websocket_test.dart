import 'dart:convert';

import 'package:async/async.dart';
import 'package:dartkds/models/database.dart';
import 'package:dartkds/services/host_server.dart';
import 'package:dartkds/services/web_host_client.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

void main() {
  test(
    'WebSocket menu groups survive saving and browser reconnection',
    () async {
      final db = KDSDatabase.forTesting(NativeDatabase.memory());
      final server = HostServer();
      final channels = <WebSocketChannel>[];
      final inboxes = <StreamQueue<Map<String, dynamic>>>[];

      Future<StreamQueue<Map<String, dynamic>>> connectBrowser(
        String id,
      ) async {
        final channel = WebSocketChannel.connect(
          Uri.parse('ws://127.0.0.1:${server.port}/ws'),
        );
        channels.add(channel);
        await channel.ready;

        final inbox = StreamQueue<Map<String, dynamic>>(
          channel.stream.map(
            (raw) => (jsonDecode(raw as String) as Map).cast<String, dynamic>(),
          ),
        );
        inboxes.add(inbox);

        channel.sink.add(
          jsonEncode({
            'type': 'RegisterWebHost',
            'id': id,
            'deviceName': 'EDR Integration Test',
            'role': 'primary',
          }),
        );

        return inbox;
      }

      Future<Map<String, dynamic>> nextSnapshot(
        StreamQueue<Map<String, dynamic>> inbox,
      ) async {
        return Future<Map<String, dynamic>>(() async {
          while (true) {
            final frame = await inbox.next;
            if (frame['type'] == 'SnapshotError') {
              fail('Host could not build snapshot: $frame');
            }
            if (frame['type'] == 'HostSnapshot') return frame;
          }
        }).timeout(const Duration(seconds: 8));
      }

      try {
        await server.start(db, port: 0);

        final firstInbox = await connectBrowser('edr-browser-first');
        await nextSnapshot(firstInbox);

        final groups = jsonEncode([
          {
            'name': 'Sides',
            'options': ['Fries', 'Onion Rings', 'Mixed Vegetables'],
            'minSelections': 0,
            'maxSelections': 1,
            'defaults': <String>[],
          },
          {
            'name': 'Sauce',
            'options': ['BBQ', 'Ranch'],
            'minSelections': 0,
            'maxSelections': 1,
            'defaults': ['BBQ'],
          },
        ]);

        // Send the actual browser-to-host save message.
        channels.first.sink.add(
          jsonEncode({
            'type': 'SaveMenuItem',
            'draft': {
              'name': 'EDR WebSocket Burger',
              'category': 'Burgers',
              'defaultStation': 'Main Station',
              'modifiers': <String>[],
              'requiredModifiers': <String>[],
              'modifierGroupsJson': groups,
              'tags': <String>[],
              'price': 0.0,
              'stockQuantity': 0,
              'trackStock': false,
              'oneTouch': false,
            },
          }),
        );

        // The host processes WebSocket messages asynchronously.
        // Verify persistence before requesting a fresh browser snapshot.
        MenuItemData? saved;

        final deadline = DateTime.now().add(const Duration(seconds: 5));

        while (DateTime.now().isBefore(deadline)) {
          final menu = await db.select(db.menuItems).get();
          for (final item in menu) {
            if (item.name == 'EDR WebSocket Burger') {
              saved = item;
              break;
            }
          }
          if (saved != null) break;
          await Future<void>.delayed(const Duration(milliseconds: 50));
        }

        expect(saved, isNotNull, reason: 'WebSocket save must reach SQLite');
        expect(saved!.modifierGroupsJson, groups);

        // A newly connected browser receives a freshly built snapshot.
        final secondInbox = await connectBrowser('edr-browser-second');
        final snapshotFrame = await nextSnapshot(secondInbox);

        // Verify the raw server transmission.
        final rawMenu = snapshotFrame['menu'] as List;
        final rawBurger = rawMenu.cast<Map<String, dynamic>>().singleWhere(
          (item) => item['name'] == 'EDR WebSocket Burger',
        );

        expect(rawBurger['modifierGroupsJson'], groups);

        // Verify the receiving browser reconstructs the field.
        final decoded = HostSnapshotData.fromMap(snapshotFrame);
        final browserBurger = decoded.menu.singleWhere(
          (item) => item.name == 'EDR WebSocket Burger',
        );

        expect(browserBurger.modifierGroupsJson, groups);
        expect(
          (jsonDecode(browserBurger.modifierGroupsJson) as List).length,
          2,
        );
      } finally {
        for (final inbox in inboxes) {
          await inbox.cancel();
        }
        for (final channel in channels) {
          await channel.sink.close();
        }
        await server.stop();
        await db.close();
      }
    },
  );
}
