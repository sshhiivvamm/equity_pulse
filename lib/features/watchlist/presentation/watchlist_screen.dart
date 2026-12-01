import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/config.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/empty_state.dart';
import '../../../shared/widgets/flashing_price.dart';
import '../../../shared/widgets/wallet_balance_pill.dart';
import '../../live_prices/application/market_feed_provider.dart';
import '../application/watchlist_providers.dart';
import '../domain/watchlist.dart';

/// Multi-watchlist screen supporting CRUD, stock picker, drag-to-reorder
/// (keyed by stock symbol), and instant Buy/Sell ticket navigation.
class WatchlistScreen extends ConsumerWidget {
  const WatchlistScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(watchlistsProvider);
    final active = state.activeWatchlist;

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Watchlists',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
        actions: <Widget>[
          const WalletBalancePill(),
          if (active != null) ...<Widget>[
            IconButton(
              tooltip: 'Add Stocks',
              icon: const Icon(Icons.playlist_add_rounded),
              onPressed: () => _openStockPicker(context, ref, active.id),
            ),
            PopupMenuButton<_WatchlistAction>(
              tooltip: 'Manage Watchlist',
              onSelected: (action) =>
                  _handleMenuAction(context, ref, active, action),
              itemBuilder: (context) =>
                  const <PopupMenuEntry<_WatchlistAction>>[
                    PopupMenuItem(
                      value: _WatchlistAction.create,
                      child: Text('New Watchlist'),
                    ),
                    PopupMenuItem(
                      value: _WatchlistAction.rename,
                      child: Text('Rename Current'),
                    ),
                    PopupMenuItem(
                      value: _WatchlistAction.delete,
                      child: Text(
                        'Delete Current',
                        style: TextStyle(color: AppColors.loss),
                      ),
                    ),
                    PopupMenuDivider(),
                    PopupMenuItem(
                      value: _WatchlistAction.resetDemo,
                      child: Text('Reset Demo Account'),
                    ),
                  ],
            ),
          ] else ...<Widget>[
            IconButton(
              tooltip: 'Create Watchlist',
              icon: const Icon(Icons.add),
              onPressed: () => _showNameDialog(
                context,
                title: 'New Watchlist',
                confirmLabel: 'Create',
                onConfirm: (name) =>
                    ref.read(watchlistsProvider.notifier).createWatchlist(name),
              ),
            ),
            PopupMenuButton<_WatchlistAction>(
              tooltip: 'More Options',
              onSelected: (action) {
                if (action == _WatchlistAction.resetDemo) {
                  showResetDemoDialog(context, ref);
                }
              },
              itemBuilder: (context) =>
                  const <PopupMenuEntry<_WatchlistAction>>[
                    PopupMenuItem(
                      value: _WatchlistAction.resetDemo,
                      child: Text('Reset Demo Account'),
                    ),
                  ],
            ),
          ],
        ],
      ),
      body: active == null
          ? EmptyState(
              icon: Icons.bookmark_border_rounded,
              title: 'No watchlists yet',
              subtitle:
                  'Create a watchlist to track live prices and reorder '
                  'your favorite NSE stocks.',
              actionLabel: 'Create Watchlist',
              onAction: () => _showNameDialog(
                context,
                title: 'New Watchlist',
                confirmLabel: 'Create',
                onConfirm: (name) =>
                    ref.read(watchlistsProvider.notifier).createWatchlist(name),
              ),
            )
          : Column(
              children: <Widget>[
                _WatchlistTabStrip(
                  watchlists: state.watchlists,
                  activeId: active.id,
                  onSelect: (id) =>
                      ref.read(watchlistsProvider.notifier).selectWatchlist(id),
                  onCreate: () => _showNameDialog(
                    context,
                    title: 'New Watchlist',
                    confirmLabel: 'Create',
                    onConfirm: (name) => ref
                        .read(watchlistsProvider.notifier)
                        .createWatchlist(name),
                  ),
                ),
                const Divider(),
                Expanded(
                  child: active.symbols.isEmpty
                      ? EmptyState(
                          icon: Icons.candlestick_chart_outlined,
                          title: '${active.name} is empty',
                          subtitle:
                              'Add stocks from the 10 NSE instruments to track '
                              'live ticks and reorder them by drag.',
                          actionLabel: 'Add Stocks',
                          onAction: () =>
                              _openStockPicker(context, ref, active.id),
                        )
                      : ReorderableListView.builder(
                          buildDefaultDragHandles: false,
                          itemCount: active.symbols.length,
                          onReorderItem: (oldIndex, newIndex) => ref
                              .read(watchlistsProvider.notifier)
                              .reorderSymbols(active.id, oldIndex, newIndex),
                          itemBuilder: (context, index) {
                            final symbol = active.symbols[index];
                            return _WatchlistRow(
                              // Keyed strictly by symbol so live price binding
                              // stays accurate across drag reorders.
                              key: ValueKey<String>(symbol),
                              symbol: symbol,
                              index: index,
                              onTap: () => context.push('/ticket/$symbol'),
                              onRemove: () => ref
                                  .read(watchlistsProvider.notifier)
                                  .removeSymbol(active.id, symbol),
                            );
                          },
                        ),
                ),
              ],
            ),
    );
  }

  void _handleMenuAction(
    BuildContext context,
    WidgetRef ref,
    Watchlist active,
    _WatchlistAction action,
  ) {
    switch (action) {
      case _WatchlistAction.create:
        _showNameDialog(
          context,
          title: 'New Watchlist',
          confirmLabel: 'Create',
          onConfirm: (name) =>
              ref.read(watchlistsProvider.notifier).createWatchlist(name),
        );
      case _WatchlistAction.rename:
        _showNameDialog(
          context,
          title: 'Rename Watchlist',
          initialValue: active.name,
          confirmLabel: 'Save',
          onConfirm: (name) => ref
              .read(watchlistsProvider.notifier)
              .renameWatchlist(active.id, name),
        );
      case _WatchlistAction.delete:
        _confirmDelete(context, ref, active);
      case _WatchlistAction.resetDemo:
        showResetDemoDialog(context, ref);
    }
  }

  Future<void> _confirmDelete(
    BuildContext context,
    WidgetRef ref,
    Watchlist active,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: const Text('Delete Watchlist?'),
        content: Text(
          'Remove "${active.name}" and its ${active.symbols.length} stocks?',
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.loss),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await ref.read(watchlistsProvider.notifier).deleteWatchlist(active.id);
    }
  }

  Future<void> _showNameDialog(
    BuildContext context, {
    required String title,
    required String confirmLabel,
    String initialValue = '',
    required ValueChanged<String> onConfirm,
  }) async {
    final controller = TextEditingController(text: initialValue);
    String? errorText;

    await showDialog<void>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) {
          return AlertDialog(
            backgroundColor: AppColors.surface,
            title: Text(title),
            content: TextField(
              controller: controller,
              autofocus: true,
              textCapitalization: TextCapitalization.words,
              decoration: InputDecoration(
                hintText: 'Watchlist name',
                errorText: errorText,
              ),
              onChanged: (_) {
                if (errorText != null) {
                  setDialogState(() => errorText = null);
                }
              },
            ),
            actions: <Widget>[
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () {
                  final trimmed = controller.text.trim();
                  if (trimmed.isEmpty) {
                    setDialogState(() => errorText = 'Name cannot be empty');
                    return;
                  }
                  Navigator.of(context).pop();
                  onConfirm(trimmed);
                },
                child: Text(confirmLabel),
              ),
            ],
          );
        },
      ),
    );
    controller.dispose();
  }

  Future<void> _openStockPicker(
    BuildContext context,
    WidgetRef ref,
    String watchlistId,
  ) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (context) => _StockPickerSheet(watchlistId: watchlistId),
    );
  }
}

