import '../../../core/money/money.dart';
import '../../../data/feed/quote.dart';
import 'holding.dart';

enum HoldingsSortField { pnl, symbol, currentValue }

enum SortDirection { ascending, descending }

/// Pure domain calculations for holdings positions, mark-to-market valuation,
/// aggregate totals, and sorting.
abstract final class HoldingsMath {
  /// Updates (or creates) a holding after a successful BUY execution.
  static Holding applyBuy({
    Holding? existing,
    required String symbol,
    required int buyQuantity,
    required Money executionPrice,
  }) {
    if (buyQuantity <= 0) {
      throw ArgumentError.value(buyQuantity, 'buyQuantity', 'Must be positive');
    }
    final addedCost = executionPrice * buyQuantity;
    if (existing == null) {
      return Holding(
        symbol: symbol,
        quantity: buyQuantity,
        totalCost: addedCost,
      );
    }
    return Holding(
      symbol: symbol,
      quantity: existing.quantity + buyQuantity,
      totalCost: existing.totalCost + addedCost,
    );
  }

  /// Updates (or removes, returning `null`) a holding after a SELL execution.
  static Holding? applySell({
    required Holding existing,
    required int sellQuantity,
  }) {
    if (sellQuantity <= 0) {
      throw ArgumentError.value(
        sellQuantity,
        'sellQuantity',
        'Must be positive',
      );
    }
    if (sellQuantity > existing.quantity) {
      throw StateError(
        'Cannot sell $sellQuantity of ${existing.symbol}; held ${existing.quantity}',
      );
    }
    final remainingQty = existing.quantity - sellQuantity;
    if (remainingQty == 0) {
      return null;
    }

    // Preserve average cost proportionally in exact integer paise.
    final remainingCost = Money.dividePaiseHalfUp(
      BigInt.from(existing.totalCost.paise) * BigInt.from(remainingQty),
      existing.quantity,
    );
    return Holding(
      symbol: existing.symbol,
      quantity: remainingQty,
      totalCost: remainingCost,
    );
  }

  /// Evaluates live P&L for a single [holding] against [quote].
  static HoldingValuation evaluate({
    required Holding holding,
    required Quote quote,
  }) {
    final invested = holding.totalCost;
    final currentValue = quote.ltp * holding.quantity;
    final pnl = currentValue - invested;
    final pnlPercent = Money.percentChange(pnl, invested);
    return HoldingValuation(
      holding: holding,
      ltp: quote.ltp,
      invested: invested,
      currentValue: currentValue,
      pnl: pnl,
      pnlPercent: pnlPercent,
    );
  }

  /// Sums individual [HoldingValuation] rows so the aggregate header is
  /// guaranteed to match the sum of displayed rows at any tick.
  static PortfolioSummary summarize(List<HoldingValuation> rows) {
    if (rows.isEmpty) {
      return PortfolioSummary.empty;
    }
    var totalInvested = Money.zero;
    var currentValue = Money.zero;
    var totalPnl = Money.zero;
    for (final row in rows) {
      totalInvested = totalInvested + row.invested;
      currentValue = currentValue + row.currentValue;
      totalPnl = totalPnl + row.pnl;
    }
    return PortfolioSummary(
      totalInvested: totalInvested,
      currentValue: currentValue,
      totalPnl: totalPnl,
      totalPnlPercent: Money.percentChange(totalPnl, totalInvested),
    );
  }

  /// Sorts [rows] by [field] and [direction] with deterministic symbol tiebreak.
  static List<HoldingValuation> sortRows(
    List<HoldingValuation> rows, {
    required HoldingsSortField field,
    required SortDirection direction,
  }) {
    final sorted = List<HoldingValuation>.from(rows);
    sorted.sort((a, b) {
      final int cmp;
      switch (field) {
        case HoldingsSortField.pnl:
          cmp = a.pnl.compareTo(b.pnl);
        case HoldingsSortField.symbol:
          cmp = a.symbol.compareTo(b.symbol);
        case HoldingsSortField.currentValue:
          cmp = a.currentValue.compareTo(b.currentValue);
      }
      if (cmp != 0) {
        return direction == SortDirection.ascending ? cmp : -cmp;
      }
      return a.symbol.compareTo(b.symbol);
    });
    return sorted;
  }
}
