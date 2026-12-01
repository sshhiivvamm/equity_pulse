import 'dart:async';
import 'dart:math';

import '../../core/config.dart';
import '../../core/money/money.dart';
import 'market_feed.dart';
import 'quote.dart';

/// In-process random-walk market feed with frame-aligned tick coalescing.
///
/// Even under stress loads (e.g. 15 ticks/sec/stock = 150 ticks/sec overall),
/// raw ticks are coalesced over [coalesceInterval] (~16 ms) and emitted once
/// per window only for symbols that actually changed, preventing UI rebuild storms.
class MockMarketFeed implements MarketFeed {
  MockMarketFeed({
    List<StockInfo> stocks = AppConfig.stocks,
    int initialTicksPerSecondPerStock = AppConfig.defaultTicksPerSecondPerStock,
    this._coalesceInterval = AppConfig.feedCoalesceInterval,
    int seed = AppConfig.defaultFeedSeed,
    DateTime Function()? clock,
  }) : _stocks = List<StockInfo>.unmodifiable(stocks),
       _random = Random(seed),
       _clock = clock ?? DateTime.now,
       _ticksPerSecondPerStock = initialTicksPerSecondPerStock.clamp(
         AppConfig.minTicksPerSecondPerStock,
         AppConfig.maxTicksPerSecondPerStock,
       ) {
    final now = _clock();
    for (final stock in _stocks) {
      _latestQuotes[stock.symbol] = Quote(
        symbol: stock.symbol,
        ltp: stock.initialPrice,
        previousClose: stock.initialPrice,
        previousLtp: stock.initialPrice,
        sequence: 0,
        updatedAt: now,
      );
      _symbolControllers[stock.symbol] = StreamController<Quote>.broadcast();
    }
  }

  final List<StockInfo> _stocks;
  final Duration _coalesceInterval;
  final Random _random;
  final DateTime Function() _clock;

  final Map<String, Quote> _latestQuotes = <String, Quote>{};
  final Map<String, StreamController<Quote>> _symbolControllers =
      <String, StreamController<Quote>>{};
  final StreamController<Map<String, Quote>> _batchController =
      StreamController<Map<String, Quote>>.broadcast();
  final Set<String> _dirtySymbols = <String>{};

  Timer? _tickTimer;
  Timer? _coalesceTimer;
  int _ticksPerSecondPerStock;
  int _roundRobinIndex = 0;
  bool _isRunning = false;
  bool _isDisposed = false;

  @override
  Stream<Map<String, Quote>> get batchStream => _batchController.stream;

  @override
  Stream<Quote> quoteStream(String symbol) {
    final controller = _symbolControllers[symbol];
    if (controller == null) {
      return const Stream<Quote>.empty();
    }
    return controller.stream;
  }

  @override
  Map<String, Quote> get currentQuotes =>
      Map<String, Quote>.unmodifiable(_latestQuotes);

  @override
  Quote? currentQuote(String symbol) => _latestQuotes[symbol];

  @override
  int get ticksPerSecondPerStock => _ticksPerSecondPerStock;

  @override
  bool get isRunning => _isRunning;

  @override
  void setTickRate(int ticksPerSecondPerStock) {
    if (_isDisposed) return;
    final clamped = ticksPerSecondPerStock.clamp(
      AppConfig.minTicksPerSecondPerStock,
      AppConfig.maxTicksPerSecondPerStock,
    );
    if (clamped == _ticksPerSecondPerStock) {
      return;
    }
    _ticksPerSecondPerStock = clamped;
    if (_isRunning) {
      _rescheduleTickTimer();
    }
  }

  @override
  void start() {
    if (_isDisposed || _isRunning || _stocks.isEmpty) {
      return;
    }
    _isRunning = true;
    _rescheduleTickTimer();
  }

  @override
  void stop() {
    _isRunning = false;
    _tickTimer?.cancel();
    _tickTimer = null;
    _coalesceTimer?.cancel();
    _coalesceTimer = null;
    _dirtySymbols.clear();
  }

  @override
  void dispose() {
    if (_isDisposed) return;
    stop();
    _isDisposed = true;
    _batchController.close();
    for (final controller in _symbolControllers.values) {
      controller.close();
    }
  }

