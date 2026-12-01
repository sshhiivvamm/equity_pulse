import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/config.dart';
import '../../../core/money/money.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/empty_state.dart';
import '../../../shared/widgets/flashing_price.dart';
import '../../../shared/widgets/wallet_balance_pill.dart';
import '../../live_prices/application/market_feed_provider.dart';
import '../../ticket/application/portfolio_providers.dart';
import '../application/holdings_providers.dart';
import '../domain/holding.dart';
import '../domain/holdings_math.dart';

/// Portfolio Holdings view with live per-row P&L, dynamic sorting, and
/// aggregate totals guaranteed to equal the sum of displayed rows.
class HoldingsScreen extends ConsumerStatefulWidget {
  const HoldingsScreen({super.key});

  @override
  ConsumerState<HoldingsScreen> createState() => _HoldingsScreenState();
}

class _HoldingsScreenState extends ConsumerState<HoldingsScreen> {
  List<String> _cachedOrder = const <String>[];

  @override
  Widget build(BuildContext context) {
    final holdingsMap = ref.watch(holdingsMapProvider);
    final walletBalance = ref.watch(walletBalanceProvider);
    final sort = ref.watch(holdingsSortProvider);
    final latestOrder = ref.watch(
      holdingsSnapshotProvider.select((s) => s.orderedSymbols),
    );
    if (!listEquals(_cachedOrder, latestOrder)) {
      _cachedOrder = latestOrder;
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Holdings',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
        actions: <Widget>[
          const WalletBalancePill(),
          IconButton(
            tooltip: 'Order History',
            icon: const Icon(Icons.receipt_long_outlined),
            onPressed: () => context.push('/orders'),
          ),
          PopupMenuButton<String>(
            tooltip: 'Account Options',
            onSelected: (value) {
              if (value == 'reset') {
                showResetDemoDialog(context, ref);
              }
            },
            itemBuilder: (context) => const <PopupMenuEntry<String>>[
              PopupMenuItem<String>(
                value: 'reset',
                child: Text('Reset Demo Account'),
              ),
            ],
          ),
        ],
      ),
      body: Column(
        children: <Widget>[
          _AggregateSummaryCard(walletBalance: walletBalance),
          if (holdingsMap.isEmpty)
            Expanded(
              child: EmptyState(
                icon: Icons.pie_chart_outline_rounded,
                title: 'No holdings yet',
                subtitle:
                    'Buy shares from Live Market or a Watchlist to track '
                    'real-time portfolio P&L.',
                actionLabel: 'Browse Live Market',
                onAction: () => context.go('/market'),
              ),
            )
          else ...<Widget>[
            _SortBar(
              sort: sort,
              onSelectField: (field) =>
                  ref.read(holdingsSortProvider.notifier).selectField(field),
            ),
            const Divider(),
            Expanded(
              child: ListView.separated(
                itemCount: _cachedOrder.length,
                separatorBuilder: (_, _) =>
                    const Divider(indent: 16, endIndent: 16),
                itemBuilder: (context, index) {
                  final symbol = _cachedOrder[index];
                  final holding = holdingsMap[symbol];
                  if (holding == null) {
                    return const SizedBox.shrink();
                  }
                  return _HoldingRow(
                    key: ValueKey<String>(symbol),
                    holding: holding,
                    onTap: () => context.push('/ticket/$symbol'),
                  );
                },
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _AggregateSummaryCard extends ConsumerWidget {
  const _AggregateSummaryCard({required this.walletBalance});

  final Money walletBalance;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final summary = ref.watch(
      holdingsSnapshotProvider.select((s) => s.summary),
    );
    final pnlColor = summary.totalPnl.isPositive
        ? AppColors.gain
        : (summary.totalPnl.isNegative
              ? AppColors.loss
              : AppColors.textSecondary);
    final pnlSign = summary.totalPnl.isPositive
        ? '+'
        : (summary.totalPnl.isNegative ? '-' : '');
    final pnlPct = summary.totalPnlPercent.abs().toStringAsFixed(2);

    return Container(
      margin: const EdgeInsets.fromLTRB(16, 4, 16, 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: _MetricBlock(
                  label: 'Invested',
                  value: summary.totalInvested.format(),
                ),
              ),
              Expanded(
                child: _MetricBlock(
                  label: 'Current Value',
                  value: summary.currentValue.format(),
                  alignEnd: true,
                ),
              ),
            ],
          ),
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 12),
            child: Divider(),
          ),
          Row(
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    const Text(
                      'Total P&L',
                      style: TextStyle(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        '${summary.totalPnl.isPositive ? '▲ ' : (summary.totalPnl.isNegative ? '▼ ' : '')}'
                        '${summary.totalPnl.format(showPlus: true)} ($pnlSign$pnlPct%)',
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                          color: pnlColor,
                          fontFeatures: AppTextStyles.tabular.fontFeatures,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Flexible(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: <Widget>[
                    const Text(
                      'Wallet Cash',
                      style: TextStyle(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerRight,
                      child: Text(
                        walletBalance.format(),
                        style: AppTextStyles.price.copyWith(fontSize: 14),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _MetricBlock extends StatelessWidget {
  const _MetricBlock({
    required this.label,
    required this.value,
    this.alignEnd = false,
  });

  final String label;
  final String value;
  final bool alignEnd;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: alignEnd
          ? CrossAxisAlignment.end
          : CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          label,
          style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
        ),
        const SizedBox(height: 4),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: alignEnd ? Alignment.centerRight : Alignment.centerLeft,
          child: Text(value, style: AppTextStyles.price.copyWith(fontSize: 16)),
        ),
      ],
    );
  }
}

class _SortBar extends StatelessWidget {
  const _SortBar({required this.sort, required this.onSelectField});

  final HoldingsSortConfig sort;
  final ValueChanged<HoldingsSortField> onSelectField;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
      child: Row(
        children: <Widget>[
          const Text(
            'Sort by',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: <Widget>[
                  _SortChip(
                    label: 'P&L',
                    field: HoldingsSortField.pnl,
                    current: sort,
                    onTap: onSelectField,
                  ),
                  const SizedBox(width: 8),
                  _SortChip(
                    label: 'Value',
                    field: HoldingsSortField.currentValue,
                    current: sort,
                    onTap: onSelectField,
                  ),
                  const SizedBox(width: 8),
                  _SortChip(
                    label: 'Symbol',
                    field: HoldingsSortField.symbol,
                    current: sort,
                    onTap: onSelectField,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SortChip extends StatelessWidget {
  const _SortChip({
    required this.label,
    required this.field,
    required this.current,
    required this.onTap,
  });

  final String label;
  final HoldingsSortField field;
  final HoldingsSortConfig current;
  final ValueChanged<HoldingsSortField> onTap;

  @override
  Widget build(BuildContext context) {
    final selected = current.field == field;
    final arrow = current.direction == SortDirection.descending ? '↓' : '↑';
    return ChoiceChip(
      label: Text(selected ? '$label $arrow' : label),
      selected: selected,
      onSelected: (_) => onTap(field),
      visualDensity: VisualDensity.compact,
      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
      labelStyle: TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w700,
        color: selected ? AppColors.background : AppColors.textSecondary,
      ),
      selectedColor: AppColors.accent,
      backgroundColor: AppColors.surfaceElevated,
      side: BorderSide(color: selected ? Colors.transparent : AppColors.border),
    );
  }
}

class _HoldingRow extends ConsumerWidget {
  const _HoldingRow({super.key, required this.holding, required this.onTap});

  final Holding holding;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final quote = ref.watch(quoteProvider(holding.symbol));
    final valuation = HoldingsMath.evaluate(holding: holding, quote: quote);
    final stockName = AppConfig.stockBySymbol[holding.symbol]?.name ?? '';

    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Column(
          children: <Widget>[
            Row(
              children: <Widget>[
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: <Widget>[
                          Text(holding.symbol, style: AppTextStyles.symbol),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.surfaceElevated,
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text(
                              '${holding.quantity} qty',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: AppColors.textSecondary,
                                fontFeatures:
                                    AppTextStyles.tabular.fontFeatures,
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (stockName.isNotEmpty) ...<Widget>[
                        const SizedBox(height: 2),
                        Text(
                          stockName,
                          style: AppTextStyles.company,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: <Widget>[
                      ChangeSummaryText(
                        change: valuation.pnl,
                        changePercent: valuation.pnlPercent,
                      ),
                      const SizedBox(height: 3),
                      Text(
                        'Val ${valuation.currentValue.format()}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.company.copyWith(
                          color: AppColors.textPrimary,
                          fontWeight: FontWeight.w600,
                          fontFeatures: AppTextStyles.tabular.fontFeatures,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: <Widget>[
                Flexible(
                  child: Text(
                    'Avg ${holding.averageCost.format()}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      color: AppColors.textSecondary,
                      fontFeatures: AppTextStyles.tabular.fontFeatures,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      const Text(
                        'LTP ',
                        style: TextStyle(
                          fontSize: 12,
                          color: AppColors.textMuted,
                        ),
                      ),
                      Flexible(
                        child: FlashingPrice(
                          quote: quote,
                          textStyle: AppTextStyles.change.copyWith(
                            color: AppColors.textPrimary,
                          ),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 5,
                            vertical: 2,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
