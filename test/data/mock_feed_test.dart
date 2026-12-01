import 'package:equity_pulse/core/config.dart';
import 'package:equity_pulse/data/feed/mock_market_feed.dart';
import 'package:equity_pulse/data/feed/quote.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('MockMarketFeed', () {
    test('initializes all 10 required NSE stocks with valid prices', () {
      final feed = MockMarketFeed();
      addTearDown(feed.dispose);

      expect(feed.currentQuotes.length, 10);
      for (final symbol in AppConfig.allSymbols) {
        final quote = feed.currentQuote(symbol);
        expect(quote, isNotNull);
        expect(quote!.ltp.paise, greaterThan(0));
      }
    });

    test(
      'start, stop, and restart resume cleanly without duplicate emissions',
      () async {
        final feed = MockMarketFeed(
          initialTicksPerSecondPerStock: 10,
          coalesceInterval: const Duration(milliseconds: 10),
        );
        addTearDown(feed.dispose);

        final received = <Map<String, Quote>>[];
        final sub = feed.batchStream.listen(received.add);
        addTearDown(sub.cancel);

        feed.start();
        expect(feed.isRunning, isTrue);
        await Future<void>.delayed(const Duration(milliseconds: 120));
        final countBeforeStop = received.length;
        expect(countBeforeStop, greaterThan(0));

        feed.stop();
        expect(feed.isRunning, isFalse);
        await Future<void>.delayed(const Duration(milliseconds: 80));
        expect(received.length, countBeforeStop);

        feed.start();
        expect(feed.isRunning, isTrue);
        await Future<void>.delayed(const Duration(milliseconds: 120));
        expect(received.length, greaterThan(countBeforeStop));
      },
    );

    test(
      'coalesces high-rate stress ticks without throwing or dropping state',
      () async {
        final feed = MockMarketFeed(
          initialTicksPerSecondPerStock: 15, // 150 ticks/sec across 10 stocks
          coalesceInterval: const Duration(milliseconds: 16),
        );
        addTearDown(feed.dispose);

        var batchCount = 0;
        final sub = feed.batchStream.listen((_) => batchCount++);
        addTearDown(sub.cancel);

        feed.start();
        await Future<void>.delayed(const Duration(milliseconds: 220));
        feed.stop();

        // At ~16ms coalesce over 220ms, batches are bounded (~<= 15) despite 30+ raw ticks.
        expect(batchCount, greaterThan(0));
        expect(batchCount, lessThanOrEqualTo(20));

        final anyMoved = feed.currentQuotes.values.any((q) => q.sequence > 0);
        expect(anyMoved, isTrue);
      },
    );
  });
}
