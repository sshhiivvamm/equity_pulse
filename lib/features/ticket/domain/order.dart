import 'package:flutter/foundation.dart';

import '../../../core/money/money.dart';

enum OrderSide { buy, sell }

/// Immutable record of an executed market order.
@immutable
class OrderRecord {
  const OrderRecord({
    required this.id,
    required this.symbol,
    required this.side,
    required this.quantity,
    required this.executionPrice,
    required this.totalValue,
    required this.executedAt,
    required this.walletBalanceAfter,
  });

  final String id;
  final String symbol;
  final OrderSide side;
  final int quantity;
  final Money executionPrice;
  final Money totalValue;
  final DateTime executedAt;
  final Money walletBalanceAfter;

  Map<String, dynamic> toJson() => <String, dynamic>{
    'id': id,
    'symbol': symbol,
    'side': side.name,
    'quantity': quantity,
    'executionPricePaise': executionPrice.paise,
    'totalValuePaise': totalValue.paise,
    'executedAtIso': executedAt.toIso8601String(),
    'walletBalanceAfterPaise': walletBalanceAfter.paise,
  };

  factory OrderRecord.fromJson(Map<String, dynamic> json) {
    final sideName = json['side'] as String;
    return OrderRecord(
      id: json['id'] as String,
      symbol: json['symbol'] as String,
      side: sideName == OrderSide.sell.name ? OrderSide.sell : OrderSide.buy,
      quantity: json['quantity'] as int,
      executionPrice: Money.fromPaise(json['executionPricePaise'] as int),
      totalValue: Money.fromPaise(json['totalValuePaise'] as int),
      executedAt: DateTime.parse(json['executedAtIso'] as String),
      walletBalanceAfter: Money.fromPaise(
        json['walletBalanceAfterPaise'] as int,
      ),
    );
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is OrderRecord &&
            other.id == id &&
            other.symbol == symbol &&
            other.side == side &&
            other.quantity == quantity &&
            other.executionPrice == executionPrice &&
            other.totalValue == totalValue &&
            other.executedAt == executedAt &&
            other.walletBalanceAfter == walletBalanceAfter);
  }

  @override
  int get hashCode => Object.hash(
    id,
    symbol,
    side,
    quantity,
    executionPrice,
    totalValue,
    executedAt,
    walletBalanceAfter,
  );
}
