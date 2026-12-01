import 'dart:async';

import 'package:equity_pulse/core/config.dart';
import 'package:equity_pulse/core/money/money.dart';
import 'package:equity_pulse/core/theme/app_theme.dart';
import 'package:equity_pulse/data/feed/market_feed.dart';
import 'package:equity_pulse/data/feed/quote.dart';
import 'package:equity_pulse/features/live_prices/application/market_feed_provider.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _RebuildTestFeed implements MarketFeed {
  _RebuildTestFeed() {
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

class _TrackedQuoteRow extends ConsumerWidget {
  const _TrackedQuoteRow({required this.symbol, required this.onBuild});

  final String symbol;
  final void Function(String symbol) onBuild;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    onBuild(symbol);
    final quote = ref.watch(quoteProvider(symbol));
    return Text('$symbol: ${quote.ltp.format()}');
  }
}

void main() {
  testWidgets(
    'only rows whose symbol ticked rebuild; untouched symbol rows remain at 1 build',
    (tester) async {
      final feed = _RebuildTestFeed();
      addTearDown(feed.dispose);

      final buildCounts = <String, int>{
        for (final symbol in AppConfig.allSymbols) symbol: 0,
      };

      await tester.pumpWidget(
        ProviderScope(
          overrides: [marketFeedProvider.overrideWithValue(feed)],
          child: MaterialApp(
            theme: AppTheme.dark,
            home: Scaffold(
              body: Column(
                children: <Widget>[
                  for (final symbol in AppConfig.allSymbols)
                    _TrackedQuoteRow(
                      symbol: symbol,
                      onBuild: (s) => buildCounts[s] = buildCounts[s]! + 1,
                    ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      // Initial mount builds every row once.
      for (final symbol in AppConfig.allSymbols) {
        expect(buildCounts[symbol], 1);
      }

      // Emit 4 ticks for RELIANCE and 2 ticks for INFY; all other 8 stay untouched.
      Future<void> emitAndPump(String symbol, int paise) async {
        feed.tick(symbol, Money.fromPaise(paise));
        await tester.pump();
        await tester.pump();
      }

      await emitAndPump('RELIANCE', 295000);
      await emitAndPump('RELIANCE', 295500);
      await emitAndPump('INFY', 187000);
      await emitAndPump('RELIANCE', 296000);
      await emitAndPump('INFY', 187500);
      await emitAndPump('RELIANCE', 296500);

      expect(buildCounts['RELIANCE'], 5); // 1 initial + 4 ticks
      expect(buildCounts['INFY'], 3); // 1 initial + 2 ticks
      for (final untouched in AppConfig.allSymbols.where(
        (s) => s != 'RELIANCE' && s != 'INFY',
      )) {
        expect(
          buildCounts[untouched],
          1,
          reason: '$untouched should not rebuild when only RELIANCE/INFY tick',
        );
      }
    },
  );
}
