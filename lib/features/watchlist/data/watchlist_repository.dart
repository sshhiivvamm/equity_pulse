import 'dart:convert';

import '../../../core/config.dart';
import '../../../data/persistence/kv_store.dart';
import '../domain/watchlist.dart';

/// Persistence contract for user-managed watchlists.
abstract interface class WatchlistRepository {
  List<Watchlist> loadWatchlists();
  Future<void> saveWatchlists(List<Watchlist> watchlists);
  String? loadActiveWatchlistId();
  Future<void> saveActiveWatchlistId(String? id);
}

/// JSON-backed [WatchlistRepository] using [KeyValueStore].
class KvWatchlistRepository implements WatchlistRepository {
  KvWatchlistRepository(this._store);

  static const String _watchlistsKey = 'ep_watchlists_v1';
  static const String _activeIdKey = 'ep_active_watchlist_id_v1';

  final KeyValueStore _store;

  static final List<Watchlist> defaultWatchlists = <Watchlist>[
    Watchlist(
      id: 'wl-default',
      name: 'Nifty Core',
      symbols: const <String>['RELIANCE', 'TCS', 'INFY', 'HDFCBANK'],
    ),
    Watchlist(
      id: 'wl-banks',
      name: 'Banking',
      symbols: const <String>['HDFCBANK', 'ICICIBANK', 'SBIN', 'AXISBANK'],
    ),
  ];

  @override
  List<Watchlist> loadWatchlists() {
    final raw = _store.getString(_watchlistsKey);
    if (raw == null) {
      // Seed defaults only on first launch (`null` means never written).
      return defaultWatchlists;
    }
    try {
      final decoded = jsonDecode(raw) as List<dynamic>;
      return decoded
          .map((item) {
            final wl = Watchlist.fromJson(item as Map<String, dynamic>);
            // Filter out any unknown symbols defensively.
            final validSymbols = wl.symbols
                .where(AppConfig.stockBySymbol.containsKey)
                .toSet()
                .toList(growable: false);
            return wl.copyWith(symbols: validSymbols);
          })
          .toList(growable: false);
    } catch (_) {
      return defaultWatchlists;
    }
  }

  @override
  Future<void> saveWatchlists(List<Watchlist> watchlists) {
    final encoded = jsonEncode(
      watchlists.map((w) => w.toJson()).toList(growable: false),
    );
    return _store.setString(_watchlistsKey, encoded);
  }

  @override
  String? loadActiveWatchlistId() => _store.getString(_activeIdKey);

  @override
  Future<void> saveActiveWatchlistId(String? id) {
    if (id == null) {
      return _store.remove(_activeIdKey);
    }
    return _store.setString(_activeIdKey, id);
  }
}
