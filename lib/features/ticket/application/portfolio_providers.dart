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

  void setBalanceState(Money newBalance) {
    state = newBalance;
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

  void setHoldingsState(Map<String, Holding> next) {
    state = Map<String, Holding>.unmodifiable(next);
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

  void setOrdersState(List<OrderRecord> next) {
    state = List<OrderRecord>.unmodifiable(next);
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
  bool _isInFlight = false;

  Future<OrderExecutionResult> submitMarketOrder({
    required String symbol,
    required OrderSide side,
    required String quantityInput,
  }) async {
    if (_isInFlight) {
      return const OrderExecutionFailure(
        'Order submission already in progress.',
      );
    }
    _isInFlight = true;
    try {
      final feed = _ref.read(marketFeedProvider);
      final quote = feed.currentQuote(symbol);
      if (quote == null) {
        return OrderExecutionFailure('Unknown stock symbol: $symbol');
      }

      final prevBalance = _ref.read(walletBalanceProvider);
      final prevHoldings = _ref.read(holdingsMapProvider);
      final prevOrders = _ref.read(ordersProvider);
      final existingHolding = prevHoldings[symbol];
      final heldQty = existingHolding?.quantity ?? 0;

      final validation = OrderValidator.validate(
        quantityInput: quantityInput,
        side: side,
        ltp: quote.ltp,
        walletBalance: prevBalance,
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

      final nextHoldings = Map<String, Holding>.from(prevHoldings);
      final Money nextBalance;

      switch (side) {
        case OrderSide.buy:
          nextBalance = prevBalance - totalValue;
          nextHoldings[symbol] = HoldingsMath.applyBuy(
            existing: existingHolding,
            symbol: symbol,
            buyQuantity: qty,
            executionPrice: executionPrice,
          );
        case OrderSide.sell:
          nextBalance = prevBalance + totalValue;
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

      final immutableHoldings = Map<String, Holding>.unmodifiable(nextHoldings);
      final nextOrders = List<OrderRecord>.unmodifiable(<OrderRecord>[
        order,
        ...prevOrders,
      ]);

      final repo = _ref.read(portfolioRepositoryProvider);
      try {
        await repo.saveWalletBalance(nextBalance);
        await repo.saveHoldings(immutableHoldings);
        await repo.saveOrders(nextOrders);
      } catch (_) {
        await _rollbackRepository(
          repo: repo,
          prevBalance: prevBalance,
          prevHoldings: prevHoldings,
          prevOrders: prevOrders,
        );
        return const OrderExecutionFailure(
          'Failed to save order. No changes were applied.',
        );
      }

      _ref.read(walletBalanceProvider.notifier).setBalanceState(nextBalance);
      _ref
          .read(holdingsMapProvider.notifier)
          .setHoldingsState(immutableHoldings);
      _ref.read(ordersProvider.notifier).setOrdersState(nextOrders);

      return OrderExecutionSuccess(order);
    } finally {
      _isInFlight = false;
    }
  }

  Future<void> _rollbackRepository({
    required PortfolioRepository repo,
    required Money prevBalance,
    required Map<String, Holding> prevHoldings,
    required List<OrderRecord> prevOrders,
  }) async {
    try {
      await repo.saveWalletBalance(prevBalance);
    } catch (_) {}
    try {
      await repo.saveHoldings(prevHoldings);
    } catch (_) {}
    try {
      await repo.saveOrders(prevOrders);
    } catch (_) {}
  }
}

final orderExecutionServiceProvider = Provider<OrderExecutionService>((ref) {
  return OrderExecutionService(ref);
});
