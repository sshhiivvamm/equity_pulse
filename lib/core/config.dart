import 'money/money.dart';

/// Metadata for a tradable equity in the mock universe.
class StockInfo {
  const StockInfo({
    required this.symbol,
    required this.name,
    required this.sector,
    required this.initialPrice,
  });

  final String symbol;
  final String name;
  final String sector;
  final Money initialPrice;
}

/// Application-wide constants and stock universe definitions.
abstract final class AppConfig {
  static const String appName = 'EquityPulse';

  /// Starting wallet / margin balance: ₹10,00,000.00
  static const Money defaultStartingBalance = Money.fromPaise(100000000);

  /// Default per-stock tick rate (ticks per second per symbol).
  static const int defaultTicksPerSecondPerStock = 2;

  /// Minimum and maximum configurable ticks per second per symbol.
  static const int minTicksPerSecondPerStock = 1;
  static const int maxTicksPerSecondPerStock = 15;

  /// Frame-aligned coalescing window (~60 Hz) to survive stress tick loads.
  static const Duration feedCoalesceInterval = Duration(milliseconds: 16);

  /// NSE equity tick size in paise (₹0.05).
  static const int tickSizePaise = 5;

  /// Deterministic default seed; override in tests if needed.
  static const int defaultFeedSeed = 42;

  /// The 10 required NSE stocks with realistic starting prices.
  static const List<StockInfo> stocks = <StockInfo>[
    StockInfo(
      symbol: 'RELIANCE',
      name: 'Reliance Industries Ltd.',
      sector: 'Energy & Retail',
      initialPrice: Money.fromPaise(294550),
    ),
    StockInfo(
      symbol: 'TCS',
      name: 'Tata Consultancy Services',
      sector: 'IT Services',
      initialPrice: Money.fromPaise(412075),
    ),
    StockInfo(
      symbol: 'INFY',
      name: 'Infosys Ltd.',
      sector: 'IT Services',
      initialPrice: Money.fromPaise(186540),
    ),
    StockInfo(
      symbol: 'HDFCBANK',
      name: 'HDFC Bank Ltd.',
      sector: 'Banking',
      initialPrice: Money.fromPaise(173225),
    ),
    StockInfo(
      symbol: 'ICICIBANK',
      name: 'ICICI Bank Ltd.',
      sector: 'Banking',
      initialPrice: Money.fromPaise(128460),
    ),
    StockInfo(
      symbol: 'SBIN',
      name: 'State Bank of India',
      sector: 'Banking',
      initialPrice: Money.fromPaise(82435),
    ),
    StockInfo(
      symbol: 'ITC',
      name: 'ITC Ltd.',
      sector: 'FMCG',
      initialPrice: Money.fromPaise(48290),
    ),
    StockInfo(
      symbol: 'LT',
      name: 'Larsen & Toubro Ltd.',
      sector: 'Infrastructure',
      initialPrice: Money.fromPaise(361815),
    ),
    StockInfo(
      symbol: 'BHARTIARTL',
      name: 'Bharti Airtel Ltd.',
      sector: 'Telecom',
      initialPrice: Money.fromPaise(159680),
    ),
    StockInfo(
      symbol: 'AXISBANK',
      name: 'Axis Bank Ltd.',
      sector: 'Banking',
      initialPrice: Money.fromPaise(115845),
    ),
  ];

  static final Map<String, StockInfo> stockBySymbol = <String, StockInfo>{
    for (final stock in stocks) stock.symbol: stock,
  };

  static final List<String> allSymbols = <String>[
    for (final stock in stocks) stock.symbol,
  ];
}
