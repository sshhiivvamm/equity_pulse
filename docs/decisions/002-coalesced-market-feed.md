# ADR 002: Coalesced MockMarketFeed and Per-Symbol Riverpod Providers

- **Status:** Accepted
- **Context:** Stress rates of 5–15 ticks/sec per stock across 10 stocks generate 50–150 raw ticks/sec. Pushing every raw tick directly into a full-screen list causes frame drops and unnecessary rebuilds.
- **Decision:** `MockMarketFeed` batches raw random-walk ticks into a `_dirtySymbols` set and flushes coalesced updates every ~16 ms (`AppConfig.feedCoalesceInterval`) to per-symbol broadcast streams. UI rows subscribe individually to `quoteProvider(symbol)` (`NotifierProvider.autoDispose.family`), seeded synchronously from `MarketFeed.currentQuote(symbol)`.
- **Consequences:** Only cells whose symbol ticked rebuild; removed watchlist symbols stop receiving UI updates; navigating away and returning displays the latest price immediately without stale frames.
