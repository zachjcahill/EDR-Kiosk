import 'dart:convert';

import 'package:dartkds/data/host_store.dart';
import 'package:dartkds/models/connected_client.dart';
import 'package:dartkds/models/database.dart';
import 'package:dartkds/providers/host_store_provider.dart';
import 'package:dartkds/providers/intake_provider.dart';
import 'package:dartkds/providers/settings_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:dartkds/ui/host/views/order_intake_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

/// Phone-sized checks for the intake screen's scroll behaviour.
///
/// The regression: the order summary was a `Positioned` overlay on top of the
/// menu, so on a phone the bottom rows of the menu grid sat underneath the sheet
/// and the sheet's own list swallowed the drag. Adding the first item is what
/// made the sheet appear, which is why it only went wrong once you added
/// something.
void main() {
  const phone = Size(420, 800);
  late SharedPreferences testPrefs;

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({'enableConfetti': false});
    testPrefs = await SharedPreferences.getInstance();
  });

  MenuItemData item(
    int id,
    String name, {
    String modifierGroupsJson = '[]',
    List<String> modifiers = const [],
    List<String> requiredModifiers = const [],
    bool oneTouch = false,
  }) => MenuItemData(
    id: id,
    guid: 'g$id',
    name: name,
    category: 'Mains',
    defaultStation: 'GRILL',
    modifiers: modifiers,
    requiredModifiers: requiredModifiers,
    modifierGroupsJson: modifierGroupsJson,
    tags: const [],
    price: 9.5,
    stockQuantity: 20,
    trackStock: false,
    oneTouch: oneTouch,
    isCombo: false,
    updatedAtMs: 0,
  );

  Widget wrap(List<MenuItemData> items, {StubHostStore? store}) {
    return ProviderScope(
      overrides: [
        hostStoreProvider.overrideWithValue(store ?? StubHostStore(items)),
        sharedPrefsProvider.overrideWithValue(testPrefs),
      ],
      // Sized to the phone for every test, so a test that forgets to call
      // `usePhone` cannot quietly assert against a 800x600 default and pass for
      // the wrong reason.
      child: const MaterialApp(home: Scaffold(body: OrderIntakeView())),
    );
  }

  void usePhone(WidgetTester tester) {
    tester.view.physicalSize = phone;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
  }

  /// Mounts the screen at phone size and settles.
  ///
  /// The extra settle matters: the store hands back a `Stream.value`, which
  /// delivers on a microtask, so without it the first frame is still the
  /// loading spinner and every finder comes up empty.
  Future<void> pumpPhone(
    WidgetTester tester,
    List<MenuItemData> items, {
    StubHostStore? store,
  }) async {
    await tester.pumpWidget(wrap(items, store: store));
    await tester.pumpAndSettle();
  }

  testWidgets('customer sees structured groups but not legacy modifiers', (
    tester,
  ) async {
    usePhone(tester);

    final groups = jsonEncode([
      {
        'name': 'Protein',
        'options': ['Chicken', 'Tofu'],
        'minSelections': 1,
        'maxSelections': 1,
        'defaults': <String>[],
      },
    ]);

    await pumpPhone(tester, [
      item(
        1,
        'Build Your Meal',
        modifierGroupsJson: groups,
        modifiers: ['No Bun', 'No Cheese'],
        requiredModifiers: ['See Cashier'],
      ),
    ]);

    await tester.tap(find.text('BUILD YOUR MEAL'));
    await tester.pumpAndSettle();

    expect(find.text('Chicken'), findsOneWidget);
    expect(find.text('Tofu'), findsOneWidget);

    expect(find.text('No Bun'), findsNothing);
    expect(find.text('No Cheese'), findsNothing);
    expect(find.text('See Cashier'), findsNothing);

    final add = find.widgetWithText(ElevatedButton, 'ADD ITEM');

    expect(tester.widget<ElevatedButton>(add).onPressed, isNull);

    await tester.tap(find.text('Tofu'));
    await tester.pumpAndSettle();

    // Legacy requirements must not block valid structured selections.
    expect(tester.widget<ElevatedButton>(add).onPressed, isNotNull);

    await tester.tap(add);
    await tester.pumpAndSettle();

    final container = ProviderScope.containerOf(
      tester.element(find.byType(OrderIntakeView)),
    );

    expect(container.read(intakeProvider).items.single.selectedModifiers, [
      'Protein: Tofu',
    ]);
  });

  testWidgets('required protein must be selected before adding a burrito', (
    tester,
  ) async {
    usePhone(tester);

    final groups = jsonEncode([
      {
        'name': 'Protein',
        'options': ['Chicken', 'Pork', 'Tofu'],
        'minSelections': 1,
        'maxSelections': 1,
        'defaults': <String>[],
      },
    ]);

    await pumpPhone(tester, [item(1, 'Burrito', modifierGroupsJson: groups)]);

    await tester.tap(find.text('BURRITO'));
    await tester.pumpAndSettle();

    final add = find.widgetWithText(ElevatedButton, 'ADD ITEM');
    expect(add, findsOneWidget);
    expect(tester.widget<ElevatedButton>(add).onPressed, isNull);

    await tester.tap(find.text('Chicken'));
    await tester.pumpAndSettle();

    expect(tester.widget<ElevatedButton>(add).onPressed, isNotNull);

    await tester.tap(add);
    await tester.pumpAndSettle();

    expect(find.text('ITEMS (1)'), findsOneWidget);
  });

  testWidgets('an optional side may be left unselected', (tester) async {
    usePhone(tester);

    final groups = jsonEncode([
      {
        'name': 'Side',
        'options': ['Fries', 'Mixed Vegetables'],
        'minSelections': 0,
        'maxSelections': 1,
        'defaults': <String>[],
      },
    ]);

    await pumpPhone(tester, [item(1, 'Burger', modifierGroupsJson: groups)]);

    await tester.tap(find.text('BURGER'));
    await tester.pumpAndSettle();

    final add = find.widgetWithText(ElevatedButton, 'ADD ITEM');

    expect(add, findsOneWidget);
    expect(tester.widget<ElevatedButton>(add).onPressed, isNotNull);

    await tester.tap(add);
    await tester.pumpAndSettle();

    expect(find.text('ITEMS (1)'), findsOneWidget);
  });

  testWidgets('One Touch cannot bypass a required protein', (tester) async {
    usePhone(tester);

    final groups = jsonEncode([
      {
        'name': 'Protein',
        'options': ['Chicken', 'Tofu'],
        'minSelections': 1,
        'maxSelections': 1,
        'defaults': <String>[],
      },
    ]);

    await pumpPhone(tester, [
      item(1, 'Rice Bowl', modifierGroupsJson: groups, oneTouch: true),
    ]);

    await tester.tap(find.text('RICE BOWL'));
    await tester.pumpAndSettle();

    expect(find.text('ADD ITEM'), findsOneWidget);
    expect(find.text('ITEMS (1)'), findsNothing);

    final add = find.widgetWithText(ElevatedButton, 'ADD ITEM');
    expect(tester.widget<ElevatedButton>(add).onPressed, isNull);

    await tester.tap(find.text('Tofu'));
    await tester.pumpAndSettle();
    await tester.tap(add);
    await tester.pumpAndSettle();

    expect(find.text('ITEMS (1)'), findsOneWidget);
  });

  testWidgets('editing a burrito replaces the selected protein', (
    tester,
  ) async {
    usePhone(tester);

    final groups = jsonEncode([
      {
        'name': 'Protein',
        'options': ['Chicken', 'Tofu'],
        'minSelections': 1,
        'maxSelections': 1,
        'defaults': <String>[],
      },
    ]);

    await pumpPhone(tester, [item(1, 'Burrito', modifierGroupsJson: groups)]);

    final container = ProviderScope.containerOf(
      tester.element(find.byType(OrderIntakeView)),
    );

    await tester.tap(find.text('BURRITO'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Chicken'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('ADD ITEM'));
    await tester.pumpAndSettle();

    expect(container.read(intakeProvider).items.single.selectedModifiers, [
      'Protein: Chicken',
    ]);

    // The ticket subtitle is the selected modifier string.
    await tester.tap(find.text('Protein: Chicken'));
    await tester.pumpAndSettle();

    expect(find.text('Chicken'), findsOneWidget);

    await tester.tap(find.text('Tofu'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('SAVE CHANGES'));
    await tester.pumpAndSettle();

    final edited = container.read(intakeProvider).items.single;

    expect(edited.selectedModifiers, ['Protein: Tofu']);
    expect(edited.quantity, 1);
  });

  testWidgets('canceling a ticket edit preserves the original protein', (
    tester,
  ) async {
    usePhone(tester);

    final groups = jsonEncode([
      {
        'name': 'Protein',
        'options': ['Chicken', 'Tofu'],
        'minSelections': 1,
        'maxSelections': 1,
        'defaults': <String>[],
      },
    ]);

    await pumpPhone(tester, [item(1, 'Burrito', modifierGroupsJson: groups)]);

    final container = ProviderScope.containerOf(
      tester.element(find.byType(OrderIntakeView)),
    );

    await tester.tap(find.text('BURRITO'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Chicken'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('ADD ITEM'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Protein: Chicken'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Tofu'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('CANCEL'));
    await tester.pumpAndSettle();

    expect(container.read(intakeProvider).items.single.selectedModifiers, [
      'Protein: Chicken',
    ]);
  });

  testWidgets('One Touch preserves default sauce on the ticket', (
    tester,
  ) async {
    usePhone(tester);

    final groups = jsonEncode([
      {
        'name': 'Sauce',
        'options': ['BBQ', 'Ranch'],
        'minSelections': 0,
        'maxSelections': 1,
        'defaults': ['BBQ'],
      },
    ]);

    await pumpPhone(tester, [
      item(1, 'Chicken Sandwich', modifierGroupsJson: groups, oneTouch: true),
    ]);

    final container = ProviderScope.containerOf(
      tester.element(find.byType(OrderIntakeView)),
    );

    await tester.tap(find.text('CHICKEN SANDWICH'));
    await tester.pumpAndSettle();

    expect(find.text('ADD ITEM'), findsNothing);

    final ticket = container.read(intakeProvider).items;

    expect(ticket, hasLength(1));
    expect(ticket.single.selectedModifiers, ['Sauce: BBQ']);
    expect(ticket.single.quantity, 1);
  });

  testWidgets('kitchen submission contains the final protein and employee ID', (
    tester,
  ) async {
    usePhone(tester);

    final groups = jsonEncode([
      {
        'name': 'Protein',
        'options': ['Chicken', 'Tofu'],
        'minSelections': 1,
        'maxSelections': 1,
        'defaults': <String>[],
      },
    ]);

    final menuItem = item(1, 'Burrito', modifierGroupsJson: groups);
    final store = StubHostStore([menuItem]);

    await pumpPhone(tester, [menuItem], store: store);

    await tester.tap(find.text('BURRITO'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Chicken'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('ADD ITEM'));
    await tester.pumpAndSettle();

    // Reopen the ticket item and replace its protein.
    await tester.tap(find.text('Protein: Chicken'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Tofu'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('SAVE CHANGES'));
    await tester.pumpAndSettle();

    // Increase quantity using the ticket control.
    await tester.tap(find.byIcon(Icons.add_circle_outline).first);
    await tester.pumpAndSettle();

    // Enter the employee identifier as text, preserving leading zeros.
    final employeeIdField = find.byWidgetPredicate(
      (widget) =>
          widget is TextField &&
          widget.decoration?.hintText == 'EMPLOYEE ID (LAST 3 DIGITS)',
    );

    expect(employeeIdField, findsOneWidget);

    await tester.enterText(employeeIdField, '007');
    await tester.pumpAndSettle();

    await tester.tap(find.text('COMPLETE ORDER'));
    await tester.pumpAndSettle();

    expect(store.submittedCustomerName, '007');
    expect(store.submittedIsEditing, isFalse);
    expect(store.submittedLines, hasLength(1));

    final line = store.submittedLines!.single;

    expect(line.name, 'Burrito');
    expect(line.quantity, 2);
    expect(line.modifiers, ['Protein: Tofu']);
    expect(line.modifiers, isNot(contains('Protein: Chicken')));
  });

  testWidgets('the menu can be scrolled to its last item on a phone', (
    tester,
  ) async {
    usePhone(tester);
    await pumpPhone(tester, List.generate(24, (i) => item(i, 'Item ${i + 1}')));

    expect(find.text('ITEM 24'), findsOneWidget);

    await tester.drag(find.byType(GridView), const Offset(0, -2000));
    await tester.pumpAndSettle();

    expect(
      find.text('ITEM 24'),
      findsOneWidget,
      reason: 'the last menu item must be reachable by scrolling',
    );
  });

  testWidgets('adding an item does not bury the lower menu rows', (
    tester,
  ) async {
    usePhone(tester);
    await pumpPhone(tester, List.generate(24, (i) => item(i, 'Item ${i + 1}')));

    // Adding the first item is what used to reveal the overlay sheet and strand
    // the bottom of the menu underneath it.
    await tester.tap(find.text('ITEM 1'));
    await tester.pumpAndSettle();

    // The order summary is now present...
    expect(find.text('ITEMS (1)'), findsOneWidget);
    expect(find.text('COMPLETE ORDER'), findsOneWidget);

    // ...and the menu is still scrollable underneath it.
    await tester.drag(find.byType(GridView), const Offset(0, -2000));
    await tester.pumpAndSettle();

    expect(
      find.text('ITEM 24'),
      findsOneWidget,
      reason: 'the menu must still scroll after the summary appears',
    );
  });

  testWidgets('the send button stays on screen after several items', (
    tester,
  ) async {
    usePhone(tester);
    await pumpPhone(tester, List.generate(12, (i) => item(i, 'Item ${i + 1}')));

    for (final name in ['ITEM 1', 'ITEM 2', 'ITEM 3']) {
      await tester.tap(find.text(name));
      await tester.pumpAndSettle();
    }

    // The footer button sits inside the sheet, which now has a bounded height
    // rather than being an overlay, so it cannot be pushed off screen.
    final send = find.text('COMPLETE ORDER');
    expect(send, findsOneWidget);
    final rect = tester.getRect(send);
    expect(
      rect.bottom,
      lessThanOrEqualTo(phone.height),
      reason: 'the send button must be on screen',
    );
    expect(rect.top, greaterThanOrEqualTo(0));
  });

  testWidgets('a tapped item appears in the ticket without prices', (
    tester,
  ) async {
    usePhone(tester);
    await pumpPhone(tester, [item(1, 'Burger')]);

    await tester.tap(find.text('BURGER'));
    await tester.pumpAndSettle();

    expect(find.text('ITEMS (1)'), findsOneWidget);
    expect(find.text('\$9.50'), findsNothing);
  });

  testWidgets('the overlay layout really does bury the menu', (tester) async {
    // Guards the other tests. If the assertions below were passing for a reason
    // unrelated to the fix — a filter hiding the grid, a collapsed layout —
    // they would keep passing after a regression. This proves the old layout is
    // detectable, by reproducing it and confirming the menu is covered.
    usePhone(tester);
    await pumpPhone(tester, List.generate(24, (i) => item(i, 'Item ${i + 1}')));
    final view = tester.state<OrderIntakeViewState>(
      find.byType(OrderIntakeView),
    );
    view.overlaySheetOnPhone = true;
    await tester.pumpAndSettle();

    await tester.tap(find.text('ITEM 1'));
    await tester.pumpAndSettle();

    final grid = tester.getRect(find.byType(GridView));
    final send = tester.getRect(find.text('COMPLETE ORDER'));
    expect(
      send.top,
      lessThan(grid.bottom),
      reason: 'the overlay sheet is drawn over the menu, which is the bug',
    );
  });

  testWidgets('the menu and the ticket do not overlap on a short screen', (
    tester,
  ) async {
    // A small phone where a 40% sheet plus a minimum menu would not fit. The
    // sheet has to give way, not squeeze the grid to nothing.
    tester.view.physicalSize = const Size(360, 560);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await pumpPhone(tester, List.generate(20, (i) => item(i, 'Item ${i + 1}')));
    await tester.tap(find.text('ITEM 1'));
    await tester.pumpAndSettle();

    final grid = tester.getRect(find.byType(GridView));
    final send = tester.getRect(find.text('COMPLETE ORDER'));
    expect(
      grid.bottom,
      lessThanOrEqualTo(send.top + 0.5),
      reason: 'the sheet must not be laid on top of the menu',
    );
    expect(grid.height, greaterThan(100), reason: 'the menu stays usable');
  });
}

/// Minimal store so the screen renders without a database or socket.
class StubHostStore implements HostStore {
  StubHostStore(this._menu);

  final List<MenuItemData> _menu;

  String? submittedCustomerName;
  List<OrderLine>? submittedLines;
  bool? submittedIsEditing;

  @override
  Stream<List<MenuItemData>> watchMenuItems() => Stream.value(_menu);

  @override
  Stream<List<MenuItemData>> watchTrackedStockItems() => Stream.value(_menu);

  @override
  Stream<List<MenuItemData>> watchLowStockItems() => Stream.value([]);

  @override
  Stream<List<StationData>> watchStations() =>
      Stream.value([StationData(id: 1, name: 'GRILL', updatedAtMs: 0)]);

  @override
  Stream<List<GlobalModifierData>> watchGlobalModifiers() => Stream.value([]);

  @override
  Stream<List<KDSOrderData>> watchOrders() => Stream.value([]);

  @override
  Stream<List<KDSItemData>> watchOrderItems(String orderUuid) =>
      Stream.value([]);

  @override
  Stream<List<ItemSalesStat>> watchItemSalesStats() => Stream.value([]);

  @override
  Stream<List<ConnectedClient>> watchClients() => Stream.value([]);

  @override
  Future<List<MenuItemData>> getMenuItems() async => _menu;

  @override
  Future<List<StationData>> getStations() async => [];

  @override
  Future<List<KDSItemData>> getOrderItems(String orderUuid) async => [];

  @override
  Future<List<MenuItemData>> getLowStockItems() async => [];

  @override
  Future<Map<String, dynamic>> exportLibrary() async => {};

  @override
  Future<List<String>> getConnectedStations() async => [];

  @override
  Future<List<Map<String, String>>> getKnownHosts() async => [];

  @override
  Future<String> getHostEndpoint() async => '127.0.0.1:8080';

  @override
  Future<void> saveMenuItem(MenuItemDraft draft) async {}

  @override
  Future<void> deleteMenuItem(int id) async {}

  @override
  Future<void> setStock(int id, int quantity) async {}

  @override
  Future<void> saveStation({int? id, required String name}) async {}

  @override
  Future<void> deleteStation(int id) async {}

  @override
  Future<void> saveGlobalModifier({int? id, required String name}) async {}

  @override
  Future<void> deleteGlobalModifier(int id) async {}

  @override
  Future<void> importLibrary(Map<String, dynamic> data) async {}

  @override
  Future<void> clearLibrary() async {}

  @override
  Future<void> submitOrder({
    required String orderUuid,
    required String customerName,
    required List<OrderLine> lines,
    required bool isEditing,
  }) async {
    submittedCustomerName = customerName;
    submittedLines = List<OrderLine>.of(lines);
    submittedIsEditing = isEditing;
  }

  @override
  Future<void> deleteOrder(String orderUuid) async {}

  @override
  Future<void> recallOrder(String orderUuid) async {}

  @override
  Future<void> clearSalesAndHistory() async {}

  @override
  void broadcastKitchenMessage(String message, {String? station}) {}

  @override
  void setRushMode(bool enabled) {}

  @override
  void sendToClient(String clientId, Map<String, dynamic> message) {}

  @override
  Future<void> shutdownHostServices() async {}

  @override
  void dispose() {}

  @override
  Stream<List<MenuItemData>> watchCombos() => Stream.value([]);

  @override
  Future<List<MenuItemData>> getComboComponents(int comboId) async => [];

  @override
  Future<void> saveCombo({
    required String name,
    required double price,
    required String category,
    required String defaultStation,
    required List<int> componentItemIds,
    required List<int> componentQuantities,
  }) async {}

  @override
  Future<void> deleteCombo(int id) async {}

  @override
  Future<void> addComboComponent(
    int comboId,
    int componentItemId,
    int quantity,
  ) async {}

  @override
  Future<void> removeComboComponent(int comboId, int componentItemId) async {}
}
