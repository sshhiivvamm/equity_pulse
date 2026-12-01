# EquityPulse Acceptance Matrix

Target device for physical verification: **Moto G73 5G** (`moto_g73_5G`, `192.168.31.32:39057`).

## A. Watchlist

| # | Scenario | Automated Test | On-Device Status | Notes |
|---|---|---|---|---|
| 1 | First launch shows seeded lists (`Nifty Core`, `Banking`) and ₹10,00,000.00 wallet pill | `demo_reset_and_wallet_pill_test.dart` | Verified (`pm clear` + launch) | WalletBalancePill in AppBar |
| 2 | Create watchlist; empty state with CTA renders | `watchlist_test.dart` | Verified (`AutoQA is empty`) | Empty state + Add Stocks CTA |
| 3 | Add 3 stocks via picker; rename list; switch tabs and back | `watchlist_test.dart` | Verified (`SBIN`, `ITC` added) | Rename tested via `WatchlistsNotifier` |
| 4 | Drag-reorder middle row to top while ticking; price binding stays by symbol | `watchlist_reorder_widget_test.dart` | Verified (`INFY` dragged to top) | `ValueKey<String>(symbol)` |
| 5 | Remove stock, force-stop/swipe away, reopen; lists & order persist | `watchlist_test.dart` | Verified (`am force-stop` + relaunch) | `ITC` stayed removed |
| 6 | Same stock in two watchlists shows identical live prices | `quoteProvider.family` | Verified (`HDFCBANK` across lists) | Single `MockMarketFeed` source |
| 7 | Delete list (confirm dialog), delete all lists -> empty state; tap row -> pre-filled Ticket | `watchlist_test.dart`, `widget_test.dart` | Verified (`SBIN` -> Ticket) | Reset Demo Account restores defaults |

## B. Live Prices Mimic

| # | Scenario | Automated Test | On-Device Status | Notes |
|---|---|---|---|---|
| 8 | All 10 rows visible; green uptick / red downtick flashes | `mock_feed_test.dart` | Verified (`RELIANCE` -> `AXISBANK`) | `FlashingPrice` 340ms animation |
| 9 | Change defined consistently vs `previousClose` across Watchlist, Market, Ticket | `quote.dart` | Verified | Single `Quote.change` getter |
| 10 | Stress `5x/s` and `15x/s` (`150/s LIVE`) smooth scroll & responsive Ticket tap | `mock_feed_test.dart`, `rebuild_count_widget_test.dart` | Verified (`150/s LIVE` + scroll) | 16 ms coalescing; surgical rebuilds |
| 11 | Background/navigate away and return: prices are current | `QuoteNotifier` | Verified across tabs & relaunch | Synchronous seed from feed |
| 12 | Toggle Paused / Live stops and resumes ticks | `mock_feed_test.dart` | Verified via unit test | `_FeedStatusPill` toggle |

## C. Buy/Sell Ticket

| # | Scenario | Automated Test | On-Device Status | Notes |
|---|---|---|---|---|
| 13 | Pre-filled from Watchlist/Market/Holdings; live LTP and projected value update | `widget_test.dart`, `ticket_race_test.dart` | Verified (`SBIN`, `INFY`, `HDFCBANK`) | Real-time `qty × LTP` |
| 14 | Rejects empty, `0`, `1.5`, `-2`, `abc`, and `99999999999999999999` (`Quantity is too large.`) | `order_validation_test.dart` | Verified (`1.5`, `99999999999999999999`) | Fixed overflow message in `28949a6` |
| 15 | Buy > balance blocked with needed & available amounts; submit-time tick race blocked | `order_validation_test.dart`, `ticket_race_test.dart` | Verified | Revalidated at submit LTP |
| 16 | Sell when 0 held or > held qty blocked inline | `order_validation_test.dart` | Verified (`SELL SBIN` 0 held) | Disabled CTA + inline error |
| 17 | Exact Buy/Sell arithmetic to the paisa; weighted average cost without drift | `money_test.dart`, `holdings_math_test.dart` | Verified (`25 × ₹1,680.95 = ₹42,023.75`) | Integer paise `Money` |
| 18 | Double-tap guard & transactional save rollback on `FailingKvStore` | `double_tap_test.dart`, `order_validation_test.dart` | Verified via tests | `_isSubmitting` + `_isInFlight` + rollback |
| 19 | Kill and reopen: wallet balance & order history restored | `order_validation_test.dart` | Verified (`₹9,57,976.25` after `am force-stop`) | `SharedPreferences` JSON/paise |

## D. Holdings

| # | Scenario | Automated Test | On-Device Status | Notes |
|---|---|---|---|---|
| 20 | Buy adds/updates row; Sell to 0 removes row; Sell all shows empty state | `holdings_math_test.dart` | Verified (`SOLD 25 HDFCBANK` -> empty state) | Wallet `₹10,00,131.25` |
| 21 | Live P&L dynamic crossover re-sort at `150/s`; aggregate equals exact row sum | `holdings_crossover_widget_test.dart`, `holdings_math_test.dart` | Verified (`+₹1,110.00` = row P&L) | `HoldingsMath.summarize` |
| 22 | Sort by P&L (default desc), Value, Symbol; tap row opens Ticket; persists across kill | `holdings_math_test.dart` | Verified (`P&L ↓`, `Symbol`, `am force-stop`) | All 4 sort states wired |

## E. Cross-Cutting & Demo Polish

| # | Scenario | Automated Test | On-Device Status | Notes |
|---|---|---|---|---|
| 23 | Rotate phone mid-ticket: typed quantity survives | — | Verified (`25` survived landscape) | `TextEditingController` preserved |
| 24 | Max font scale (`2.0x`) on narrow viewport: zero overflows or clipped values | `accessibility_and_font_scale_test.dart` | Verified (`font_scale 2.0` + 2.0x widget test) | `Wrap`, `Flexible`, `FittedBox` |
| 25 | Up/down states readable without color alone (`▲` / `▼` + sign + `Semantics`) | `accessibility_and_font_scale_test.dart` | Verified | `FlashingPrice` & `ChangeSummaryText` |
| 26 | Wallet balance pill in app bar & Reset Demo Account confirmation dialog | `demo_reset_and_wallet_pill_test.dart` | Verified | Overflow menu on Watchlists & Holdings |
