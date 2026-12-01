import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/money/money.dart';
import '../../../data/persistence/kv_store.dart';
import '../../holdings/domain/holding.dart';
import '../../holdings/domain/holdings_math.dart';
import '../../live_prices/application/market_feed_provider.dart';
import '../data/portfolio_repository.dart';
import '../domain/order.dart';
import '../domain/order_validation.dart';

final portfolioRepositoryProvider = Provider<PortfolioRepository>((ref) {
  return KvPortfolioRepository(ref.watch(kvStoreProvider));
});

class WalletNotifier extends Notifier<Money> {
  @override
  Money build() {
    return ref.watch(portfolioRepositoryProvider).loadWalletBalance();
  }

  Future<void> updateBalance(Money newBalance) async {
    state = newBalance;
    await ref.read(portfolioRepositoryProvider).saveWalletBalance(newBalance);
  }
}

final walletBalanceProvider = NotifierProvider<WalletNotifier, Money>(
  WalletNotifier.new,
);

class HoldingsNotifier extends Notifier<Map<String, Holding>> {
  @override
  Map<String, Holding> build() {
    return Map<String, Holding>.unmodifiable(
      ref.watch(portfolioRepositoryProvider).loadHoldings(),
    );
  }

  Future<void> setHoldings(Map<String, Holding> next) async {
    final immutable = Map<String, Holding>.unmodifiable(next);
    state = immutable;
    await ref.read(portfolioRepositoryProvider).saveHoldings(immutable);
  }
}

final holdingsMapProvider =
    NotifierProvider<HoldingsNotifier, Map<String, Holding>>(
      HoldingsNotifier.new,
    );

class OrdersNotifier extends Notifier<List<OrderRecord>> {
  @override
  List<OrderRecord> build() {
    return List<OrderRecord>.unmodifiable(
      ref.watch(portfolioRepositoryProvider).loadOrders(),
    );
  }

  Future<void> recordOrder(OrderRecord order) async {
    final next = List<OrderRecord>.unmodifiable(<OrderRecord>[order, ...state]);
    state = next;
    await ref.read(portfolioRepositoryProvider).saveOrders(next);
  }
}

final ordersProvider = NotifierProvider<OrdersNotifier, List<OrderRecord>>(
  OrdersNotifier.new,
);

sealed class OrderExecutionResult {
  const OrderExecutionResult();
}

final class OrderExecutionSuccess extends OrderExecutionResult {
  const OrderExecutionSuccess(this.order);
  final OrderRecord order;
}

final class OrderExecutionFailure extends OrderExecutionResult {
  const OrderExecutionFailure(this.message);
  final String message;
}

/// Coordinates atomic simulated market order execution at live LTP.
class OrderExecutionService {
  OrderExecutionService(this._ref);

  final Ref _ref;
  int _idCounter = 0;

  Future<OrderExecutionResult> submitMarketOrder({
    required String symbol,
    required OrderSide side,
    required String quantityInput,
  }) async {
    final feed = _ref.read(marketFeedProvider);
    final quote = feed.currentQuote(symbol);
    if (quote == null) {
      return OrderExecutionFailure('Unknown stock symbol: $symbol');
    }

    final balance = _ref.read(walletBalanceProvider);
    final holdings = _ref.read(holdingsMapProvider);
    final existingHolding = holdings[symbol];
    final heldQty = existingHolding?.quantity ?? 0;

    final validation = OrderValidator.validate(
      quantityInput: quantityInput,
      side: side,
      ltp: quote.ltp,
      walletBalance: balance,
      heldQuantity: heldQty,
    );

    if (!validation.isValid || validation.quantity == null) {
      return OrderExecutionFailure(
        validation.errorMessage ?? 'Invalid order parameters.',
      );
    }

    final qty = validation.quantity!;
    final executionPrice = quote.ltp;
    final totalValue = executionPrice * qty;

    final nextHoldings = Map<String, Holding>.from(holdings);
    final Money nextBalance;

    switch (side) {
      case OrderSide.buy:
        nextBalance = balance - totalValue;
        nextHoldings[symbol] = HoldingsMath.applyBuy(
          existing: existingHolding,
          symbol: symbol,
          buyQuantity: qty,
          executionPrice: executionPrice,
        );
      case OrderSide.sell:
        nextBalance = balance + totalValue;
        final updated = HoldingsMath.applySell(
          existing: existingHolding!,
          sellQuantity: qty,
        );
        if (updated == null) {
          nextHoldings.remove(symbol);
        } else {
          nextHoldings[symbol] = updated;
        }
    }

    final now = DateTime.now();
    _idCounter += 1;
    final order = OrderRecord(
      id: 'ORD-${now.microsecondsSinceEpoch}-$_idCounter',
      symbol: symbol,
      side: side,
      quantity: qty,
      executionPrice: executionPrice,
      totalValue: totalValue,
      executedAt: now,
      walletBalanceAfter: nextBalance,
    );

    await Future.wait(<Future<void>>[
      _ref.read(walletBalanceProvider.notifier).updateBalance(nextBalance),
      _ref.read(holdingsMapProvider.notifier).setHoldings(nextHoldings),
      _ref.read(ordersProvider.notifier).recordOrder(order),
    ]);

    return OrderExecutionSuccess(order);
  }
}

final orderExecutionServiceProvider = Provider<OrderExecutionService>((ref) {
  return OrderExecutionService(ref);
});
