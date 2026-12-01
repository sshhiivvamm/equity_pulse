import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/config.dart';
import '../../../core/theme/app_theme.dart';
import '../../../data/feed/quote.dart';
import '../../../shared/widgets/flashing_price.dart';
import '../application/market_feed_provider.dart';

/// Market overview screen displaying live prices for all 10 stocks with
/// surgical per-row Riverpod rebuilds and configurable stress-test tick rates.
class LivePricesScreen extends ConsumerWidget {
  const LivePricesScreen({super.key});

  static const List<int> _presetRates = <int>[1, 2, 5, 10, 15];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tickRate = ref.watch(tickRateProvider);
    final isRunning = ref.watch(feedRunningProvider);
    final totalRate = tickRate * AppConfig.stocks.length;

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Live Market',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
        actions: <Widget>[
          _FeedStatusPill(
            isRunning: isRunning,
            totalTicksPerSec: totalRate,
            onTap: () => ref.read(feedRunningProvider.notifier).toggle(),
          ),
          const SizedBox(width: 12),
        ],
      ),
      body: Column(
        children: <Widget>[
          _TickRateControlBar(
            currentRate: tickRate,
            presetRates: _presetRates,
            onSelectRate: (rate) =>
                ref.read(tickRateProvider.notifier).setRate(rate),
          ),
          const _TableHeader(),
          const Divider(),
          Expanded(
            child: ListView.separated(
              itemCount: AppConfig.stocks.length,
              separatorBuilder: (_, _) =>
                  const Divider(indent: 16, endIndent: 16),
              itemBuilder: (context, index) {
                final stock = AppConfig.stocks[index];
                return _LiveStockRow(
                  key: ValueKey<String>(stock.symbol),
                  stock: stock,
                  onTap: () => context.push('/ticket/${stock.symbol}'),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _FeedStatusPill extends StatelessWidget {
  const _FeedStatusPill({
    required this.isRunning,
    required this.totalTicksPerSec,
    required this.onTap,
  });

  final bool isRunning;
  final int totalTicksPerSec;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = isRunning ? AppColors.gain : AppColors.warning;
    final label = isRunning ? '$totalTicksPerSec/s LIVE' : 'PAUSED';
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: color.withValues(alpha: 0.4)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(
              isRunning ? Icons.fiber_manual_record : Icons.pause,
              size: 10,
              color: color,
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: color,
                fontFeatures: AppTextStyles.tabular.fontFeatures,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TickRateControlBar extends StatelessWidget {
  const _TickRateControlBar({
    required this.currentRate,
    required this.presetRates,
    required this.onSelectRate,
  });

  final int currentRate;
  final List<int> presetRates;
  final ValueChanged<int> onSelectRate;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 4, 16, 10),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: <Widget>[
          const Text(
            'Tick rate',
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
                children: presetRates.map((rate) {
                  final selected = rate == currentRate;
                  final isStress = rate >= 5;
                  return Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: ChoiceChip(
                      label: Text('${rate}x/s'),
                      selected: selected,
                      onSelected: (_) => onSelectRate(rate),
                      visualDensity: VisualDensity.compact,
                      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      labelStyle: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: selected
                            ? AppColors.background
                            : (isStress
                                  ? AppColors.warning
                                  : AppColors.textSecondary),
                      ),
                      selectedColor: isStress
                          ? AppColors.warning
                          : AppColors.accent,
                      backgroundColor: AppColors.surfaceElevated,
                      side: BorderSide(
                        color: selected ? Colors.transparent : AppColors.border,
                      ),
                    ),
                  );
                }).toList(),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TableHeader extends StatelessWidget {
  const _TableHeader();

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        children: <Widget>[
          Expanded(
            flex: 5,
            child: Text(
              'INSTRUMENT',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                letterSpacing: 0.6,
                color: AppColors.textMuted,
              ),
            ),
          ),
          Expanded(
            flex: 4,
            child: Text(
              'LTP / CHG',
              textAlign: TextAlign.end,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                letterSpacing: 0.6,
                color: AppColors.textMuted,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _LiveStockRow extends ConsumerWidget {
  const _LiveStockRow({super.key, required this.stock, required this.onTap});

  final StockInfo stock;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final Quote quote = ref.watch(quoteProvider(stock.symbol));

    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          children: <Widget>[
            Expanded(
              flex: 5,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: <Widget>[
                      Text(stock.symbol, style: AppTextStyles.symbol),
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
                          stock.sector,
                          style: const TextStyle(
                            fontSize: 10,
                            color: AppColors.textMuted,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 3),
                  Text(
                    stock.name,
                    style: AppTextStyles.company,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              flex: 5,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: <Widget>[
                  FlashingPrice(quote: quote),
                  const SizedBox(height: 3),
                  ChangeSummaryText(
                    change: quote.change,
                    changePercent: quote.changePercent,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
