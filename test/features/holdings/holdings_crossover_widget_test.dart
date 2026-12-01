import 'dart:async';

import 'package:equity_pulse/core/config.dart';
import 'package:equity_pulse/core/money/money.dart';
import 'package:equity_pulse/core/theme/app_theme.dart';
import 'package:equity_pulse/data/feed/market_feed.dart';
import 'package:equity_pulse/data/feed/quote.dart';
import 'package:equity_pulse/data/persistence/kv_store.dart';
import 'package:equity_pulse/features/holdings/domain/holding.dart';
import 'package:equity_pulse/features/holdings/presentation/holdings_screen.dart';
import 'package:equity_pulse/features/live_prices/application/market_feed_provider.dart';
import 'package:equity_pulse/features/ticket/application/portfolio_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _CrossoverFeed implements MarketFeed {
  _CrossoverFeed() {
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
    'Holdings dynamically reorders rows when P&L crosses over and preserves aggregate sum',
    (tester) async {
      final kvStore = InMemoryKvStore();
      final feed = _CrossoverFeed();
      addTearDown(feed.dispose);

      // Seed initial prices: RELIANCE ₹110 (+₹10 profit), TCS ₹195 (-₹5 loss).
      feed.tick('RELIANCE', const Money.fromPaise(11000));
      feed.tick('TCS', const Money.fromPaise(19500));

      final container = ProviderContainer(
        overrides: [
          kvStoreProvider.overrideWithValue(kvStore),
          marketFeedProvider.overrideWithValue(feed),
        ],
      );
      addTearDown(container.dispose);

      await container.read(holdingsMapProvider.notifier).setHoldings(
        const <String, Holding>{
          'RELIANCE': Holding(
            symbol: 'RELIANCE',
            quantity: 1,
            totalCost: Money.fromPaise(10000), // avg ₹100
          ),
          'TCS': Holding(
            symbol: 'TCS',
            quantity: 1,
            totalCost: Money.fromPaise(20000), // avg ₹200
          ),
        },
      );

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: AppTheme.dark,
            home: const HoldingsScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Default P&L descending: RELIANCE (+₹10) appears above TCS (-₹5).
      expect(
        tester.getTopLeft(find.text('RELIANCE')).dy,
        lessThan(tester.getTopLeft(find.text('TCS')).dy),
      );
      expect(find.textContaining('+₹5.00'), findsOneWidget);

      // TCS ticks from loss (-₹5) to gain (+₹30 @ ₹230), crossing RELIANCE (+₹10).
      feed.tick('TCS', const Money.fromPaise(23000));
      await tester.pumpAndSettle();

      // TCS must now appear above RELIANCE, and Total P&L = +₹30 + +₹10 = +₹40.00.
      expect(
        tester.getTopLeft(find.text('TCS')).dy,
        lessThan(tester.getTopLeft(find.text('RELIANCE')).dy),
      );
      expect(find.textContaining('+₹40.00'), findsOneWidget);
    },
  );
}
