import 'package:equity_pulse/core/config.dart';
import 'package:equity_pulse/core/money/money.dart';
import 'package:equity_pulse/core/theme/app_theme.dart';
import 'package:equity_pulse/data/feed/mock_market_feed.dart';
import 'package:equity_pulse/data/persistence/kv_store.dart';
import 'package:equity_pulse/features/holdings/domain/holding.dart';
import 'package:equity_pulse/features/live_prices/application/market_feed_provider.dart';
import 'package:equity_pulse/features/ticket/application/portfolio_providers.dart';
import 'package:equity_pulse/features/ticket/domain/order.dart';
import 'package:equity_pulse/features/watchlist/application/watchlist_providers.dart';
import 'package:equity_pulse/features/watchlist/presentation/watchlist_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets(
    'WalletBalancePill shows live balance and Reset Demo Account restores defaults after confirm',
    (tester) async {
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

      // Mutate wallet, holdings, orders, and watchlists away from defaults.
      await container
          .read(walletBalanceProvider.notifier)
          .updateBalance(const Money.fromPaise(50000000)); // ₹5,00,000.00
      await container.read(holdingsMapProvider.notifier).setHoldings(
        const <String, Holding>{
          'RELIANCE': Holding(
            symbol: 'RELIANCE',
            quantity: 5,
            totalCost: Money.fromPaise(1500000),
          ),
        },
      );
      await container
          .read(ordersProvider.notifier)
          .recordOrder(
            OrderRecord(
              id: 'ORD-1',
              symbol: 'RELIANCE',
              side: OrderSide.buy,
              quantity: 5,
              executionPrice: const Money.fromPaise(300000),
              totalValue: const Money.fromPaise(1500000),
              executedAt: DateTime(2026),
              walletBalanceAfter: const Money.fromPaise(50000000),
            ),
          );
      await container
          .read(watchlistsProvider.notifier)
          .createWatchlist('Custom');

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: AppTheme.dark,
            home: const WatchlistScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // App bar pill displays mutated wallet balance.
      expect(find.text('₹5,00,000.00'), findsOneWidget);
      expect(find.text('Custom (0)'), findsOneWidget);

      // Open overflow menu -> Reset Demo Account -> confirm Reset.
      await tester.tap(find.byTooltip('Manage Watchlist'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Reset Demo Account'));
      await tester.pumpAndSettle();

      expect(find.text('Reset Demo Account?'), findsOneWidget);
      await tester.tap(find.widgetWithText(FilledButton, 'Reset'));
      await tester.pumpAndSettle();

      // Verify state + pill + storage restored to defaults.
      expect(
        container.read(walletBalanceProvider),
        AppConfig.defaultStartingBalance,
      );
      expect(container.read(holdingsMapProvider), isEmpty);
      expect(container.read(ordersProvider), isEmpty);
      expect(container.read(watchlistsProvider).watchlists.length, 2);
      expect(find.text('₹10,00,000.00'), findsOneWidget);
      expect(find.text('Custom (0)'), findsNothing);
    },
  );
}
