import 'package:equity_pulse/core/money/money.dart';
import 'package:equity_pulse/core/theme/app_theme.dart';
import 'package:equity_pulse/data/feed/mock_market_feed.dart';
import 'package:equity_pulse/data/feed/quote.dart';
import 'package:equity_pulse/data/persistence/kv_store.dart';
import 'package:equity_pulse/features/holdings/domain/holding.dart';
import 'package:equity_pulse/features/holdings/presentation/holdings_screen.dart';
import 'package:equity_pulse/features/live_prices/application/market_feed_provider.dart';
import 'package:equity_pulse/features/live_prices/presentation/live_prices_screen.dart';
import 'package:equity_pulse/features/ticket/application/portfolio_providers.dart';
import 'package:equity_pulse/features/ticket/presentation/ticket_screen.dart';
import 'package:equity_pulse/features/watchlist/presentation/watchlist_screen.dart';
import 'package:equity_pulse/shared/widgets/flashing_price.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets(
    'FlashingPrice and ChangeSummaryText expose directional arrows without color alone',
    (tester) async {
      final upQuote = Quote(
        symbol: 'RELIANCE',
        ltp: const Money.fromPaise(295000),
        previousClose: const Money.fromPaise(294550),
        previousLtp: const Money.fromPaise(294800),
        sequence: 2,
        updatedAt: DateTime(2026),
      );
      final downQuote = Quote(
        symbol: 'TCS',
        ltp: const Money.fromPaise(410000),
        previousClose: const Money.fromPaise(412075),
        previousLtp: const Money.fromPaise(411000),
        sequence: 2,
        updatedAt: DateTime(2026),
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.dark,
          home: Scaffold(
            body: Column(
              children: <Widget>[
                FlashingPrice(quote: upQuote),
                ChangeSummaryText(
                  change: upQuote.change,
                  changePercent: upQuote.changePercent,
                ),
                FlashingPrice(quote: downQuote),
                ChangeSummaryText(
                  change: downQuote.change,
                  changePercent: downQuote.changePercent,
                ),
              ],
            ),
          ),
        ),
      );

      expect(find.textContaining('▲'), findsNWidgets(2));
      expect(find.textContaining('▼'), findsNWidgets(2));
    },
  );

  testWidgets(
    'Market, Watchlist, Holdings, and Ticket do not overflow at 2.0x text scale',
    (tester) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final kvStore = InMemoryKvStore();
      final feed = MockMarketFeed();
      addTearDown(feed.dispose);

      final container = ProviderContainer(
        overrides: [
          kvStoreProvider.overrideWithValue(kvStore),
          marketFeedProvider.overrideWithValue(feed),
        ],
      );
      addTearDown(container.dispose);

      await container.read(holdingsMapProvider.notifier).setHoldings(
        const <String, Holding>{
          'BHARTIARTL': Holding(
            symbol: 'BHARTIARTL',
            quantity: 12,
            totalCost: Money.fromPaise(1800000),
          ),
        },
      );

      Future<void> pumpScaled(Widget screen) async {
        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: MaterialApp(
              theme: AppTheme.dark,
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(context)
                    .copyWith(textScaler: const TextScaler.linear(2.0)),
                child: child!,
              ),
              home: screen,
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      }

      await pumpScaled(const LivePricesScreen());
      await pumpScaled(const WatchlistScreen());
      await pumpScaled(const HoldingsScreen());
      await pumpScaled(const TicketScreen(initialSymbol: 'BHARTIARTL'));
    },
  );
}
