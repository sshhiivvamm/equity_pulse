import 'package:flutter/material.dart';

import '../../core/money/money.dart';
import '../../core/theme/app_theme.dart';
import '../../data/feed/quote.dart';

/// Displays a stock's LTP with a brief directional color flash on each tick
/// (emerald green on uptick, coral red on downtick) using tabular figures.
class FlashingPrice extends StatefulWidget {
  const FlashingPrice({
    super.key,
    required this.quote,
    this.textStyle,
    this.padding = const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
  });

  final Quote quote;
  final TextStyle? textStyle;
  final EdgeInsetsGeometry padding;

  @override
  State<FlashingPrice> createState() => _FlashingPriceState();
}

class _FlashingPriceState extends State<FlashingPrice>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _opacity;
  TickDirection _flashDirection = TickDirection.unchanged;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 340),
    );
    _opacity = CurvedAnimation(parent: _controller, curve: Curves.easeOut);
  }

  @override
  void didUpdateWidget(covariant FlashingPrice oldWidget) {
    super.didUpdateWidget(oldWidget);
    final changed =
        oldWidget.quote.sequence != widget.quote.sequence &&
        widget.quote.ltp != oldWidget.quote.ltp;
    if (changed && widget.quote.direction != TickDirection.unchanged) {
      _flashDirection = widget.quote.direction;
      _controller.forward(from: 0.0);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final baseStyle = widget.textStyle ?? AppTextStyles.price;
    return AnimatedBuilder(
      animation: _opacity,
      builder: (context, child) {
        final t = 1.0 - _opacity.value;
        final isFlashing = _controller.isAnimating && t > 0.01;
        final Color? flashColor;
        if (!isFlashing || _flashDirection == TickDirection.unchanged) {
          flashColor = null;
        } else if (_flashDirection == TickDirection.up) {
          flashColor = AppColors.gain.withValues(alpha: 0.28 * t);
        } else {
          flashColor = AppColors.loss.withValues(alpha: 0.28 * t);
        }

        final Color textColor;
        if (isFlashing && _flashDirection == TickDirection.up) {
          textColor = Color.lerp(
            baseStyle.color ?? AppColors.textPrimary,
            AppColors.gain,
            t,
          )!;
        } else if (isFlashing && _flashDirection == TickDirection.down) {
          textColor = Color.lerp(
            baseStyle.color ?? AppColors.textPrimary,
            AppColors.loss,
            t,
          )!;
        } else {
          textColor = baseStyle.color ?? AppColors.textPrimary;
        }

        final direction = widget.quote.direction;
        final directionPrefix = direction == TickDirection.up
            ? '▲ '
            : (direction == TickDirection.down ? '▼ ' : '');
        final semanticHint = direction == TickDirection.up
            ? 'up'
            : (direction == TickDirection.down ? 'down' : 'unchanged');

        return Semantics(
          label: '${widget.quote.ltp.format()} $semanticHint',
          excludeSemantics: true,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: flashColor,
              borderRadius: BorderRadius.circular(6),
            ),
            child: Padding(
              padding: widget.padding,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerRight,
                child: Text(
                  '$directionPrefix${widget.quote.ltp.format()}',
                  style: baseStyle.copyWith(color: textColor),
                  maxLines: 1,
                  softWrap: false,
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Displays signed rupee change and percentage change with directional arrow
/// and semantic color so gains/losses remain readable without color alone.
class ChangeSummaryText extends StatelessWidget {
  const ChangeSummaryText({
    super.key,
    required this.change,
    required this.changePercent,
    this.textAlign = TextAlign.end,
  });

  final Money change;
  final double changePercent;
  final TextAlign textAlign;

  @override
  Widget build(BuildContext context) {
    final color = change.isPositive
        ? AppColors.gain
        : (change.isNegative ? AppColors.loss : AppColors.textSecondary);
    final arrow = change.isPositive ? '▲ ' : (change.isNegative ? '▼ ' : '');
    final sign = change.isPositive ? '+' : (change.isNegative ? '-' : '');
    final absPercent = changePercent.abs().toStringAsFixed(2);
    final formattedChange = change.format(showPlus: true, showSymbol: false);

    return Text(
      '$arrow$formattedChange ($sign$absPercent%)',
      textAlign: textAlign,
      style: AppTextStyles.change.copyWith(color: color),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
    );
  }
}
