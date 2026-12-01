import 'package:flutter/foundation.dart';

import '../../../core/money/money.dart';

/// Persisted portfolio holding for a single equity symbol.
///
/// Stores [totalCost] in exact integer paise alongside [quantity] so repeated
/// buys never introduce average-cost rounding drift against wallet debits.
@immutable
class Holding {
  const Holding({
    required this.symbol,
    required this.quantity,
    required this.totalCost,
  });

  final String symbol;
  final int quantity;
  final Money totalCost;

  /// Rounded per-share weighted average cost in paise.
  Money get averageCost => quantity <= 0
      ? Money.zero
      : Money.dividePaiseHalfUp(BigInt.from(totalCost.paise), quantity);

  Map<String, dynamic> toJson() => <String, dynamic>{
    'symbol': symbol,
    'quantity': quantity,
    'totalCostPaise': totalCost.paise,
  };

  factory Holding.fromJson(Map<String, dynamic> json) {
    return Holding(
      symbol: json['symbol'] as String,
      quantity: json['quantity'] as int,
      totalCost: Money.fromPaise(json['totalCostPaise'] as int),
    );
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is Holding &&
            other.symbol == symbol &&
            other.quantity == quantity &&
            other.totalCost == totalCost);
  }

  @override
  int get hashCode => Object.hash(symbol, quantity, totalCost);
}

/// Live mark-to-market snapshot of a single holding row.
@immutable
class HoldingValuation {
  const HoldingValuation({
    required this.holding,
    required this.ltp,
    required this.invested,
    required this.currentValue,
    required this.pnl,
    required this.pnlPercent,
  });

  final Holding holding;
  final Money ltp;
  final Money invested;
  final Money currentValue;
  final Money pnl;
  final double pnlPercent;

  String get symbol => holding.symbol;
  int get quantity => holding.quantity;
  Money get averageCost => holding.averageCost;
}

/// Aggregate portfolio totals derived directly from [HoldingValuation] rows
/// so the header summary always equals the exact sum of its rows.
@immutable
class PortfolioSummary {
  const PortfolioSummary({
    required this.totalInvested,
    required this.currentValue,
    required this.totalPnl,
    required this.totalPnlPercent,
  });

  static const PortfolioSummary empty = PortfolioSummary(
    totalInvested: Money.zero,
    currentValue: Money.zero,
    totalPnl: Money.zero,
    totalPnlPercent: 0.0,
  );

  final Money totalInvested;
  final Money currentValue;
  final Money totalPnl;
  final double totalPnlPercent;
}
