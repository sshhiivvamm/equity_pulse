import 'quote.dart';

/// Single source of truth for real-time market quotes across the application.
abstract interface class MarketFeed {
  /// Coalesced stream emitting only symbols that changed in the latest window.
  Stream<Map<String, Quote>> get batchStream;

  /// Per-symbol quote stream emitting updates only for [symbol].
  Stream<Quote> quoteStream(String symbol);

  /// Latest synchronous snapshot for all known symbols.
  Map<String, Quote> get currentQuotes;

  /// Latest synchronous snapshot for [symbol], or `null` if unknown.
  Quote? currentQuote(String symbol);

  /// Configured ticks emitted per second per stock.
  int get ticksPerSecondPerStock;

  /// Whether the feed is actively emitting ticks.
  bool get isRunning;

  /// Updates the tick rate dynamically without losing current prices.
  void setTickRate(int ticksPerSecondPerStock);

  /// Starts (or resumes) tick emission.
  void start();

  /// Pauses tick emission cleanly without resetting state.
  void stop();

  /// Releases stream controllers and timers.
  void dispose();
}
