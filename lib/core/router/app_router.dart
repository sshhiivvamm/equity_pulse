import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/config.dart';
import '../../core/theme/app_theme.dart';
import '../../features/holdings/presentation/holdings_screen.dart';
import '../../features/live_prices/presentation/live_prices_screen.dart';
import '../../features/ticket/domain/order.dart';
import '../../features/ticket/presentation/order_confirmation_screen.dart';
import '../../features/ticket/presentation/ticket_screen.dart';
import '../../features/watchlist/presentation/watchlist_screen.dart';

final _rootNavigatorKey = GlobalKey<NavigatorState>();

final appRouterProvider = Provider<GoRouter>((ref) {
  return GoRouter(
    navigatorKey: _rootNavigatorKey,
    initialLocation: '/watchlists',
    routes: <RouteBase>[
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) {
          return _AppShell(navigationShell: navigationShell);
        },
        branches: <StatefulShellBranch>[
          StatefulShellBranch(
            routes: <RouteBase>[
              GoRoute(
                path: '/watchlists',
                builder: (context, state) => const WatchlistScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: <RouteBase>[
              GoRoute(
                path: '/market',
                builder: (context, state) => const LivePricesScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: <RouteBase>[
              GoRoute(
                path: '/holdings',
                builder: (context, state) => const HoldingsScreen(),
              ),
            ],
          ),
        ],
      ),
      GoRoute(
        path: '/ticket/:symbol',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) {
          final symbol =
              state.pathParameters['symbol'] ?? AppConfig.stocks.first.symbol;
          return TicketScreen(initialSymbol: symbol);
        },
      ),
      GoRoute(
        path: '/confirmation',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) {
          final order = state.extra;
          if (order is OrderRecord) {
            return OrderConfirmationScreen(order: order);
          }
          return const OrderHistoryScreen();
        },
      ),
      GoRoute(
        path: '/orders',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => const OrderHistoryScreen(),
      ),
    ],
  );
});

class _AppShell extends StatelessWidget {
  const _AppShell({required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: navigationShell,
      bottomNavigationBar: DecoratedBox(
        decoration: const BoxDecoration(
          border: Border(top: BorderSide(color: AppColors.border)),
        ),
        child: NavigationBar(
          selectedIndex: navigationShell.currentIndex,
          onDestinationSelected: (index) {
            navigationShell.goBranch(
              index,
              initialLocation: index == navigationShell.currentIndex,
            );
          },
          destinations: const <NavigationDestination>[
            NavigationDestination(
              icon: Icon(Icons.bookmark_outline_rounded),
              selectedIcon: Icon(Icons.bookmark_rounded),
              label: 'Watchlists',
            ),
            NavigationDestination(
              icon: Icon(Icons.show_chart_rounded),
              selectedIcon: Icon(Icons.candlestick_chart_rounded),
              label: 'Market',
            ),
            NavigationDestination(
              icon: Icon(Icons.pie_chart_outline_rounded),
              selectedIcon: Icon(Icons.pie_chart_rounded),
              label: 'Holdings',
            ),
          ],
        ),
      ),
    );
  }
}
