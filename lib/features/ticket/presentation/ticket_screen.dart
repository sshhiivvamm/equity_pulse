import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/config.dart';
import '../../../core/money/money.dart';
import '../../../core/theme/app_theme.dart';
import '../../../data/feed/quote.dart';
import '../../../shared/widgets/flashing_price.dart';
import '../../live_prices/application/market_feed_provider.dart';
import '../application/portfolio_providers.dart';
import '../domain/order.dart';
import '../domain/order_validation.dart';

/// Simulated market Buy/Sell order ticket bound to live LTP.
class TicketScreen extends ConsumerStatefulWidget {
  const TicketScreen({
    super.key,
    required this.initialSymbol,
    this.initialSide = OrderSide.buy,
  });

  final String initialSymbol;
  final OrderSide initialSide;

  @override
  ConsumerState<TicketScreen> createState() => _TicketScreenState();
}

class _TicketScreenState extends ConsumerState<TicketScreen> {
  late String _symbol;
  late OrderSide _side;
  late final TextEditingController _qtyController;
  String? _submitError;
  bool _isSubmitting = false;

  @override
  void initState() {
    super.initState();
    _symbol = AppConfig.stockBySymbol.containsKey(widget.initialSymbol)
        ? widget.initialSymbol
        : AppConfig.stocks.first.symbol;
    _side = widget.initialSide;
    _qtyController = TextEditingController(text: '1');
  }

  @override
  void dispose() {
    _qtyController.dispose();
    super.dispose();
  }

  void _setQuantity(int qty) {
    setState(() {
      _qtyController.text = qty.toString();
      _qtyController.selection = TextSelection.collapsed(
        offset: _qtyController.text.length,
      );
      _submitError = null;
    });
  }

  Future<void> _submitOrder() async {
    if (_isSubmitting) return;
    setState(() {
      _isSubmitting = true;
      _submitError = null;
    });

    final result = await ref
        .read(orderExecutionServiceProvider)
        .submitMarketOrder(
          symbol: _symbol,
          side: _side,
          quantityInput: _qtyController.text,
        );

    if (!mounted) return;

    switch (result) {
      case OrderExecutionSuccess(:final order):
        setState(() => _isSubmitting = false);
        context.pushReplacement('/confirmation', extra: order);
      case OrderExecutionFailure(:final message):
        ref.read(quoteProvider(_symbol).notifier).syncFromFeed();
        setState(() {
          _isSubmitting = false;
          _submitError = message;
        });
    }
  }

