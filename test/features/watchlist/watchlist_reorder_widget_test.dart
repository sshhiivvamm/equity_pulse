import 'dart:async';

import 'package:equity_pulse/core/config.dart';
import 'package:equity_pulse/core/money/money.dart';
import 'package:equity_pulse/core/theme/app_theme.dart';
import 'package:equity_pulse/data/feed/market_feed.dart';
import 'package:equity_pulse/data/feed/quote.dart';
import 'package:equity_pulse/data/persistence/kv_store.dart';
import 'package:equity_pulse/features/live_prices/application/market_feed_provider.dart';
import 'package:equity_pulse/features/watchlist/application/watchlist_providers.dart';
import 'package:equity_pulse/features/watchlist/presentation/watchlist_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _TestFeed implements MarketFeed {
  _TestFeed() {
    for (final stock in AppConfig.stocks) {
      _quotes[stock.symbol] = Quote(
        symbol: stock.symbol,
        ltp: stock.initialPrice,
        previousClose: stock.initialPrice,
        previousLtp: stock.initialPrice,
        sequence: 1,
        updatedAt: DateTime(2026),
      );
      _controllers[stock.symbol] = StreamController<Quote>.broadcast();
    }
  }

  final Map<String, Quote> _quotes = <String, Quote>{};
  final Map<String, StreamController<Quote>> _controllers =
      <String, StreamController<Quote>>{};
  final StreamController<Map<String, Quote>> _batchController =
      StreamController<Map<String, Quote>>.broadcast();

  void tick(String symbol, Money nextPrice) {
    final prev = _quotes[symbol]!;
    final updated = prev.copyWith(
      ltp: nextPrice,
      previousLtp: prev.ltp,
      sequence: prev.sequence + 1,
    );
    _quotes[symbol] = updated;
    _controllers[symbol]!.add(updated);
    _batchController.add(<String, Quote>{symbol: updated});
  }

  @override
  Stream<Map<String, Quote>> get batchStream => _batchController.stream;

  @override
  Quote? currentQuote(String symbol) => _quotes[symbol];

  @override
  Map<String, Quote> get currentQuotes =>
      Map<String, Quote>.unmodifiable(_quotes);

  @override
  bool get isRunning => true;

  @override
  int get ticksPerSecondPerStock => 2;

  @override
  Stream<Quote> quoteStream(String symbol) =>
      _controllers[symbol]?.stream ?? const Stream<Quote>.empty();

  @override
  void setTickRate(int ticksPerSecondPerStock) {}

  @override
  void start() {}

  @override
  void stop() {}

  @override
  void dispose() {
    _batchController.close();
    for (final c in _controllers.values) {
      c.close();
    }
  }
}

void main() {
  testWidgets(
    'reordering watchlist rows preserves live price binding by symbol, not index',
    (tester) async {
      final kvStore = InMemoryKvStore();
      final feed = _TestFeed();
      addTearDown(feed.dispose);

      final container = ProviderContainer(
        overrides: [
          kvStoreProvider.overrideWithValue(kvStore),
          marketFeedProvider.overrideWithValue(feed),
        ],
      );
      addTearDown(container.dispose);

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

      // Default watchlist order: RELIANCE (0), TCS (1), INFY (2), HDFCBANK (3).
      final relianceBeforeY = tester.getTopLeft(find.text('RELIANCE')).dy;
      final tcsBeforeY = tester.getTopLeft(find.text('TCS')).dy;
      expect(relianceBeforeY, lessThan(tcsBeforeY));

      // Move TCS from index 1 to index 0 (above RELIANCE).
      await container
          .read(watchlistsProvider.notifier)
          .reorderSymbols('wl-default', 1, 0);
      await tester.pumpAndSettle();

      final tcsAfterY = tester.getTopLeft(find.text('TCS')).dy;
      final relianceAfterY = tester.getTopLeft(find.text('RELIANCE')).dy;
      expect(tcsAfterY, lessThan(relianceAfterY));

      // Tick TCS to ₹4,250.00 and RELIANCE to ₹2,800.00.
      feed.tick('TCS', const Money.fromPaise(425000));
      feed.tick('RELIANCE', const Money.fromPaise(280000));
      await tester.pumpAndSettle();

      // Verify each price renders vertically aligned with its own symbol row,
      // including its directional ▲ / ▼ indicator.
      final tcsPriceY = tester.getTopLeft(find.text('▲ ₹4,250.00')).dy;
      final reliancePriceY = tester.getTopLeft(find.text('▼ ₹2,800.00')).dy;
      expect((tcsPriceY - tcsAfterY).abs(), lessThan(20));
      expect((reliancePriceY - relianceAfterY).abs(), lessThan(20));
    },
  );
}