  void _rescheduleTickTimer() {
    _tickTimer?.cancel();
    if (_stocks.isEmpty) return;

    final totalTicksPerSec = _ticksPerSecondPerStock * _stocks.length;
    // Cap timer cadence to >= 10 ms to stay friendly with the Dart event loop,
    // generating multiple ticks per wake-up when total rate exceeds 100/sec.
    final rawIntervalMs = (1000 / totalTicksPerSec).floor();
    final timerMs = max(10, rawIntervalMs);
    final ticksPerWake = max(1, (totalTicksPerSec * timerMs / 1000).round());

    _tickTimer = Timer.periodic(Duration(milliseconds: timerMs), (_) {
      if (!_isRunning || _isDisposed) return;
      for (var i = 0; i < ticksPerWake; i++) {
        _generateNextTick();
      }
      _scheduleCoalesceFlush();
    });
  }

  void _generateNextTick() {
    // Mix round-robin fairness with jitter so all 10 symbols tick at the target
    // rate without synchronized robotic updates.
    final stock = _stocks[_roundRobinIndex % _stocks.length];
    _roundRobinIndex = (_roundRobinIndex + 1) % _stocks.length;

    final current = _latestQuotes[stock.symbol];
    if (current == null) return;

    final nextLtp = _nextRandomWalkPrice(
      current: current.ltp,
      reference: current.previousClose,
    );

    _latestQuotes[stock.symbol] = current.copyWith(
      ltp: nextLtp,
      previousLtp: current.ltp,
      sequence: current.sequence + 1,
      updatedAt: _clock(),
    );
    _dirtySymbols.add(stock.symbol);
  }

  Money _nextRandomWalkPrice({
    required Money current,
    required Money reference,
  }) {
    // Random step in [-35, +35] bps, quantized to ₹0.05 (5 paise) ticks.
    // Force non-zero movement most of the time so flashes are visible.
    var bpsDelta = _random.nextInt(71) - 35;
    if (bpsDelta == 0) {
      bpsDelta = _random.nextBool() ? 8 : -8;
    }

    // Subtle mean-reversion if price drifts >10% from reference close.
    final driftRatio = (current.paise - reference.paise) / reference.paise;
    if (driftRatio > 0.10) {
      bpsDelta -= 12;
    } else if (driftRatio < -0.10) {
      bpsDelta += 12;
    }

    var rawDeltaPaise = (current.paise * bpsDelta / 10000).round();
    if (rawDeltaPaise == 0) {
      rawDeltaPaise = bpsDelta >= 0
          ? AppConfig.tickSizePaise
          : -AppConfig.tickSizePaise;
    }

    // Snap to 5-paise NSE tick increment.
    final snappedDelta =
        ((rawDeltaPaise / AppConfig.tickSizePaise).round()) *
        AppConfig.tickSizePaise;
    final candidatePaise = current.paise + snappedDelta;

    final minPaise = max(100, (reference.paise * 0.5).round());
    final maxPaise = (reference.paise * 2.0).round();
    return Money.fromPaise(candidatePaise.clamp(minPaise, maxPaise));
  }

  void _scheduleCoalesceFlush() {
    if (_coalesceTimer != null || _dirtySymbols.isEmpty) {
      return;
    }
    _coalesceTimer = Timer(_coalesceInterval, _flushCoalescedQuotes);
  }

  void _flushCoalescedQuotes() {
    _coalesceTimer = null;
    if (!_isRunning || _isDisposed || _dirtySymbols.isEmpty) {
      return;
    }

    final changed = <String, Quote>{};
    for (final symbol in _dirtySymbols) {
      final quote = _latestQuotes[symbol];
      if (quote != null) {
        changed[symbol] = quote;
        final symController = _symbolControllers[symbol];
        if (symController != null && !symController.isClosed) {
          symController.add(quote);
        }
      }
    }
    _dirtySymbols.clear();

    if (changed.isNotEmpty && !_batchController.isClosed) {
      _batchController.add(Map<String, Quote>.unmodifiable(changed));
    }
  }
}
