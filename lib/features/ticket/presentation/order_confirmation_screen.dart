import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/empty_state.dart';
import '../application/portfolio_providers.dart';
import '../domain/order.dart';

/// Displays execution confirmation details after a Buy/Sell order completes.
class OrderConfirmationScreen extends StatelessWidget {
  const OrderConfirmationScreen({super.key, required this.order});

  final OrderRecord order;

  @override
  Widget build(BuildContext context) {
    final isBuy = order.side == OrderSide.buy;
    final accent = isBuy ? AppColors.gain : AppColors.loss;
    final timestamp =
        '${order.executedAt.hour.toString().padLeft(2, '0')}:'
        '${order.executedAt.minute.toString().padLeft(2, '0')}:'
        '${order.executedAt.second.toString().padLeft(2, '0')}';

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Order Executed',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            children: <Widget>[
              const SizedBox(height: 16),
              Container(
                width: 68,
                height: 68,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.16),
                  shape: BoxShape.circle,
                  border: Border.all(color: accent.withValues(alpha: 0.5)),
                ),
                child: Icon(Icons.check_rounded, size: 36, color: accent),
              ),
              const SizedBox(height: 16),
              Text(
                '${isBuy ? 'BOUGHT' : 'SOLD'} ${order.quantity} ${order.symbol}',
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Executed at ${order.executionPrice.format()} • $timestamp',
                style: TextStyle(
                  fontSize: 13,
                  color: AppColors.textSecondary,
                  fontFeatures: AppTextStyles.tabular.fontFeatures,
                ),
              ),
              const SizedBox(height: 24),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    children: <Widget>[
                      _ConfirmRow(label: 'Order ID', value: order.id),
                      const SizedBox(height: 10),
                      _ConfirmRow(
                        label: 'Side',
                        value: isBuy ? 'BUY' : 'SELL',
                        valueColor: accent,
                      ),
                      const SizedBox(height: 10),
                      _ConfirmRow(
                        label: 'Quantity',
                        value: '${order.quantity} shares',
                      ),
                      const SizedBox(height: 10),
                      _ConfirmRow(
                        label: 'Execution LTP',
                        value: order.executionPrice.format(),
                      ),
                      const SizedBox(height: 10),
                      _ConfirmRow(
                        label: 'Total Value',
                        value: order.totalValue.format(),
                      ),
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 12),
                        child: Divider(),
                      ),
                      _ConfirmRow(
                        label: 'Updated Wallet Balance',
                        value: order.walletBalanceAfter.format(),
                      ),
                    ],
                  ),
                ),
              ),
              const Spacer(),
              Row(
                children: <Widget>[
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => context.go('/holdings'),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size.fromHeight(48),
                        side: const BorderSide(color: AppColors.border),
                      ),
                      child: const Text('View Holdings'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: FilledButton(
                      onPressed: () => Navigator.of(context).pop(),
                      style: FilledButton.styleFrom(
                        minimumSize: const Size.fromHeight(48),
                      ),
                      child: const Text('Done'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Persisted history of all simulated Buy/Sell orders.
class OrderHistoryScreen extends ConsumerWidget {
  const OrderHistoryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final orders = ref.watch(ordersProvider);
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Order History',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      body: orders.isEmpty
          ? const EmptyState(
              icon: Icons.receipt_long_outlined,
              title: 'No orders yet',
              subtitle:
                  'Place a simulated Buy or Sell order from Live Market, '
                  'Watchlist, or Holdings.',
            )
          : ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: orders.length,
              separatorBuilder: (_, _) => const SizedBox(height: 10),
              itemBuilder: (context, index) {
                final order = orders[index];
                final isBuy = order.side == OrderSide.buy;
                final color = isBuy ? AppColors.gain : AppColors.loss;
                return Card(
                  child: ListTile(
                    title: Row(
                      children: <Widget>[
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: color.withValues(alpha: 0.16),
                            borderRadius: BorderRadius.circular(5),
                          ),
                          child: Text(
                            isBuy ? 'BUY' : 'SELL',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              color: color,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(order.symbol, style: AppTextStyles.symbol),
                      ],
                    ),
                    subtitle: Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(
                        '${order.quantity} @ ${order.executionPrice.format()}',
                        style: AppTextStyles.company.copyWith(
                          fontFeatures: AppTextStyles.tabular.fontFeatures,
                        ),
                      ),
                    ),
                    trailing: Text(
                      order.totalValue.format(),
                      style: AppTextStyles.price,
                    ),
                  ),
                );
              },
            ),
    );
  }
}

class _ConfirmRow extends StatelessWidget {
  const _ConfirmRow({
    required this.label,
    required this.value,
    this.valueColor,
  });

  final String label;
  final String value;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: <Widget>[
        Text(
          label,
          style: const TextStyle(fontSize: 13, color: AppColors.textSecondary),
        ),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.end,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: valueColor ?? AppColors.textPrimary,
              fontFeatures: AppTextStyles.tabular.fontFeatures,
            ),
          ),
        ),
      ],
    );
  }
}
