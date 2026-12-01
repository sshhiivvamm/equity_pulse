import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/persistence/kv_store.dart';
import '../data/watchlist_repository.dart';
import '../domain/watchlist.dart';

final watchlistRepositoryProvider = Provider<WatchlistRepository>((ref) {
  return KvWatchlistRepository(ref.watch(kvStoreProvider));
});

@immutable
class WatchlistsState {
  const WatchlistsState({required this.watchlists, required this.activeId});

  final List<Watchlist> watchlists;
  final String? activeId;

  Watchlist? get activeWatchlist {
    if (watchlists.isEmpty) return null;
    for (final wl in watchlists) {
      if (wl.id == activeId) return wl;
    }
    return watchlists.first;
  }

  WatchlistsState copyWith({
    List<Watchlist>? watchlists,
    String? activeId,
    bool clearActiveId = false,
  }) {
    return WatchlistsState(
      watchlists: watchlists ?? this.watchlists,
      activeId: clearActiveId ? null : (activeId ?? this.activeId),
    );
  }
}

/// Manages multiple watchlists (CRUD, symbol add/remove, drag reorder)
/// with immediate persistence across restarts.
class WatchlistsNotifier extends Notifier<WatchlistsState> {
  int _idSeq = 0;

  @override
  WatchlistsState build() {
    final repo = ref.watch(watchlistRepositoryProvider);
    final lists = List<Watchlist>.unmodifiable(repo.loadWatchlists());
    final savedActive = repo.loadActiveWatchlistId();
    final activeId = lists.any((w) => w.id == savedActive)
        ? savedActive
        : (lists.isNotEmpty ? lists.first.id : null);
    return WatchlistsState(watchlists: lists, activeId: activeId);
  }

  Future<void> selectWatchlist(String id) async {
    if (state.activeId == id) return;
    state = state.copyWith(activeId: id);
    await ref.read(watchlistRepositoryProvider).saveActiveWatchlistId(id);
  }

  Future<void> createWatchlist(String name) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return;

    _idSeq += 1;
    final id = 'wl-${DateTime.now().microsecondsSinceEpoch}-$_idSeq';
    final created = Watchlist(id: id, name: trimmed, symbols: const <String>[]);
    final nextLists = List<Watchlist>.unmodifiable(<Watchlist>[
      ...state.watchlists,
      created,
    ]);
    await _persist(nextLists, activeId: created.id);
  }

  Future<void> renameWatchlist(String id, String newName) async {
    final trimmed = newName.trim();
    if (trimmed.isEmpty) return;

    final nextLists = state.watchlists
        .map((w) => w.id == id ? w.copyWith(name: trimmed) : w)
        .toList(growable: false);
    await _persist(List<Watchlist>.unmodifiable(nextLists));
  }

  Future<void> deleteWatchlist(String id) async {
    final nextLists = state.watchlists
        .where((w) => w.id != id)
        .toList(growable: false);
    String? nextActive = state.activeId;
    if (nextActive == id || !nextLists.any((w) => w.id == nextActive)) {
      nextActive = nextLists.isNotEmpty ? nextLists.first.id : null;
    }
    await _persist(
      List<Watchlist>.unmodifiable(nextLists),
      activeId: nextActive,
      clearActiveId: nextActive == null,
    );
  }

  Future<void> addSymbol(String watchlistId, String symbol) async {
    final nextLists = state.watchlists
        .map((w) {
          if (w.id != watchlistId || w.symbols.contains(symbol)) {
            return w;
          }
          return w.copyWith(symbols: <String>[...w.symbols, symbol]);
        })
        .toList(growable: false);
    await _persist(List<Watchlist>.unmodifiable(nextLists));
  }

  Future<void> removeSymbol(String watchlistId, String symbol) async {
    final nextLists = state.watchlists
        .map((w) {
          if (w.id != watchlistId) return w;
          return w.copyWith(
            symbols: w.symbols
                .where((s) => s != symbol)
                .toList(growable: false),
          );
        })
        .toList(growable: false);
    await _persist(List<Watchlist>.unmodifiable(nextLists));
  }

  Future<void> reorderSymbols(
    String watchlistId,
    int oldIndex,
    int newIndex,
  ) async {
    final nextLists = state.watchlists
        .map((w) {
          if (w.id != watchlistId) return w;
          final updated = List<String>.from(w.symbols);
          if (oldIndex < 0 || oldIndex >= updated.length) {
            return w;
          }
          final moved = updated.removeAt(oldIndex);
          final targetIndex = newIndex.clamp(0, updated.length);
          updated.insert(targetIndex, moved);
          return w.copyWith(symbols: updated);
        })
        .toList(growable: false);
    await _persist(List<Watchlist>.unmodifiable(nextLists));
  }

  Future<void> resetToDefaults() async {
    final defaults = List<Watchlist>.unmodifiable(
      KvWatchlistRepository.defaultWatchlists,
    );
    await _persist(
      defaults,
      activeId: defaults.isNotEmpty ? defaults.first.id : null,
      clearActiveId: defaults.isEmpty,
    );
  }

  Future<void> _persist(
    List<Watchlist> nextLists, {
    String? activeId,
    bool clearActiveId = false,
  }) async {
    state = state.copyWith(
      watchlists: nextLists,
      activeId: activeId,
      clearActiveId: clearActiveId,
    );
    final repo = ref.read(watchlistRepositoryProvider);
    await repo.saveWatchlists(nextLists);
    await repo.saveActiveWatchlistId(state.activeId);
  }
}

final watchlistsProvider =
    NotifierProvider<WatchlistsNotifier, WatchlistsState>(
      WatchlistsNotifier.new,
    );
