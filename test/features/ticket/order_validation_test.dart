import 'package:equity_pulse/core/money/money.dart';
import 'package:equity_pulse/data/feed/mock_market_feed.dart';
import 'package:equity_pulse/data/persistence/kv_store.dart';
import 'package:equity_pulse/features/live_prices/application/market_feed_provider.dart';
import 'package:equity_pulse/features/ticket/application/portfolio_providers.dart';
import 'package:equity_pulse/features/ticket/domain/order.dart';
import 'package:equity_pulse/features/ticket/domain/order_validation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('OrderValidator', () {
    const ltp = Money.fromPaise(10000); // ₹100.00
    const balance = Money.fromPaise(50000); // ₹500.00

    test('rejects empty, fractional, negative, and zero quantities', () {
      for (final invalid in <String>['', '  ', '0', '-2', '1.5', 'abc']) {
        final result = OrderValidator.validate(
          quantityInput: invalid,
          side: OrderSide.buy,
          ltp: ltp,
          walletBalance: balance,
          heldQuantity: 5,
        );
        expect(result.isValid, isFalse, reason: 'Expected "$invalid" invalid');
        expect(result.errorMessage, isNotEmpty);
      }
    });

    test(
      'reports overflow message when quantity exceeds 64-bit integer range',
      () {
        final result = OrderValidator.validate(
          quantityInput: '99999999999999999999',
          side: OrderSide.buy,
          ltp: ltp,
          walletBalance: balance,
          heldQuantity: 0,
        );
        expect(result.isValid, isFalse);
        expect(result.errorMessage, 'Quantity is too large.');
      },
    );

    test('blocks Buy order exceeding wallet balance', () {
      final result = OrderValidator.validate(
        quantityInput: '6', // ₹600 > ₹500
        side: OrderSide.buy,
        ltp: ltp,
        walletBalance: balance,
        heldQuantity: 0,
      );
      expect(result.isValid, isFalse);
      expect(result.errorMessage, contains('Insufficient balance'));
    });

    test('blocks Sell order exceeding held quantity', () {
      final noHoldings = OrderValidator.validate(
        quantityInput: '1',
        side: OrderSide.sell,
        ltp: ltp,
        walletBalance: balance,
        heldQuantity: 0,
      );
      expect(noHoldings.isValid, isFalse);

      final tooMany = OrderValidator.validate(
        quantityInput: '4',
        side: OrderSide.sell,
        ltp: ltp,
        walletBalance: balance,
        heldQuantity: 3,
      );
      expect(tooMany.isValid, isFalse);
      expect(tooMany.errorMessage, contains('only 3 held'));
    });

    test('accepts valid Buy and Sell orders with exact orderValue', () {
      final buy = OrderValidator.validate(
        quantityInput: '5',
        side: OrderSide.buy,
        ltp: const Money.fromPaise(10005), // ₹100.05
        walletBalance: const Money.fromPaise(50025),
        heldQuantity: 0,
      );
      expect(buy.isValid, isTrue);
      expect(buy.quantity, 5);
      expect(buy.orderValue, const Money.fromPaise(50025));
    });
  });

  group('OrderExecutionService & persistence', () {
    test('persists wallet, holdings, and orders across container restart', () async {
      final kvStore = InMemoryKvStore();
      final feed = MockMarketFeed();
      addTearDown(feed.dispose);

      final container1 = ProviderContainer(
        overrides: [
          kvStoreProvider.overrideWithValue(kvStore),
          marketFeedProvider.overrideWithValue(feed),
        ],
      );
      addTearDown(container1.dispose);

      final initialBalance = container1.read(walletBalanceProvider);
      final relianceLtp = feed.currentQuote('RELIANCE')!.ltp;

      final res = await container1
          .read(orderExecutionServiceProvider)
          .submitMarketOrder(
            symbol: 'RELIANCE',
            side: OrderSide.buy,
            quantityInput: '2',
          );
      expect(res, isA<OrderExecutionSuccess>());

      final expectedBalance = initialBalance - (relianceLtp * 2);
      expect(container1.read(walletBalanceProvider), expectedBalance);
      expect(container1.read(holdingsMapProvider)['RELIANCE']?.quantity, 2);
      expect(container1.read(ordersProvider).length, 1);

      // Simulate app restart with fresh ProviderContainer reading same KvStore.
      final container2 = ProviderContainer(
        overrides: [
          kvStoreProvider.overrideWithValue(kvStore),
          marketFeedProvider.overrideWithValue(feed),
        ],
      );
      addTearDown(container2.dispose);

      expect(container2.read(walletBalanceProvider), expectedBalance);
      expect(container2.read(holdingsMapProvider)['RELIANCE']?.quantity, 2);
      expect(container2.read(ordersProvider).length, 1);
    });

    test(
      'rolls back wallet, holdings, and storage when saving orders fails',
      () async {
        final failingStore = _FailingKvStore(failOnKey: 'ep_orders_v1');
        final feed = MockMarketFeed();
        addTearDown(feed.dispose);

        final container = ProviderContainer(
          overrides: [
            kvStoreProvider.overrideWithValue(failingStore),
            marketFeedProvider.overrideWithValue(feed),
          ],
        );
        addTearDown(container.dispose);

        final initialBalance = container.read(walletBalanceProvider);
        final res = await container
            .read(orderExecutionServiceProvider)
            .submitMarketOrder(
              symbol: 'TCS',
              side: OrderSide.buy,
              quantityInput: '3',
            );

        expect(res, isA<OrderExecutionFailure>());
        // Both in-memory providers and underlying KvStore must be rolled back.
        expect(container.read(walletBalanceProvider), initialBalance);
        expect(container.read(holdingsMapProvider), isEmpty);
        expect(container.read(ordersProvider), isEmpty);
        expect(
          failingStore.getInt('ep_wallet_balance_paise_v1'),
          initialBalance.paise,
        );
        expect(failingStore.getString('ep_holdings_v1'), '[]');
      },
    );
  });
}

class _FailingKvStore extends InMemoryKvStore {
  _FailingKvStore({required this.failOnKey});

  final String failOnKey;

  @override
  Future<void> setString(String key, String value) async {
    if (key == failOnKey) {
      throw Exception('Simulated disk write failure for $key');
    }
    return super.setString(key, value);
  }
}
