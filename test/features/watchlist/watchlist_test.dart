import 'package:equity_pulse/data/persistence/kv_store.dart';
import 'package:equity_pulse/features/watchlist/application/watchlist_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('WatchlistsNotifier CRUD & persistence', () {
    test('creates, renames, adds, reorders, removes, and persists across restart', () async {
      final kvStore = InMemoryKvStore();

      final c1 = ProviderContainer(
        overrides: [kvStoreProvider.overrideWithValue(kvStore)],
      );
      addTearDown(c1.dispose);

      final initial = c1.read(watchlistsProvider);
      expect(initial.watchlists.length, 2);

      final notifier = c1.read(watchlistsProvider.notifier);
      await notifier.createWatchlist('Momentum');
      final createdId = c1.read(watchlistsProvider).activeId!;
      expect(c1.read(watchlistsProvider).activeWatchlist?.name, 'Momentum');

      await notifier.renameWatchlist(createdId, 'Tech Picks');
      await notifier.addSymbol(createdId, 'TCS');
      await notifier.addSymbol(createdId, 'INFY');
      await notifier.addSymbol(createdId, 'LT');
      expect(c1.read(watchlistsProvider).activeWatchlist?.symbols, <String>[
        'TCS',
        'INFY',
        'LT',
      ]);

      // Reorder: move index 2 ('LT') to index 0 (onReorderItem adjusted index).
      await notifier.reorderSymbols(createdId, 2, 0);
      expect(c1.read(watchlistsProvider).activeWatchlist?.symbols, <String>[
        'LT',
        'TCS',
        'INFY',
      ]);

      // Remove 'TCS'
      await notifier.removeSymbol(createdId, 'TCS');
      expect(c1.read(watchlistsProvider).activeWatchlist?.symbols, <String>[
        'LT',
        'INFY',
      ]);

      // Simulate restart with fresh ProviderContainer reading same KvStore.
      final c2 = ProviderContainer(
        overrides: [kvStoreProvider.overrideWithValue(kvStore)],
      );
      addTearDown(c2.dispose);

      final restored = c2.read(watchlistsProvider);
      expect(restored.activeWatchlist?.name, 'Tech Picks');
      expect(restored.activeWatchlist?.symbols, <String>['LT', 'INFY']);

      await c2.read(watchlistsProvider.notifier).deleteWatchlist(createdId);
      expect(c2.read(watchlistsProvider).watchlists.length, 2);
    });
  });
}
