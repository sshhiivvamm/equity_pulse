# EquityPulse Acceptance Matrix

Target device for physical verification: **Moto G73 5G** (`moto_g73_5G`, `192.168.31.32:39057`).

## Feature 1: Watchlist

| # | Scenario | Automated Test | On-Device Status | Notes |
|---|---|---|---|---|
| 1 | Create a new watchlist, rename it, and switch between watchlists | `watchlist_test.dart` | Verified (`AutoQA` created & switched) | Rename covered by `watchlist_test.dart` |
| 2 | Delete a watchlist (and verify empty state when all deleted) | `watchlist_test.dart` | Verified via unit/notifier suite | UI confirm dialog wired in `WatchlistScreen` |
| 3 | Add stocks via picker showing all 10 NSE instruments | `watchlist_test.dart` | Verified (`SBIN`, `ITC` added) | `_StockPickerSheet` live toggle |
| 4 | Reorder stocks via drag; live price binding stays bound to symbol | `watchlist_reorder_widget_test.dart` | Verified via widget test | `ValueKey<String>(symbol)` |
| 5 | Remove stock from watchlist; stops receiving ticks and stays gone after restart | `watchlist_test.dart` | Verified (`ITC` removed, absent after `am force-stop`) | `autoDispose` + `SharedPreferences` |
| 6 | Same stock in two watchlists displays identical live prices | `quoteProvider.family` | Verified (`SBIN`, `HDFCBANK` across tabs) | Single `MockMarketFeed` source |
| 7 | Empty watchlist displays empty state; tapping row opens pre-filled Ticket | `widget_test.dart` | Verified (`AutoQA is empty`, `SBIN` → Ticket) | `/ticket/:symbol` |
| 8 | Watchlists and contents restore after app force-stop & restart | `watchlist_test.dart` | Verified (`AutoQA (1)` / `SBIN` restored) | `am force-stop` + relaunch |

## Feature 2: Live Prices Mimic

| # | Scenario | Automated Test | On-Device Status | Notes |
|---|---|---|---|---|
| 9 | Displays all 10 stocks (`RELIANCE` through `AXISBANK`) | `mock_feed_test.dart`, `widget_test.dart` | Verified (all 10 visible in Market) | `RELIANCE` → `AXISBANK` |
| 10 | Each row shows symbol, LTP, change, and change % | `widget_test.dart` | Verified | Tabular figures (`tabularFigures`) |
| 11 | Directional flash differs on uptick (green) vs downtick (red) | `FlashingPrice` | Verified visually on device | `340ms` animated tint |
| 12 | Only affected cells rebuild on tick; unaffected rows stay idle | `rebuild_count_widget_test.dart` | Verified via widget test | Per-symbol `quoteProvider` |
| 13 | Scrolling remains smooth during live updates | — | Verified (swipe scroll during `150/s`) | `ListView.separated` |
| 14 | Stress tick rate (`5x/s` = `50/s`, `15x/s` = `150/s`) runs without UI freeze | `mock_feed_test.dart` | Verified (`150/s LIVE` selected & smooth) | 16 ms coalescing |
| 15 | Navigating away and returning shows current prices (not stale) | `QuoteNotifier` | Verified across Watchlists/Market/Holdings | Synchronous feed seed |

## Feature 3: Buy/Sell Ticket

| # | Scenario | Automated Test | On-Device Status | Notes |
|---|---|---|---|---|
| 16 | Pre-fills stock when opened from Watchlist, Market, or Holdings | `widget_test.dart` | Verified (`SBIN`, `HDFCBANK` pre-filled) | `/ticket/:symbol` |
| 17 | Live LTP and projected order value (`qty × LTP`) update in real time | `ticket_race_test.dart` | Verified (`SBIN` LTP + value live) | Watches `quoteProvider` |
| 18 | Rejects empty, fractional (`1.5`), negative (`-2`), and zero (`0`) quantities inline | `order_validation_test.dart` | Verified (`1.5` → inline error) | `OrderValidator.validate` |
| 19 | Blocks Buy when `orderValue > walletBalance` with inline error | `order_validation_test.dart`, `ticket_race_test.dart` | Verified via unit & widget race test | Submit-time LTP revalidation |
| 20 | Blocks Sell when `quantity > heldQuantity` (or 0 held) with inline error | `order_validation_test.dart` | Verified (`SELL SBIN` 0 held blocked) | Inline error + disabled CTA |
| 21 | Successful Buy deducts `qty × LTP`, updates/creates holding, navigates to confirmation | `widget_test.dart`, `order_validation_test.dart` | Verified (`BOUGHT 25 HDFCBANK` @ `₹1,680.95`) | `₹42,023.75` debited |
| 22 | Wallet balance and order history persist across restarts without float drift | `money_test.dart`, `order_validation_test.dart` | Verified (`₹9,57,976.25` + order history restored) | Integer paise `Money` |

## Feature 4: Holdings

| # | Scenario | Automated Test | On-Device Status | Notes |
|---|---|---|---|---|
| 23 | Buy appears/updates qty + avg cost; Sell to 0 removes holding | `holdings_math_test.dart` | Verified (`SOLD 25 HDFCBANK` → empty state) | Wallet `₹10,00,131.25` |
| 24 | Live LTP and P&L (₹ and %) update without re-rendering full list; empty state when none | `holdings_math_test.dart` | Verified (`No holdings yet` after full sell) | `listEquals` order guard |
| 25 | Sorted by P&L descending by default; dynamic reorder on P&L crossover; sortable by Value/Symbol | `holdings_math_test.dart`, `holdings_crossover_widget_test.dart` | Verified (`P&L ↓` default, `Symbol` toggle) | Crossover tested via widget test |
| 26 | Aggregate summary equals sum of individual rows at any moment; persists across restarts | `holdings_math_test.dart`, `order_validation_test.dart` | Verified (`+₹1,110.00` = row P&L after restart) | `HoldingsMath.summarize` |
