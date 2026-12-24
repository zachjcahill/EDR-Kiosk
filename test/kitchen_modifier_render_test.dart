import 'package:dartkds/models/order_status.dart';
import 'package:dartkds/providers/client_state_provider.dart';
import 'package:dartkds/providers/app_state_providers.dart';
import 'package:dartkds/providers/settings_provider.dart';
import 'package:dartkds/ui/client/client_home.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('kitchen ticket displays structured modifiers', (tester) async {
    tester.view.physicalSize = const Size(900, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final order = ClientOrder(
      uuid: 'test-order-001',
      customerName: '007',
      timestamp: DateTime.now(),
      status: OrderStatus.values.first,
      items: [
        ClientItem(
          uuid: 'item-001',
          name: 'Burrito',
          modifiers: ['Protein: Tofu', 'Side: Rice'],
          stationTag: 'GRILL',
        ),
      ],
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          globalPulseProvider.overrideWith((ref) => Stream<double>.value(1.0)),
        ],
        child: MaterialApp(
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: 360,
                height: 600,
                child: TicketCard(
                  order: order,
                  stationFilter: 'GRILL',
                  settings: AppSettings(),
                ),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.pump();

    expect(find.text('007'), findsOneWidget);
    expect(find.textContaining('#TEST'), findsNothing);
    expect(find.text('BURRITO'), findsOneWidget);
    expect(find.text('PROTEIN: TOFU'), findsOneWidget);
    expect(find.text('SIDE: RICE'), findsOneWidget);
    expect(find.text('PROTEIN: CHICKEN'), findsNothing);

    // The ticket must display a live MM:SS timer.
    expect(find.text('00:00'), findsOneWidget);

    await tester.pump(const Duration(seconds: 1));

    expect(find.text('00:01'), findsOneWidget);

    // Dispose the ticket to verify its periodic clock is canceled.
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });
}
