import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config.dart';
import '../../../core/money/money.dart';
import '../../../data/feed/market_feed.dart';
import '../../../data/feed/mock_market_feed.dart';
import '../../../data/feed/quote.dart';

/// Single source of truth [MarketFeed] instance for the entire application.
final marketFeedProvider = Provider<MarketFeed>((ref) {
  final feed = MockMarketFeed()..start();
  ref.onDispose(feed.dispose);
  return feed;
});

/// Exposes and updates the configured per-stock tick rate (ticks/sec/stock).
class TickRateNotifier extends Notifier<int> {
  @override
  int build() {
    return ref.watch(marketFeedProvider).ticksPerSecondPerStock;
  }

  void setRate(int ticksPerSecondPerStock) {
    final clamped = ticksPerSecondPerStock.clamp(
      AppConfig.minTicksPerSecondPerStock,
      AppConfig.maxTicksPerSecondPerStock,
    );
    ref.read(marketFeedProvider).setTickRate(clamped);
    state = clamped;
  }
}

final tickRateProvider = NotifierProvider<TickRateNotifier, int>(
  TickRateNotifier.new,
);

/// Exposes whether the mock market feed is running or paused.
class FeedRunningNotifier extends Notifier<bool> {
  @override
  bool build() {
    return ref.watch(marketFeedProvider).isRunning;
  }

  void toggle() {
    final feed = ref.read(marketFeedProvider);
    if (feed.isRunning) {
      feed.stop();
      state = false;
    } else {
      feed.start();
      state = true;
    }
  }
}

final feedRunningProvider = NotifierProvider<FeedRunningNotifier, bool>(
  FeedRunningNotifier.new,
);

/// Per-symbol quote provider with autoDispose so:
/// - Only widgets watching [symbol] rebuild when [symbol] ticks.
/// - Removed symbols stop receiving stream updates once unwatched.
/// - Newly mounted/returned screens synchronously seed from [MarketFeed.currentQuote].
class QuoteNotifier extends Notifier<Quote> {
  QuoteNotifier(this.symbol);

  final String symbol;

  @override
  Quote build() {
    final feed = ref.watch(marketFeedProvider);
    final sub = feed.quoteStream(symbol).listen((quote) {
      state = quote;
    });
    ref.onDispose(sub.cancel);

    return feed.currentQuote(symbol) ??
        Quote(
          symbol: symbol,
          ltp: Money.zero,
          previousClose: Money.zero,
          previousLtp: Money.zero,
          sequence: 0,
          updatedAt: DateTime.now(),
        );
  }

  /// Synchronizes immediately with the authoritative [MarketFeed.currentQuote]
  /// when an action (such as order submission) reads a newer unflushed tick.
  void syncFromFeed() {
    final latest = ref.read(marketFeedProvider).currentQuote(symbol);
    if (latest != null && latest != state) {
      state = latest;
    }
  }
}

final quoteProvider = NotifierProvider.autoDispose
    .family<QuoteNotifier, Quote, String>(QuoteNotifier.new);
