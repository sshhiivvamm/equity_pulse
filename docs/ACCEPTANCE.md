# EquityPulse Acceptance Matrix

Target device for physical verification: **Moto G73 5G** (`moto_g73_5G`, Android physical device via `adb`).

## Feature 1: Watchlist

| # | Scenario | Automated Test | On-Device Status | Notes |
|---|---|---|---|---|
| 1 | Create a new watchlist, rename it, and switch between watchlists | `watchlist_test.dart` | Pending | Verify via Watchlists tab + menu |
| 2 | Delete a watchlist (and verify empty state when all deleted) | `watchlist_test.dart` | Pending | Confirm dialog + state update |
| 3 | Add stocks via picker showing all 10 NSE instruments | `watchlist_test.dart` | Pending | `_StockPickerSheet` toggle |
| 4 | Reorder stocks via drag; live price binding stays bound to symbol | `watchlist_test.dart` | Pending | `ValueKey<String>(symbol)` |
| 5 | Remove stock from watchlist; stops receiving ticks and stays gone after restart | `watchlist_test.dart` | Pending | `autoDispose` + `SharedPreferences` |
| 6 | Same stock in two watchlists displays identical live prices | `quoteProvider.family` | Pending | Single `MockMarketFeed` source |
| 7 | Empty watchlist displays empty state; tapping row opens pre-filled Ticket | `widget_test.dart` | Pending | `/ticket/:symbol` |
| 8 | Watchlists and contents restore after app force-stop & restart | `watchlist_test.dart` | Pending | `am force-stop` + relaunch |

## Feature 2: Live Prices Mimic

| # | Scenario | Automated Test | On-Device Status | Notes |
|---|---|---|---|---|
| 9 | Displays all 10 stocks (`RELIANCE` through `AXISBANK`) | `mock_feed_test.dart`, `widget_test.dart` | Pending | Scroll list to `AXISBANK` |
| 10 | Each row shows symbol, LTP, change, and change % | `widget_test.dart` | Pending | Tabular figures |
| 11 | Directional flash differs on uptick (green) vs downtick (red) | `FlashingPrice` | Pending | `340ms` animated tint |
| 12 | Only affected cells rebuild on tick; unaffected rows stay idle | Widget rebuild test | Pending | Per-symbol `quoteProvider` |
| 13 | Scrolling remains smooth during live updates | — | Pending | `ListView.separated` |
| 14 | Stress tick rate (`5x/s` = `50/s`, `15x/s` = `150/s`) runs without UI freeze | `mock_feed_test.dart` | Pending | Toggle `10x/s` / `15x/s` chip |
| 15 | Navigating away and returning shows current prices (not stale) | `QuoteNotifier` | Pending | Synchronous feed seed |

## Feature 3: Buy/Sell Ticket

| # | Scenario | Automated Test | On-Device Status | Notes |
|---|---|---|---|---|
| 16 | Pre-fills stock when opened from Watchlist, Market, or Holdings | `widget_test.dart` | Pending | `/ticket/:symbol` |
| 17 | Live LTP and projected order value (`qty × LTP`) update in real time | `ticket_race_test.dart` | Pending | Watches `quoteProvider` |
| 18 | Rejects empty, fractional (`1.5`), negative (`-2`), and zero (`0`) quantities inline | `order_validation_test.dart` | Pending | `OrderValidator.validate` |
| 19 | Blocks Buy when `orderValue > walletBalance` with inline error | `order_validation_test.dart`, `ticket_race_test.dart` | Pending | Including submit-time tick race |
| 20 | Blocks Sell when `quantity > heldQuantity` (or 0 held) with inline error | `order_validation_test.dart` | Pending | Inline error text |
| 21 | Successful Buy deducts `qty × LTP`, updates/creates holding, navigates to confirmation | `widget_test.dart`, `order_validation_test.dart` | Pending | `OrderConfirmationScreen` |
| 22 | Wallet balance and order history persist across restarts without float drift | `money_test.dart`, `order_validation_test.dart` | Pending | Integer paise `Money` |

## Feature 4: Holdings

| # | Scenario | Automated Test | On-Device Status | Notes |
|---|---|---|---|---|
| 23 | Buy appears/updates qty + avg cost; Sell to 0 removes holding | `holdings_math_test.dart` | Pending | Exact `totalCost` paise |
| 24 | Live LTP and P&L (₹ and %) update without re-rendering full list; empty state when none | `holdings_math_test.dart` | Pending | `listEquals` order guard |
| 25 | Sorted by P&L descending by default; dynamic reorder on P&L crossover; sortable by Value/Symbol | `holdings_math_test.dart` | Pending | Crossover widget test |
| 26 | Aggregate summary equals sum of individual rows at any moment; persists across restarts | `holdings_math_test.dart`, `order_validation_test.dart` | Pending | `HoldingsMath.summarize` |
