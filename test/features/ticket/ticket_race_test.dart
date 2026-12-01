import 'dart:async';

import 'package:equity_pulse/core/money/money.dart';
import 'package:equity_pulse/core/theme/app_theme.dart';
import 'package:equity_pulse/data/feed/market_feed.dart';
import 'package:equity_pulse/data/feed/quote.dart';
import 'package:equity_pulse/data/persistence/kv_store.dart';
import 'package:equity_pulse/features/live_prices/application/market_feed_provider.dart';
import 'package:equity_pulse/features/ticket/application/portfolio_providers.dart';
import 'package:equity_pulse/features/ticket/presentation/ticket_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _ControlledRaceFeed implements MarketFeed {
  _ControlledRaceFeed(Money initialPrice) {
    _current['RELIANCE'] = Quote(
      symbol: 'RELIANCE',
      ltp: initialPrice,
      previousClose: initialPrice,
      previousLtp: initialPrice,
      sequence: 1,
      updatedAt: DateTime(2026),
    );
  }

  final Map<String, Quote> _current = <String, Quote>{};
  final StreamController<Quote> _relianceController =
      StreamController<Quote>.broadcast();
  final StreamController<Map<String, Quote>> _batchController =
      StreamController<Map<String, Quote>>.broadcast();

  /// Updates the authoritative submit-time LTP without yet emitting on the
  /// coalesced UI stream, simulating a tick inside the 16 ms coalesce window.
  void advanceCurrentWithoutEmit(Money nextPrice) {
    final prev = _current['RELIANCE']!;
    _current['RELIANCE'] = prev.copyWith(
      ltp: nextPrice,
      previousLtp: prev.ltp,
      sequence: prev.sequence + 1,
    );
  }

  void emitQuote(Money nextPrice) {
    advanceCurrentWithoutEmit(nextPrice);
    final updated = _current['RELIANCE']!;
    _relianceController.add(updated);
    _batchController.add(<String, Quote>{'RELIANCE': updated});
  }

  @override
  Stream<Map<String, Quote>> get batchStream => _batchController.stream;

  @override
  Quote? currentQuote(String symbol) => _current[symbol];

  @override
  Map<String, Quote> get currentQuotes =>
      Map<String, Quote>.unmodifiable(_current);

  @override
  bool get isRunning => true;

  @override
  int get ticksPerSecondPerStock => 2;

  @override
  Stream<Quote> quoteStream(String symbol) => symbol == 'RELIANCE'
      ? _relianceController.stream
      : const Stream<Quote>.empty();

  @override
  void setTickRate(int ticksPerSecondPerStock) {}

  @override
  void start() {}

  @override
  void stop() {}

  @override
  void dispose() {
    _relianceController.close();
    _batchController.close();
  }
}

void main() {
  testWidgets(
    'blocks Buy when LTP spikes between UI validation and submit, syncs LTP, and clears error on recovery',
    (tester) async {
      final kvStore = InMemoryKvStore();
      // Wallet balance ₹100.00
      await kvStore.setInt('ep_wallet_balance_paise_v1', 10000);

      final feed = _ControlledRaceFeed(const Money.fromPaise(10000));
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
            home: const TicketScreen(initialSymbol: 'RELIANCE'),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // At ₹100.00 with ₹100.00 balance, qty=1 is affordable and BUY is enabled.
      expect(find.text('₹100.00'), findsWidgets);
      final buyButton = find.widgetWithText(FilledButton, 'BUY RELIANCE');
      expect(tester.widget<FilledButton>(buyButton).onPressed, isNotNull);

      // Tick occurs between UI validation and submit tap (before stream flush).
      feed.advanceCurrentWithoutEmit(const Money.fromPaise(10500));

      await tester.tap(buyButton);
      await tester.pumpAndSettle();

      // Submit must be blocked with inline error and wallet untouched.
      expect(
        container.read(walletBalanceProvider),
        const Money.fromPaise(10000),
      );
      expect(container.read(ordersProvider), isEmpty);
      expect(find.textContaining('Insufficient balance'), findsOneWidget);
      // Displayed LTP should sync to the submit-time quote (₹105.00).
      expect(find.text('₹105.00'), findsWidgets);

      // When price later drops back to ₹95.00, the stale submit error clears.
      feed.emitQuote(const Money.fromPaise(9500));
      await tester.pumpAndSettle();
      expect(find.textContaining('Insufficient balance'), findsNothing);
    },
  );
}
