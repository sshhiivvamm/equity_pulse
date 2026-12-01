import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/config.dart';
import '../../core/theme/app_theme.dart';
import '../../features/holdings/domain/holding.dart';
import '../../features/ticket/application/portfolio_providers.dart';
import '../../features/ticket/domain/order.dart';
import '../../features/watchlist/application/watchlist_providers.dart';

/// Compact wallet cash pill displayed in app bars; tapping opens Order History.
class WalletBalancePill extends ConsumerWidget {
  const WalletBalancePill({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final balance = ref.watch(walletBalanceProvider);
    return Tooltip(
      message: 'Available cash (tap for Order History)',
      child: InkWell(
        onTap: () => context.push('/orders'),
        borderRadius: BorderRadius.circular(20),
        child: Container(
          constraints: const BoxConstraints(maxWidth: 150),
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
          decoration: BoxDecoration(
            color: AppColors.surfaceElevated,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: AppColors.border),
          ),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                const Icon(
                  Icons.account_balance_wallet_outlined,
                  size: 13,
                  color: AppColors.accent,
                ),
                const SizedBox(width: 5),
                Text(
                  balance.format(),
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                    fontFeatures: AppTextStyles.tabular.fontFeatures,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Resets wallet balance, holdings, order history, and watchlists back to
/// clean assessment defaults after user confirmation.
Future<void> showResetDemoDialog(BuildContext context, WidgetRef ref) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      backgroundColor: AppColors.surface,
      title: const Text('Reset Demo Account?'),
      content: Text(
        'Reset wallet balance to ${AppConfig.defaultStartingBalance.format()}, '
        'clear all holdings and order history, and restore default watchlists?',
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: AppColors.loss),
          onPressed: () => Navigator.of(context).pop(true),
          child: const Text('Reset'),
        ),
      ],
    ),
  );

  if (confirmed != true) return;

  final repo = ref.read(portfolioRepositoryProvider);
  await Future.wait(<Future<void>>[
    repo.saveWalletBalance(AppConfig.defaultStartingBalance),
    repo.saveHoldings(const <String, Holding>{}),
    repo.saveOrders(const <OrderRecord>[]),
  ]);

  ref
      .read(walletBalanceProvider.notifier)
      .setBalanceState(AppConfig.defaultStartingBalance);
  ref
      .read(holdingsMapProvider.notifier)
      .setHoldingsState(const <String, Holding>{});
  ref.read(ordersProvider.notifier).setOrdersState(const <OrderRecord>[]);
  await ref.read(watchlistsProvider.notifier).resetToDefaults();

  if (!context.mounted) return;
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text(
        'Demo account reset to ${AppConfig.defaultStartingBalance.format()}',
      ),
    ),
  );
}
