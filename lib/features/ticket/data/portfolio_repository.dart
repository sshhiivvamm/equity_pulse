import 'dart:convert';

import '../../../core/config.dart';
import '../../../core/money/money.dart';
import '../../../data/persistence/kv_store.dart';
import '../../holdings/domain/holding.dart';
import '../domain/order.dart';

/// Persistence contract for simulated wallet balance, holdings, and orders.
abstract interface class PortfolioRepository {
  Money loadWalletBalance();
  Future<void> saveWalletBalance(Money balance);

  Map<String, Holding> loadHoldings();
  Future<void> saveHoldings(Map<String, Holding> holdings);

  List<OrderRecord> loadOrders();
  Future<void> saveOrders(List<OrderRecord> orders);
}

/// JSON + integer-paise implementation backed by [KeyValueStore].
class KvPortfolioRepository implements PortfolioRepository {
  KvPortfolioRepository(this._store);

  static const String _walletKey = 'ep_wallet_balance_paise_v1';
  static const String _holdingsKey = 'ep_holdings_v1';
  static const String _ordersKey = 'ep_orders_v1';

  final KeyValueStore _store;

  @override
  Money loadWalletBalance() {
    final stored = _store.getInt(_walletKey);
    if (stored == null) {
      return AppConfig.defaultStartingBalance;
    }
    return Money.fromPaise(stored);
  }

  @override
  Future<void> saveWalletBalance(Money balance) {
    return _store.setInt(_walletKey, balance.paise);
  }

  @override
  Map<String, Holding> loadHoldings() {
    final raw = _store.getString(_holdingsKey);
    if (raw == null || raw.isEmpty) {
      return <String, Holding>{};
    }
    try {
      final decoded = jsonDecode(raw) as List<dynamic>;
      final map = <String, Holding>{};
      for (final item in decoded) {
        final holding = Holding.fromJson(item as Map<String, dynamic>);
        if (holding.quantity > 0) {
          map[holding.symbol] = holding;
        }
      }
      return map;
    } catch (_) {
      return <String, Holding>{};
    }
  }

  @override
  Future<void> saveHoldings(Map<String, Holding> holdings) {
    final encoded = jsonEncode(
      holdings.values.map((h) => h.toJson()).toList(growable: false),
    );
    return _store.setString(_holdingsKey, encoded);
  }

  @override
  List<OrderRecord> loadOrders() {
    final raw = _store.getString(_ordersKey);
    if (raw == null || raw.isEmpty) {
      return const <OrderRecord>[];
    }
    try {
      final decoded = jsonDecode(raw) as List<dynamic>;
      return decoded
          .map((item) => OrderRecord.fromJson(item as Map<String, dynamic>))
          .toList(growable: false);
    } catch (_) {
      return const <OrderRecord>[];
    }
  }

  @override
  Future<void> saveOrders(List<OrderRecord> orders) {
    final encoded = jsonEncode(
      orders.map((o) => o.toJson()).toList(growable: false),
    );
    return _store.setString(_ordersKey, encoded);
  }
}
