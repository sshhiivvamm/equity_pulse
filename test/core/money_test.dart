import 'package:equity_pulse/core/money/money.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Money', () {
    test('stores exact integer paise without floating point drift', () {
      final a = Money.parse('0.10');
      final b = Money.parse('0.20');
      expect(a + b, const Money.fromPaise(30));
      expect((a + b).format(), '₹0.30');

      final price = Money.parse('2945.55');
      expect((price * 3).paise, 883665);
      expect((price * 3).format(), '₹8,836.65');
    });

    test('parses negative, comma-separated, and multi-decimal inputs', () {
      expect(Money.parse('-1,234.50'), const Money.fromPaise(-123450));
      expect(Money.parse('₹100.005'), const Money.fromPaise(10001));
      expect(Money.parse('₹100.004'), const Money.fromPaise(10000));
    });

    test('formats Indian numbering grouping accurately', () {
      expect(const Money.fromPaise(100000000).format(), '₹10,00,000.00');
      expect(const Money.fromPaise(123456789).format(), '₹12,34,567.89');
      expect(const Money.fromPaise(-4525).format(showPlus: true), '-₹45.25');
      expect(const Money.fromPaise(4525).format(showPlus: true), '+₹45.25');
    });

    test('weighted average cost uses exact BigInt half-up rounding', () {
      final avg = Money.weightedAverage(
        existingTotalCost: const Money.fromPaise(30003), // 3 @ ₹100.01
        existingQuantity: 3,
        additionPrice: const Money.fromPaise(10002), // 1 @ ₹100.02
        additionQuantity: 1,
      );
      // 40005 / 4 = 10001.25 -> rounds half-up to 10001 paise
      expect(avg, const Money.fromPaise(10001));

      final halfUp = Money.weightedAverage(
        existingTotalCost: const Money.fromPaise(10001),
        existingQuantity: 1,
        additionPrice: const Money.fromPaise(10002),
        additionQuantity: 1,
      );
      // 20003 / 2 = 10001.5 -> rounds half-up to 10002 paise
      expect(halfUp, const Money.fromPaise(10002));
    });
  });
}
