import 'package:flutter/foundation.dart';

/// Immutable monetary value stored as integer paise (1 INR = 100 paise)
/// to guarantee exact decimal arithmetic without IEEE-754 floating-point drift.
@immutable
class Money implements Comparable<Money> {
  const Money.fromPaise(this.paise);

  static const Money zero = Money.fromPaise(0);

  /// Integer paise value. Can be negative (e.g. negative P&L or change).
  final int paise;

  /// Parses a decimal rupee string (e.g. `"1234.56"` or `"-42.5"`) into exact
  /// integer paise without using floating-point arithmetic.
  factory Money.parse(String input) {
    final trimmed = input.trim();
    if (trimmed.isEmpty) {
      throw FormatException('Empty money string', input);
    }

    var sign = 1;
    var body = trimmed;
    if (body.startsWith('-')) {
      sign = -1;
      body = body.substring(1);
    } else if (body.startsWith('+')) {
      body = body.substring(1);
    }

    body = body.replaceAll(',', '').replaceAll('₹', '').trim();
    final parts = body.split('.');
    if (parts.length > 2 || body.isEmpty) {
      throw FormatException('Invalid money format', input);
    }

    final wholeStr = parts[0].isEmpty ? '0' : parts[0];
    final whole = int.parse(wholeStr);

    var fracPaise = 0;
    if (parts.length == 2) {
      final fracStr = parts[1];
      if (fracStr.length > 2) {
        final truncated = fracStr.substring(0, 2);
        final roundDigit = int.parse(fracStr[2]);
        fracPaise = int.parse(truncated) + (roundDigit >= 5 ? 1 : 0);
      } else {
        fracPaise = int.parse(fracStr.padRight(2, '0'));
      }
    }

    return Money.fromPaise(sign * (whole * 100 + fracPaise));
  }

  /// Creates [Money] from a numeric rupee amount, rounded to nearest paise.
  factory Money.fromRupees(num rupees) {
    return Money.fromPaise((rupees * 100).round());
  }

  bool get isPositive => paise > 0;
  bool get isNegative => paise < 0;
  bool get isZero => paise == 0;

  Money get abs => Money.fromPaise(paise.abs());

  Money operator +(Money other) => Money.fromPaise(paise + other.paise);

  Money operator -(Money other) => Money.fromPaise(paise - other.paise);

  Money operator -() => Money.fromPaise(-paise);

  Money operator *(int quantity) => Money.fromPaise(paise * quantity);

  bool operator <(Money other) => paise < other.paise;
  bool operator <=(Money other) => paise <= other.paise;
  bool operator >(Money other) => paise > other.paise;
  bool operator >=(Money other) => paise >= other.paise;

  @override
  int compareTo(Money other) => paise.compareTo(other.paise);

  /// Computes exact integer weighted average cost in paise using half-up
  /// rounding via [BigInt] so large quantities never overflow or drift.
  static Money weightedAverage({
    required Money existingTotalCost,
    required int existingQuantity,
    required Money additionPrice,
    required int additionQuantity,
  }) {
    final totalQty = existingQuantity + additionQuantity;
    if (totalQty <= 0) {
      return Money.zero;
    }
    final totalCostPaise =
        BigInt.from(existingTotalCost.paise) +
        (BigInt.from(additionPrice.paise) * BigInt.from(additionQuantity));
    return dividePaiseHalfUp(totalCostPaise, totalQty);
  }

  /// Divides [totalPaise] by [divisor] with exact half-up integer rounding.
  static Money dividePaiseHalfUp(BigInt totalPaise, int divisor) {
    if (divisor <= 0) {
      throw ArgumentError.value(divisor, 'divisor', 'Must be positive');
    }
    final isNeg = totalPaise.isNegative;
    final absNumerator = totalPaise.abs();
    final bigDivisor = BigInt.from(divisor);
    final quotient = (absNumerator + (bigDivisor ~/ BigInt.two)) ~/ bigDivisor;
    final signed = isNeg ? -quotient : quotient;
    return Money.fromPaise(signed.toInt());
  }

  /// Computes percentage `(numerator / denominator) * 100` safely.
  static double percentChange(Money numerator, Money denominator) {
    if (denominator.paise == 0) {
      return 0.0;
    }
    return (numerator.paise / denominator.paise) * 100.0;
  }

  /// Formats using Indian numbering grouping (e.g. `₹10,00,000.00`).
  String format({bool showPlus = false, bool showSymbol = true}) {
    final prefix = paise < 0 ? '-' : (showPlus && paise > 0 ? '+' : '');
    final symbol = showSymbol ? '₹' : '';
    final absPaise = paise.abs();
    final whole = absPaise ~/ 100;
    final frac = (absPaise % 100).toString().padLeft(2, '0');
    final groupedWhole = _formatIndianGrouping(whole);
    return '$prefix$symbol$groupedWhole.$frac';
  }

  static String _formatIndianGrouping(int value) {
    final raw = value.toString();
    if (raw.length <= 3) {
      return raw;
    }
    final lastThree = raw.substring(raw.length - 3);
    var remaining = raw.substring(0, raw.length - 3);
    final groups = <String>[];
    while (remaining.length > 2) {
      groups.add(remaining.substring(remaining.length - 2));
      remaining = remaining.substring(0, remaining.length - 2);
    }
    if (remaining.isNotEmpty) {
      groups.add(remaining);
    }
    final prefix = groups.reversed.join(',');
    return '$prefix,$lastThree';
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) || (other is Money && other.paise == paise);

  @override
  int get hashCode => paise.hashCode;

  @override
  String toString() => format();
}
