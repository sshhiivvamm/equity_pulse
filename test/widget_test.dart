import 'package:equity_pulse/app.dart';
import 'package:equity_pulse/data/feed/mock_market_feed.dart';
import 'package:equity_pulse/data/persistence/kv_store.dart';
import 'package:equity_pulse/features/live_prices/application/market_feed_provider.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets(
    'navigates Watchlists -> Market -> Ticket -> executes Buy -> shows Holdings',
    (tester) async {
      final kvStore = InMemoryKvStore();
      final feed = MockMarketFeed();
      addTearDown(feed.dispose);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            kvStoreProvider.overrideWithValue(kvStore),
            marketFeedProvider.overrideWithValue(feed),
          ],
          child: const EquityPulseApp(),
        ),
      );
      await tester.pumpAndSettle();

      // Default watchlist is visible with RELIANCE.
      expect(find.text('Watchlists'), findsWidgets);
      expect(find.text('RELIANCE'), findsOneWidget);

      // Switch to Live Market tab and scroll to verify 10th stock renders.
      await tester.tap(find.text('Market'));
      await tester.pumpAndSettle();
      expect(find.text('Live Market'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.text('AXISBANK'),
        200,
        scrollable: find.byType(Scrollable).last,
      );
      expect(find.text('AXISBANK'), findsOneWidget);

      // Tap AXISBANK row to open pre-filled Buy/Sell Ticket.
      await tester.tap(find.text('AXISBANK'));
      await tester.pumpAndSettle();
      expect(find.text('Order Ticket'), findsOneWidget);
      expect(find.text('BUY AXISBANK'), findsOneWidget);

      // Submit market buy for 1 share and confirm execution.
      await tester.tap(find.text('BUY AXISBANK'));
      await tester.pumpAndSettle();
      expect(find.text('Order Executed'), findsOneWidget);
      expect(find.text('BOUGHT 1 AXISBANK'), findsOneWidget);

      // Navigate to Holdings and verify position appears.
      await tester.tap(find.text('View Holdings'));
      await tester.pumpAndSettle();
      expect(find.text('Holdings'), findsWidgets);
      expect(find.text('AXISBANK'), findsOneWidget);
      expect(find.text('1 qty'), findsOneWidget);
    },
  );
}
