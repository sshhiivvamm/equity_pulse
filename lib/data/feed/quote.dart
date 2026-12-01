import 'package:flutter/foundation.dart';

import '../../core/money/money.dart';

/// Direction of the most recent price tick relative to the prior LTP.
enum TickDirection { up, down, unchanged }

/// Immutable market quote snapshot for a single stock symbol.
@immutable
class Quote {
  const Quote({
    required this.symbol,
    required this.ltp,
    required this.previousClose,
    required this.previousLtp,
    required this.sequence,
    required this.updatedAt,
  });

  final String symbol;
  final Money ltp;
  final Money previousClose;
  final Money previousLtp;
  final int sequence;
  final DateTime updatedAt;

  /// Net rupee change from session reference price (`previousClose`).
  Money get change => ltp - previousClose;

  /// Percentage change from session reference price.
  double get changePercent => Money.percentChange(change, previousClose);

  /// Direction of the latest tick relative to the immediately preceding LTP.
  TickDirection get direction {
    if (ltp > previousLtp) {
      return TickDirection.up;
    }
    if (ltp < previousLtp) {
      return TickDirection.down;
    }
    return TickDirection.unchanged;
  }

  Quote copyWith({
    Money? ltp,
    Money? previousClose,
    Money? previousLtp,
    int? sequence,
    DateTime? updatedAt,
  }) {
    return Quote(
      symbol: symbol,
      ltp: ltp ?? this.ltp,
      previousClose: previousClose ?? this.previousClose,
      previousLtp: previousLtp ?? this.previousLtp,
      sequence: sequence ?? this.sequence,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is Quote &&
            other.symbol == symbol &&
            other.ltp == ltp &&
            other.previousClose == previousClose &&
            other.previousLtp == previousLtp &&
            other.sequence == sequence &&
            other.updatedAt == updatedAt);
  }

  @override
  int get hashCode =>
      Object.hash(symbol, ltp, previousClose, previousLtp, sequence, updatedAt);
}
