# ADR 003: Synchronous KV Persistence Behind Repository Interfaces

- **Status:** Accepted
- **Context:** The app must run cleanly with `flutter pub get && flutter run` with zero native setup or code generation steps, while persisting watchlists, wallet balance, holdings, and order history across restarts.
- **Decision:** Pre-load `SharedPreferences` once in `main()` and inject `SharedPreferencesKvStore` via `kvStoreProvider`. Repositories (`KvPortfolioRepository`, `KvWatchlistRepository`) expose synchronous reads and async writes behind interfaces (`KeyValueStore`, `PortfolioRepository`, `WatchlistRepository`).
- **Consequences:** Instant cold-start hydration without loading flicker, zero codegen friction, and deterministic in-memory unit/widget tests via `InMemoryKvStore`.
