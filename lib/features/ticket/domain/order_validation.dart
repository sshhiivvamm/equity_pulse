import '../../../core/money/money.dart';
import 'order.dart';

/// Result of validating a Buy/Sell order form input.
class OrderValidationResult {
  const OrderValidationResult._({
    required this.isValid,
    this.quantity,
    this.orderValue = Money.zero,
    this.errorMessage,
  });

  const OrderValidationResult.valid({
    required int quantity,
    required Money orderValue,
  }) : this._(isValid: true, quantity: quantity, orderValue: orderValue);

  const OrderValidationResult.invalid({
    required String errorMessage,
    int? quantity,
    Money orderValue = Money.zero,
  }) : this._(
         isValid: false,
         quantity: quantity,
         orderValue: orderValue,
         errorMessage: errorMessage,
       );

  final bool isValid;
  final int? quantity;
  final Money orderValue;
  final String? errorMessage;
}

/// Pure validation logic for simulated market orders.
abstract final class OrderValidator {
  static final RegExp _wholeDigitsPattern = RegExp(r'^\d+$');

  /// Validates [quantityInput] against [side], live [ltp], [walletBalance],
  /// and [heldQuantity].
  static OrderValidationResult validate({
    required String quantityInput,
    required OrderSide side,
    required Money ltp,
    required Money walletBalance,
    required int heldQuantity,
  }) {
    final trimmed = quantityInput.trim();
    if (trimmed.isEmpty) {
      return const OrderValidationResult.invalid(
        errorMessage: 'Enter a quantity to place an order.',
      );
    }

    if (trimmed.startsWith('-') || !_wholeDigitsPattern.hasMatch(trimmed)) {
      return const OrderValidationResult.invalid(
        errorMessage: 'Quantity must be a positive whole number.',
      );
    }

    final qty = int.tryParse(trimmed);
    if (qty == null) {
      return const OrderValidationResult.invalid(
        errorMessage: 'Quantity is too large.',
      );
    }
    if (qty <= 0) {
      return const OrderValidationResult.invalid(
        errorMessage: 'Quantity must be at least 1.',
      );
    }

    if (ltp <= Money.zero) {
      return OrderValidationResult.invalid(
        quantity: qty,
        errorMessage: 'Live quote unavailable for this stock.',
      );
    }

    // Guard against 64-bit integer overflow for absurdly large quantity strings.
    final bigValue = BigInt.from(ltp.paise) * BigInt.from(qty);
    if (bigValue > BigInt.from(0x7fffffffffffffff)) {
      return const OrderValidationResult.invalid(
        errorMessage: 'Order value exceeds maximum limit.',
      );
    }

    final orderValue = ltp * qty;

    switch (side) {
      case OrderSide.buy:
        if (orderValue > walletBalance) {
          return OrderValidationResult.invalid(
            quantity: qty,
            orderValue: orderValue,
            errorMessage:
                'Insufficient balance: need ${orderValue.format()}, '
                'available ${walletBalance.format()}.',
          );
        }
      case OrderSide.sell:
        if (heldQuantity <= 0) {
          return OrderValidationResult.invalid(
            quantity: qty,
            orderValue: orderValue,
            errorMessage: 'You do not hold any shares to sell.',
          );
        }
        if (qty > heldQuantity) {
          return OrderValidationResult.invalid(
            quantity: qty,
            orderValue: orderValue,
            errorMessage:
                'Insufficient holdings: trying to sell $qty, '
                'only $heldQuantity held.',
          );
        }
    }

    return OrderValidationResult.valid(quantity: qty, orderValue: orderValue);
  }
}
