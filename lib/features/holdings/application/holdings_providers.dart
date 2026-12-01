import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/feed/quote.dart';
import '../../live_prices/application/market_feed_provider.dart';
import '../../ticket/application/portfolio_providers.dart';
import '../domain/holding.dart';
import '../domain/holdings_math.dart';

@immutable
class HoldingsSortConfig {
  const HoldingsSortConfig({
    this.field = HoldingsSortField.pnl,
    this.direction = SortDirection.descending,
  });

  final HoldingsSortField field;
  final SortDirection direction;

  HoldingsSortConfig toggleOrSelect(HoldingsSortField nextField) {
    if (nextField == field) {
      return HoldingsSortConfig(
        field: field,
        direction: direction == SortDirection.descending
            ? SortDirection.ascending
            : SortDirection.descending,
      );
    }
    return HoldingsSortConfig(
      field: nextField,
      direction: nextField == HoldingsSortField.symbol
          ? SortDirection.ascending
          : SortDirection.descending,
    );
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is HoldingsSortConfig &&
            other.field == field &&
            other.direction == direction);
  }

  @override
  int get hashCode => Object.hash(field, direction);
}

class HoldingsSortNotifier extends Notifier<HoldingsSortConfig> {
  @override
  HoldingsSortConfig build() => const HoldingsSortConfig();

  void selectField(HoldingsSortField field) {
    state = state.toggleOrSelect(field);
  }
}

final holdingsSortProvider =
    NotifierProvider<HoldingsSortNotifier, HoldingsSortConfig>(
      HoldingsSortNotifier.new,
    );

@immutable
class HoldingsSnapshot {
  const HoldingsSnapshot({required this.rows, required this.summary});

  static const HoldingsSnapshot empty = HoldingsSnapshot(
    rows: <HoldingValuation>[],
    summary: PortfolioSummary.empty,
  );

  final List<HoldingValuation> rows;
  final PortfolioSummary summary;

  List<String> get orderedSymbols =>
      rows.map((r) => r.symbol).toList(growable: false);
}

/// Maintains the live mark-to-market snapshot of all holdings, updating only
/// when held symbols tick, holdings change, or sort configuration changes.
class HoldingsSnapshotNotifier extends Notifier<HoldingsSnapshot> {
  @override
  HoldingsSnapshot build() {
    final holdings = ref.watch(holdingsMapProvider);
    final sort = ref.watch(holdingsSortProvider);
    final feed = ref.watch(marketFeedProvider);

    if (holdings.isEmpty) {
      return HoldingsSnapshot.empty;
    }

    final sub = feed.batchStream.listen((changedQuotes) {
      var affectsHeld = false;
      for (final symbol in changedQuotes.keys) {
        if (holdings.containsKey(symbol)) {
          affectsHeld = true;
          break;
        }
      }
      if (affectsHeld) {
        state = _compute(holdings, feed.currentQuotes, sort);
      }
    });
    ref.onDispose(sub.cancel);

    return _compute(holdings, feed.currentQuotes, sort);
  }

  HoldingsSnapshot _compute(
    Map<String, Holding> holdings,
    Map<String, Quote> quotes,
    HoldingsSortConfig sort,
  ) {
    final valuations = <HoldingValuation>[];
    for (final holding in holdings.values) {
      final quote = quotes[holding.symbol];
      if (quote == null) continue;
      valuations.add(HoldingsMath.evaluate(holding: holding, quote: quote));
    }
    final sorted = HoldingsMath.sortRows(
      valuations,
      field: sort.field,
      direction: sort.direction,
    );
    final summary = HoldingsMath.summarize(sorted);
    return HoldingsSnapshot(
      rows: List<HoldingValuation>.unmodifiable(sorted),
      summary: summary,
    );
  }
}

final holdingsSnapshotProvider =
    NotifierProvider.autoDispose<HoldingsSnapshotNotifier, HoldingsSnapshot>(
      HoldingsSnapshotNotifier.new,
    );

/// Emits the ordered list of held symbols only when the sort order actually
/// changes, avoiding unnecessary full-list rebuilds on every price tick.
final orderedHoldingSymbolsProvider = Provider.autoDispose<List<String>>((ref) {
  final symbols = ref.watch(
    holdingsSnapshotProvider.select((snap) => snap.orderedSymbols),
  );
  return symbols;
}, dependencies: null);
