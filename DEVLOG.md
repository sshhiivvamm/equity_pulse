# Development Log

## Day 1 — Foundation & Real-Time Feed
- Bootstrapped `equity_pulse` on Flutter stable (`3.47.4` / Dart `3.13.3`) with `flutter_riverpod`, `go_router`, `shared_preferences`, and `mocktail`.
- Configured strict analyzer rules (`strict-casts`, `strict-raw-types`, `prefer_const_constructors`, `prefer_final_locals`, `avoid_print`, `always_declare_return_types`) and `lefthook.yml`.
- Built exact integer-paise `Money` value type with Indian rupee formatting and `BigInt` half-up weighted average helpers.
- Built `Quote` model, `MarketFeed` interface, and `MockMarketFeed` with random-walk 5-paise ticks and 16 ms frame-aligned coalescing.
- Built `FlashingPrice` directional flash widget and `LivePricesScreen` with surgical per-symbol `quoteProvider(symbol)` rebuilds and configurable tick rate (`1x/s` to `15x/s` per stock = up to `150 ticks/s`).

## Day 2 — Portfolio, Orders, Watchlists & Verification
- Implemented `KeyValueStore` abstraction (`SharedPreferencesKvStore` + `InMemoryKvStore`) and JSON/paise repositories.
- Built simulated Buy/Sell `TicketScreen` with live LTP + projected value updates, inline validation (integer qty, wallet balance, held qty), atomic submission at live LTP, `OrderConfirmationScreen`, and persisted `OrderHistoryScreen`.
- Built `HoldingsScreen` with live per-row P&L, dynamic sorting (default P&L descending), and aggregate header derived directly from row valuations.
- Built `WatchlistScreen` supporting multi-watchlist create/rename/delete, 10-stock picker, symbol-keyed `ReorderableListView.builder` (`onReorderItem`), and persistence across restarts.
- Added unit and widget tests covering `Money`, `MockMarketFeed`, `OrderValidator`, `HoldingsMath`, `WatchlistsNotifier`, and navigation.
