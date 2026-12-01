import 'dart:async';

import 'package:equity_pulse/core/theme/app_theme.dart';
import 'package:equity_pulse/data/feed/mock_market_feed.dart';
import 'package:equity_pulse/data/persistence/kv_store.dart';
import 'package:equity_pulse/features/live_prices/application/market_feed_provider.dart';
import 'package:equity_pulse/features/ticket/application/portfolio_providers.dart';
import 'package:equity_pulse/features/ticket/domain/order.dart';
import 'package:equity_pulse/features/ticket/presentation/order_confirmation_screen.dart';
import 'package:equity_pulse/features/ticket/presentation/ticket_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

class _SlowKvStore extends InMemoryKvStore {
  final Completer<void> gate = Completer<void>();

  @override
  Future<void> setInt(String key, int value) async {
    if (!gate.isCompleted) {
      await gate.future;
    }
    return super.setInt(key, value);
  }
}

void main() {
  testWidgets('rapid double-tap on confirm button executes only one order', (
    tester,
  ) async {
    final slowStore = _SlowKvStore();
    final feed = MockMarketFeed();
    addTearDown(feed.dispose);

    final container = ProviderContainer(
      overrides: [
        kvStoreProvider.overrideWithValue(slowStore),
        marketFeedProvider.overrideWithValue(feed),
      ],
    );
    addTearDown(container.dispose);

    final router = GoRouter(
      initialLocation: '/ticket/SBIN',
      routes: [
        GoRoute(
          path: '/ticket/:symbol',
          builder: (context, state) =>
              TicketScreen(initialSymbol: state.pathParameters['symbol']!),
        ),
        GoRoute(
          path: '/confirmation',
          builder: (context, state) =>
              OrderConfirmationScreen(order: state.extra! as OrderRecord),
        ),
      ],
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp.router(theme: AppTheme.dark, routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();

    final initialBalance = container.read(walletBalanceProvider);
    final sbinLtp = feed.currentQuote('SBIN')!.ltp;

    final buyButton = find.byType(FilledButton);
    expect(buyButton, findsOneWidget);

    // First tap starts async submission; _isSubmitting disables button.
    await tester.tap(buyButton);
    await tester.pump();
    expect(tester.widget<FilledButton>(buyButton).onPressed, isNull);

    // Second rapid tap while first order is still in flight.
    await tester.tap(buyButton, warnIfMissed: false);
    await tester.pump();

    // Release slow persistence gate and settle navigation.
    slowStore.gate.complete();
    await tester.pumpAndSettle();

    expect(container.read(ordersProvider).length, 1);
    expect(container.read(holdingsMapProvider)['SBIN']?.quantity, 1);
    expect(container.read(walletBalanceProvider), initialBalance - sbinLtp);
    expect(find.text('Order Executed'), findsOneWidget);
  });
}