enum _WatchlistAction { create, rename, delete, resetDemo }

class _WatchlistTabStrip extends StatelessWidget {
  const _WatchlistTabStrip({
    required this.watchlists,
    required this.activeId,
    required this.onSelect,
    required this.onCreate,
  });

  final List<Watchlist> watchlists;
  final String activeId;
  final ValueChanged<String> onSelect;
  final VoidCallback onCreate;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 48,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        itemCount: watchlists.length + 1,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          if (index == watchlists.length) {
            return ActionChip(
              avatar: const Icon(Icons.add, size: 16, color: AppColors.accent),
              label: const Text('New'),
              onPressed: onCreate,
              visualDensity: VisualDensity.compact,
              backgroundColor: AppColors.surfaceElevated,
              side: const BorderSide(color: AppColors.border),
            );
          }
          final wl = watchlists[index];
          final selected = wl.id == activeId;
          return ChoiceChip(
            label: Text('${wl.name} (${wl.symbols.length})'),
            selected: selected,
            onSelected: (_) => onSelect(wl.id),
            visualDensity: VisualDensity.compact,
            selectedColor: AppColors.accent,
            backgroundColor: AppColors.surfaceElevated,
            labelStyle: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: selected ? AppColors.background : AppColors.textPrimary,
            ),
            side: BorderSide(
              color: selected ? Colors.transparent : AppColors.border,
            ),
          );
        },
      ),
    );
  }
}

