# EquityPulse

A Flutter trading terminal assessment app featuring real-time mock market ticks, multi-watchlist management, simulated Buy/Sell market orders, and live portfolio P&L tracking.

## Quick Start

```bash
flutter pub get
flutter run
```

No backend, API keys, or code generation steps are required.

## Stocks Universe

`RELIANCE`, `TCS`, `INFY`, `HDFCBANK`, `ICICIBANK`, `SBIN`, `ITC`, `LT`, `BHARTIARTL`, `AXISBANK`

## Implemented Features

1. **Watchlists**
   - Create, rename, and delete multiple watchlists.
   - Add/remove any of the 10 NSE stocks via the stock picker sheet.
   - Drag-to-reorder stocks (`ReorderableListView.builder` keyed strictly by stock symbol so live price bindings never mismatch).
   - Persisted across app restarts via `SharedPreferences`.
   - Tap any row to open the Buy/Sell Ticket pre-filled with that stock.

2. **Live Market (`MockMarketFeed`)**
   - Single-source-of-truth in-process random-walk quote feed with 5-paise NSE tick increments.
   - Coalesces ticks over ~16 ms windows and notifies per-symbol streams (`quoteProvider(symbol)`), keeping scrolling and animations smooth even at stress tick rates (`15x/s` per stock = `150 ticks/sec`).
   - Directional green/red flash animation on price upticks and downticks using tabular numerals (`FontFeature.tabularFigures()`).

3. **Buy/Sell Order Ticket**
   - Pre-fills symbol from Watchlists, Live Market, or Holdings.
   - Displays live LTP and real-time projected order value (`quantity × LTP`).
   - Validates positive integer quantity, wallet margin balance (Buy, starting at ₹10,00,000.00), and held shares (Sell) inline and atomically at submit time.
   - Persists wallet balance, holdings, and order history across restarts.

4. **Holdings**
   - Live mark-to-market rows showing quantity, average cost, live LTP, current value, and P&L (₹ and %).
   - Sortable by P&L (default descending), Current Value, or Symbol, re-sorting dynamically as prices move.
   - Aggregate header computed directly from row valuations so totals always match the sum of rows.

## Architecture

```text
lib/
  main.dart
  app.dart
  core/
    config.dart
    money/money.dart
    router/app_router.dart
    theme/app_theme.dart
  data/
    feed/
      quote.dart
      market_feed.dart
      mock_market_feed.dart
    persistence/
      kv_store.dart
  features/
    watchlist/   {domain, data, application, presentation}
    live_prices/ {application, presentation}
    ticket/      {domain, data, application, presentation}
    holdings/    {domain, application, presentation}
  shared/widgets/
```

## Verification

```bash
dart format --set-exit-if-changed lib test
flutter analyze
flutter test
flutter build apk --release
```
