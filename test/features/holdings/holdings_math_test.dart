import 'package:equity_pulse/core/money/money.dart';
import 'package:equity_pulse/data/feed/quote.dart';
import 'package:equity_pulse/features/holdings/domain/holding.dart';
import 'package:equity_pulse/features/holdings/domain/holdings_math.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Quote quote(String symbol, int paise) => Quote(
    symbol: symbol,
    ltp: Money.fromPaise(paise),
    previousClose: Money.fromPaise(paise),
    previousLtp: Money.fromPaise(paise),
    sequence: 1,
    updatedAt: DateTime(2026),
  );

  group('HoldingsMath', () {
    test('updates weighted average cost on multiple buys without drift', () {
      final first = HoldingsMath.applyBuy(
        symbol: 'TCS',
        buyQuantity: 3,
        executionPrice: const Money.fromPaise(400010), // ₹4000.10
      );
      final second = HoldingsMath.applyBuy(
        existing: first,
        symbol: 'TCS',
        buyQuantity: 2,
        executionPrice: const Money.fromPaise(400505), // ₹4005.05
      );

      expect(second.quantity, 5);
      // 3 * 400010 + 2 * 400505 = 1200030 + 801010 = 2001040 paise
      expect(second.totalCost, const Money.fromPaise(2001040));
      // 2001040 / 5 = 400208 paise (₹4002.08)
      expect(second.averageCost, const Money.fromPaise(400208));
    });

    test(
      'partial sell preserves average cost and full sell removes holding',
      () {
        const holding = Holding(
          symbol: 'INFY',
          quantity: 4,
          totalCost: Money.fromPaise(400000),
        );

        final afterPartial = HoldingsMath.applySell(
          existing: holding,
          sellQuantity: 1,
        );
        expect(afterPartial, isNotNull);
        expect(afterPartial!.quantity, 3);
        expect(afterPartial.averageCost, const Money.fromPaise(100000));

        final afterFull = HoldingsMath.applySell(
          existing: afterPartial,
          sellQuantity: 3,
        );
        expect(afterFull, isNull);
      },
    );

    test('aggregate summary always equals exact sum of row valuations', () {
      final rows = <HoldingValuation>[
        HoldingsMath.evaluate(
          holding: const Holding(
            symbol: 'RELIANCE',
            quantity: 3,
            totalCost: Money.fromPaise(880000),
          ),
          quote: quote('RELIANCE', 300000),
        ),
        HoldingsMath.evaluate(
          holding: const Holding(
            symbol: 'SBIN',
            quantity: 5,
            totalCost: Money.fromPaise(420000),
          ),
          quote: quote('SBIN', 80000),
        ),
      ];

      final summary = HoldingsMath.summarize(rows);
      expect(summary.totalInvested, rows[0].invested + rows[1].invested);
      expect(summary.currentValue, rows[0].currentValue + rows[1].currentValue);
      expect(summary.totalPnl, rows[0].pnl + rows[1].pnl);
    });

    test('sorts dynamically by P&L descending by default', () {
      final losing = HoldingsMath.evaluate(
        holding: const Holding(
          symbol: 'ITC',
          quantity: 10,
          totalCost: Money.fromPaise(500000),
        ),
        quote: quote('ITC', 48000), // -20,000 paise
      );
      final gaining = HoldingsMath.evaluate(
        holding: const Holding(
          symbol: 'LT',
          quantity: 2,
          totalCost: Money.fromPaise(700000),
        ),
        quote: quote('LT', 360000), // +20,000 paise
      );

      final sorted = HoldingsMath.sortRows(
        <HoldingValuation>[losing, gaining],
        field: HoldingsSortField.pnl,
        direction: SortDirection.descending,
      );
      expect(sorted.map((r) => r.symbol).toList(), <String>['LT', 'ITC']);
    });
  });
}