class _WatchlistRow extends ConsumerWidget {
  const _WatchlistRow({
    super.key,
    required this.symbol,
    required this.index,
    required this.onTap,
    required this.onRemove,
  });

  final String symbol;
  final int index;
  final VoidCallback onTap;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final stock = AppConfig.stockBySymbol[symbol];
    final quote = ref.watch(quoteProvider(symbol));

    return Material(
      color: AppColors.background,
      child: InkWell(
        onTap: onTap,
        child: Container(
          decoration: const BoxDecoration(
            border: Border(bottom: BorderSide(color: AppColors.border)),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
          child: Row(
            children: <Widget>[
              ReorderableDragStartListener(
                index: index,
                child: const Padding(
                  padding: EdgeInsets.all(6),
                  child: Icon(
                    Icons.drag_indicator_rounded,
                    size: 20,
                    color: AppColors.textMuted,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                flex: 5,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      symbol,
                      style: AppTextStyles.symbol,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (stock != null) ...<Widget>[
                      const SizedBox(height: 2),
                      Text(
                        stock.name,
                        style: AppTextStyles.company,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                flex: 5,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: <Widget>[
                    FlashingPrice(quote: quote),
                    const SizedBox(height: 2),
                    ChangeSummaryText(
                      change: quote.change,
                      changePercent: quote.changePercent,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              IconButton(
                tooltip: 'Remove $symbol',
                icon: const Icon(
                  Icons.close_rounded,
                  size: 18,
                  color: AppColors.textMuted,
                ),
                onPressed: onRemove,
                visualDensity: VisualDensity.compact,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StockPickerSheet extends ConsumerWidget {
  const _StockPickerSheet({required this.watchlistId});

  final String watchlistId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final watchlists = ref.watch(watchlistsProvider).watchlists;
    final current = watchlists.firstWhere(
      (w) => w.id == watchlistId,
      orElse: () => Watchlist(
        id: watchlistId,
        name: 'Watchlist',
        symbols: const <String>[],
      ),
    );

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.72,
      minChildSize: 0.45,
      maxChildSize: 0.9,
      builder: (context, scrollController) {
        return Column(
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 8, 10),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      'Add Stocks to ${current.name}',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('Done'),
                  ),
                ],
              ),
            ),
            const Divider(),
            Expanded(
              child: ListView.separated(
                controller: scrollController,
                itemCount: AppConfig.stocks.length,
                separatorBuilder: (_, _) => const Divider(indent: 16),
                itemBuilder: (context, index) {
                  final stock = AppConfig.stocks[index];
                  final included = current.symbols.contains(stock.symbol);
                  final quote = ref.watch(quoteProvider(stock.symbol));

                  return ListTile(
                    title: Text(stock.symbol, style: AppTextStyles.symbol),
                    subtitle: Text(
                      '${stock.name} • ${quote.ltp.format()}',
                      style: AppTextStyles.company.copyWith(
                        fontFeatures: AppTextStyles.tabular.fontFeatures,
                      ),
                    ),
                    trailing: Icon(
                      included
                          ? Icons.check_circle_rounded
                          : Icons.add_circle_outline_rounded,
                      color: included ? AppColors.gain : AppColors.accent,
                    ),
                    onTap: () {
                      final notifier = ref.read(watchlistsProvider.notifier);
                      if (included) {
                        notifier.removeSymbol(watchlistId, stock.symbol);
                      } else {
                        notifier.addSymbol(watchlistId, stock.symbol);
                      }
                    },
                  );
                },
              ),
            ),
          ],
        );
      },
    );
  }
}