  Future<void> _pickStock() async {
    final picked = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (context) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              const Padding(
                padding: EdgeInsets.all(16),
                child: Text(
                  'Select Stock',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                ),
              ),
              const Divider(),
              Flexible(
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: AppConfig.stocks.length,
                  itemBuilder: (context, index) {
                    final stock = AppConfig.stocks[index];
                    return ListTile(
                      title: Text(stock.symbol, style: AppTextStyles.symbol),
                      subtitle: Text(stock.name, style: AppTextStyles.company),
                      trailing: stock.symbol == _symbol
                          ? const Icon(Icons.check, color: AppColors.accent)
                          : null,
                      onTap: () => Navigator.of(context).pop(stock.symbol),
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
    if (picked != null && picked != _symbol) {
      setState(() {
        _symbol = picked;
        _submitError = null;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<Quote>(quoteProvider(_symbol), (previous, next) {
      if (_submitError != null && previous?.ltp != next.ltp) {
        final rechecked = OrderValidator.validate(
          quantityInput: _qtyController.text,
          side: _side,
          ltp: next.ltp,
          walletBalance: ref.read(walletBalanceProvider),
          heldQuantity: ref.read(holdingsMapProvider)[_symbol]?.quantity ?? 0,
        );
        if (rechecked.isValid) {
          setState(() => _submitError = null);
        }
      }
    });

    final stock = AppConfig.stockBySymbol[_symbol]!;
    final quote = ref.watch(quoteProvider(_symbol));
    final walletBalance = ref.watch(walletBalanceProvider);
    final holdings = ref.watch(holdingsMapProvider);
    final heldQty = holdings[_symbol]?.quantity ?? 0;

    final validation = OrderValidator.validate(
      quantityInput: _qtyController.text,
      side: _side,
      ltp: quote.ltp,
      walletBalance: walletBalance,
      heldQuantity: heldQty,
    );

    final isBuy = _side == OrderSide.buy;
    final sideColor = isBuy ? AppColors.gain : AppColors.loss;
    final inlineError =
        _submitError ??
        (_qtyController.text.isEmpty ? null : validation.errorMessage);
    final maxBuyQty = quote.ltp.paise > 0
        ? walletBalance.paise ~/ quote.ltp.paise
        : 0;
    final maxAllowedQty = isBuy ? maxBuyQty : heldQty;

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Order Ticket',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
        actions: <Widget>[
          IconButton(
            tooltip: 'Order History',
            icon: const Icon(Icons.receipt_long_outlined),
            onPressed: () => context.push('/orders'),
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: <Widget>[
            // Stock + Live Quote Card
            Card(
              child: InkWell(
                onTap: _pickStock,
                borderRadius: BorderRadius.circular(12),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    children: <Widget>[
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Row(
                              children: <Widget>[
                                Flexible(
                                  child: Text(
                                    stock.symbol,
                                    style: AppTextStyles.symbol,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                const SizedBox(width: 4),
                                const Icon(
                                  Icons.keyboard_arrow_down,
                                  size: 18,
                                  color: AppColors.textSecondary,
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
                      const SizedBox(width: 10),
                      Flexible(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: <Widget>[
                            FlashingPrice(
                              quote: quote,
                              textStyle: AppTextStyles.price.copyWith(
                                fontSize: 18,
                              ),
                            ),
                            const SizedBox(height: 2),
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
              ),
            ),
            const SizedBox(height: 14),

            // Buy / Sell Side Selector
            Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.border),
              ),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: _SideButton(
                      label: 'BUY',
                      selected: isBuy,
                      color: AppColors.gain,
                      onTap: () => setState(() {
                        _side = OrderSide.buy;
                        _submitError = null;
                      }),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: _SideButton(
                      label: 'SELL',
                      selected: !isBuy,
                      color: AppColors.loss,
                      onTap: () => setState(() {
                        _side = OrderSide.sell;
                        _submitError = null;
                      }),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Quantity Input + Quick Picks
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: <Widget>[
                        const Expanded(
                          child: Text(
                            'Quantity (Market Order)',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'Held: $heldQty',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textSecondary,
                            fontFeatures: AppTextStyles.tabular.fontFeatures,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: _qtyController,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: false,
                        signed: false,
                      ),
                      style: AppTextStyles.price.copyWith(fontSize: 20),
                      decoration: InputDecoration(
                        hintText: 'Enter integer shares',
                        suffixText: 'SHARES',
                        suffixStyle: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textMuted,
                        ),
                        errorText: inlineError,
                        errorMaxLines: 2,
                      ),
                      onChanged: (_) => setState(() => _submitError = null),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: <Widget>[
                        for (final preset in const <int>[1, 5, 10, 25])
                          ActionChip(
                            label: Text('$preset'),
                            onPressed: () => _setQuantity(preset),
                            visualDensity: VisualDensity.compact,
                            backgroundColor: AppColors.surfaceElevated,
                          ),
                        ActionChip(
                          label: Text('MAX ($maxAllowedQty)'),
                          onPressed: maxAllowedQty > 0
                              ? () => _setQuantity(maxAllowedQty)
                              : null,
                          visualDensity: VisualDensity.compact,
                          backgroundColor: AppColors.surfaceElevated,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),

            // Order Summary & Margin Check
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: <Widget>[
                    const _SummaryRow(
                      label: 'Order Type',
                      value: 'Market (Executes at Live LTP)',
                    ),
                    const SizedBox(height: 10),
                    _SummaryRow(label: 'Live LTP', value: quote.ltp.format()),
                    const SizedBox(height: 10),
                    _SummaryRow(
                      label: 'Projected Order Value',
                      value: validation.quantity != null
                          ? validation.orderValue.format()
                          : Money.zero.format(),
                      highlight: true,
                    ),
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 12),
                      child: Divider(),
                    ),
                    _SummaryRow(
                      label: 'Available Wallet Balance',
                      value: walletBalance.format(),
                      valueColor: isBuy && validation.orderValue > walletBalance
                          ? AppColors.loss
                          : AppColors.textPrimary,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Container(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
          decoration: const BoxDecoration(
            color: AppColors.background,
            border: Border(top: BorderSide(color: AppColors.border)),
          ),
          child: SizedBox(
            height: 50,
            child: FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: sideColor,
                foregroundColor: Colors.white,
                disabledBackgroundColor: sideColor.withValues(alpha: 0.25),
                disabledForegroundColor: Colors.white54,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              onPressed: validation.isValid && !_isSubmitting
                  ? _submitOrder
                  : null,
              child: _isSubmitting
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : Text(
                      '${isBuy ? 'BUY' : 'SELL'} $_symbol',
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.6,
                      ),
                    ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SideButton extends StatelessWidget {
  const _SideButton({
    required this.label,
    required this.selected,
    required this.color,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          color: selected ? color : Colors.transparent,
          borderRadius: BorderRadius.circular(9),
        ),
        child: Text(
          label,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.8,
            color: selected ? Colors.white : AppColors.textSecondary,
          ),
        ),
      ),
    );
  }
}

class _SummaryRow extends StatelessWidget {
  const _SummaryRow({
    required this.label,
    required this.value,
    this.highlight = false,
    this.valueColor,
  });

  final String label;
  final String value;
  final bool highlight;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: <Widget>[
        Expanded(
          child: Text(
            label,
            style: TextStyle(
              fontSize: highlight ? 14 : 13,
              fontWeight: highlight ? FontWeight.w600 : FontWeight.w500,
              color: AppColors.textSecondary,
            ),
          ),
        ),
        const SizedBox(width: 12),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: TextStyle(
              fontSize: highlight ? 16 : 13,
              fontWeight: highlight ? FontWeight.w800 : FontWeight.w600,
              color: valueColor ?? AppColors.textPrimary,
              fontFeatures: AppTextStyles.tabular.fontFeatures,
            ),
          ),
        ),
      ],
    );
  }
}
