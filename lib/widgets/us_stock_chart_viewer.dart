import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart' hide TextDirection;
import '../services/us_paper_trading_service.dart';

class UsCandlePoint {
  final DateTime timestamp;
  final double open;
  final double high;
  final double low;
  final double close;
  final double volume;

  UsCandlePoint({
    required this.timestamp,
    required this.open,
    required this.high,
    required this.low,
    required this.close,
    required this.volume,
  });

  UsCandlePoint copyWith({
    DateTime? timestamp,
    double? open,
    double? high,
    double? low,
    double? close,
    double? volume,
  }) {
    return UsCandlePoint(
      timestamp: timestamp ?? this.timestamp,
      open: open ?? this.open,
      high: high ?? this.high,
      low: low ?? this.low,
      close: close ?? this.close,
      volume: volume ?? this.volume,
    );
  }
}

class UsStockChartViewer extends StatefulWidget {
  final Map<String, dynamic> stock;
  final bool isFullScreen;

  const UsStockChartViewer({
    super.key,
    required this.stock,
    this.isFullScreen = false,
  });

  @override
  State<UsStockChartViewer> createState() => _UsStockChartViewerState();
}

class _UsStockChartViewerState extends State<UsStockChartViewer> {
  static const Color kBgDark = Color(0xFF090D16);
  static const Color kCardDark = Color(0xFF131B2A);
  static const Color kBorderSubtle = Color(0xFF1E2B3E);
  static const Color kAccentCyan = Color(0xFF00E5FF);
  static const Color kAccentGreen = Color(0xFF00FF88);
  static const Color kAccentRed = Color(0xFFFF2A6D);
  static const Color kAccentAmber = Color(0xFFFFB703);
  static const Color kTextMuted = Color(0xFF8896AB);

  final UsPaperTradingService _paperService = UsPaperTradingService();

  String _selectedRange = '1D';
  String _selectedInterval = '5m'; // Default 5-minute candles
  bool _isCandleMode = true; // Default to candlesticks
  bool _isLoadingChart = true;
  List<UsCandlePoint> _candles = [];
  int? _scrubIndex;
  Map<String, dynamic> _metaStats = {};

  // Auto-Tick & Flash State
  Timer? _liveTickTimer;
  double _livePrice = 0.0;
  double _liveChange = 0.0;
  double _liveChangePct = 0.0;
  Color _flashGlowColor = Colors.transparent;
  Timer? _flashResetTimer;

  // Zoom, Stretch, Compress & Pan State (TradingView Style)
  double _zoomLevel = 1.0; // 0.5 (compressed) to 3.5 (stretched)
  double _baseZoom = 1.0;
  double _scrollOffset = 0.0; // Pan offset
  double _baseScrollOffset = 0.0;
  bool _isScrubbing = false;

  final List<String> _ranges = const ['1D', '5D', '1M', '6M', '1Y', '5Y'];
  final List<String> _intervals = const ['1m', '5m', '15m', '1h', '1D'];

  @override
  void initState() {
    super.initState();
    _livePrice = (widget.stock['price'] as num?)?.toDouble() ?? 100.0;
    _liveChange = (widget.stock['change'] as num?)?.toDouble() ?? 0.0;
    _liveChangePct = (widget.stock['change_pct'] as num?)?.toDouble() ?? 0.0;

    _fetchChartData(_selectedRange, _selectedInterval);
    _startLiveTickStream();
  }

  @override
  void dispose() {
    _liveTickTimer?.cancel();
    _flashResetTimer?.cancel();
    super.dispose();
  }

  // ⚡ 3-SECOND REAL-TIME AUTO-TICKING (TradingView Style)
  void _startLiveTickStream() {
    _liveTickTimer?.cancel();
    final symbol = widget.stock['symbol'] ?? 'AAPL';

    _liveTickTimer = Timer.periodic(const Duration(seconds: 3), (_) async {
      if (!mounted) return;
      try {
        final uri = Uri.parse(
          'https://query1.finance.yahoo.com/v7/finance/quote?symbols=$symbol',
        );
        final response = await http.get(
          uri,
          headers: {
            'User-Agent':
                'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0.0.0 Safari/537.36',
            'Accept': 'application/json',
          },
        ).timeout(const Duration(seconds: 4));

        if (response.statusCode == 200 && response.body.isNotEmpty) {
          final data = jsonDecode(response.body);
          final quote = data['quoteResponse']?['result']?[0];
          if (quote != null) {
            final double newPrice = (quote['regularMarketPrice'] as num?)?.toDouble() ?? _livePrice;
            final double newChg = (quote['regularMarketChange'] as num?)?.toDouble() ?? _liveChange;
            final double newChgPct = (quote['regularMarketChangePercent'] as num?)?.toDouble() ?? _liveChangePct;

            if (mounted && (newPrice - _livePrice).abs() > 0.0001) {
              final Color flash = newPrice >= _livePrice ? kAccentGreen : kAccentRed;
              _triggerPriceFlash(flash);

              setState(() {
                _livePrice = newPrice;
                _liveChange = newChg;
                _liveChangePct = newChgPct;

                // Update latest candle in real-time
                if (_candles.isNotEmpty) {
                  final last = _candles.last;
                  _candles[_candles.length - 1] = last.copyWith(
                    close: newPrice,
                    high: max(last.high, newPrice),
                    low: min(last.low, newPrice),
                  );
                }
              });

              // Auto-update paper trading portfolio live P&L
              _paperService.updatePrices({symbol: newPrice});
            }
          }
        }
      } catch (_) {}
    });
  }

  void _triggerPriceFlash(Color color) {
    _flashResetTimer?.cancel();
    setState(() {
      _flashGlowColor = color.withOpacity(0.35);
    });
    _flashResetTimer = Timer(const Duration(milliseconds: 650), () {
      if (mounted) {
        setState(() {
          _flashGlowColor = Colors.transparent;
        });
      }
    });
  }

  String _getYahooRange(String range) {
    switch (range) {
      case '1D':
        return '1d';
      case '5D':
        return '5d';
      case '1M':
        return '1mo';
      case '6M':
        return '6mo';
      case '1Y':
        return '1y';
      case '5Y':
        return '5y';
      default:
        return '1d';
    }
  }

  Future<void> _fetchChartData(String range, String interval) async {
    setState(() {
      _selectedRange = range;
      _selectedInterval = interval;
      _isLoadingChart = true;
      _scrubIndex = null;
      _scrollOffset = 0.0;
    });

    final symbol = widget.stock['symbol'] ?? 'AAPL';
    final yahooRange = _getYahooRange(range);
    final yahooInterval = interval == '1h' ? '60m' : (interval == '1D' ? '1d' : interval);

    final urls = [
      'https://query1.finance.yahoo.com/v8/finance/chart/$symbol?range=$yahooRange&interval=$yahooInterval&includePrePost=true',
      'https://query2.finance.yahoo.com/v8/finance/chart/$symbol?range=$yahooRange&interval=$yahooInterval&includePrePost=true',
    ];

    bool success = false;
    for (final url in urls) {
      try {
        final uri = Uri.parse(url);
        final response = await http.get(
          uri,
          headers: {
            'User-Agent':
                'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0.0.0 Safari/537.36',
            'Accept': 'application/json',
          },
        ).timeout(const Duration(seconds: 7));

        if (response.statusCode == 200 && response.body.isNotEmpty) {
          final data = jsonDecode(response.body);
          final result = data['chart']?['result']?[0];
          if (result != null) {
            final timestamps = (result['timestamp'] as List?)?.cast<int>() ?? [];
            final quote = result['indicators']?['quote']?[0] ?? {};
            final opens = (quote['open'] as List?) ?? [];
            final highs = (quote['high'] as List?) ?? [];
            final lows = (quote['low'] as List?) ?? [];
            final closes = (quote['close'] as List?) ?? [];
            final volumes = (quote['volume'] as List?) ?? [];

            final List<UsCandlePoint> points = [];
            for (int i = 0; i < timestamps.length; i++) {
              final c = closes.length > i && closes[i] != null
                  ? (closes[i] as num).toDouble()
                  : null;
              if (c == null) continue;

              final o = opens.length > i && opens[i] != null
                  ? (opens[i] as num).toDouble()
                  : c;
              final h = highs.length > i && highs[i] != null
                  ? (highs[i] as num).toDouble()
                  : max(o, c);
              final l = lows.length > i && lows[i] != null
                  ? (lows[i] as num).toDouble()
                  : min(o, c);
              final v = volumes.length > i && volumes[i] != null
                  ? (volumes[i] as num).toDouble()
                  : 1000.0;

              points.add(
                UsCandlePoint(
                  timestamp: DateTime.fromMillisecondsSinceEpoch(
                    timestamps[i] * 1000,
                    isUtc: true,
                  ),
                  open: o,
                  high: h,
                  low: l,
                  close: c,
                  volume: v,
                ),
              );
            }

            if (points.isNotEmpty) {
              if (mounted) {
                setState(() {
                  _candles = points;
                  _metaStats = Map<String, dynamic>.from(result['meta'] ?? {});
                  _isLoadingChart = false;
                  if (_candles.isNotEmpty) {
                    _livePrice = _candles.last.close;
                  }
                });
              }
              success = true;
              break;
            }
          }
        }
      } catch (_) {}
    }

    if (!success && mounted) {
      _synthesizeOfflineSeries(range, interval);
    }
  }

  void _synthesizeOfflineSeries(String range, String interval) {
    final double cmp = _livePrice > 0 ? _livePrice : ((widget.stock['price'] as num?)?.toDouble() ?? 150.0);
    final double prev = (widget.stock['prev_close'] as num?)?.toDouble() ?? cmp * 0.985;
    final double dayHigh = (widget.stock['day_high'] as num?)?.toDouble() ?? max(cmp, prev) * 1.018;
    final double dayLow = (widget.stock['day_low'] as num?)?.toDouble() ?? min(cmp, prev) * 0.982;
    final double baseVol = (widget.stock['volume'] as num?)?.toDouble() ?? 5000000.0;

    int count = 65;
    if (interval == '1m') count = 90;
    if (interval == '5m') count = 78;
    if (interval == '15m') count = 52;
    if (interval == '1h') count = 40;
    if (interval == '1D') count = 60;

    final List<UsCandlePoint> points = [];
    final now = DateTime.now().toUtc();
    final random = Random(symbolHash(widget.stock['symbol'] ?? 'US') + range.hashCode + interval.hashCode);

    double current = prev;
    final double step = (cmp - prev) / max(1, count - 1);

    for (int i = 0; i < count; i++) {
      final double target = prev + (step * i);
      final double noise = (random.nextDouble() - 0.49) * (dayHigh - dayLow) * 0.35;
      double c = (target + noise).clamp(dayLow * 0.96, dayHigh * 1.04);
      if (i == count - 1) c = cmp;

      final double o = i == 0 ? prev : current;
      final double h = max(o, c) + (random.nextDouble() * (dayHigh - dayLow) * 0.15);
      final double l = min(o, c) - (random.nextDouble() * (dayHigh - dayLow) * 0.15);
      final double vol = (baseVol / count) * (0.6 + random.nextDouble() * 0.8);

      Duration delta;
      if (interval == '1m') {
        delta = Duration(minutes: count - i);
      } else if (interval == '5m') {
        delta = Duration(minutes: (count - i) * 5);
      } else if (interval == '15m') {
        delta = Duration(minutes: (count - i) * 15);
      } else if (interval == '1h') {
        delta = Duration(hours: count - i);
      } else {
        delta = Duration(days: count - i);
      }

      points.add(
        UsCandlePoint(
          timestamp: now.subtract(delta),
          open: double.parse(o.toStringAsFixed(2)),
          high: double.parse(h.toStringAsFixed(2)),
          low: double.parse(l.toStringAsFixed(2)),
          close: double.parse(c.toStringAsFixed(2)),
          volume: vol,
        ),
      );
      current = c;
    }

    setState(() {
      _candles = points;
      _isLoadingChart = false;
    });
  }

  int symbolHash(String s) {
    int h = 0;
    for (int i = 0; i < s.length; i++) {
      h = 31 * h + s.codeUnitAt(i);
    }
    return h.abs();
  }

  // ---------------- ORDER EXECUTION MODAL ----------------
  void _openOrderSheet(String side) {
    HapticFeedback.mediumImpact();
    final String symbol = widget.stock['symbol'] ?? 'AAPL';
    final String name = widget.stock['name'] ?? symbol;
    final double cmp = _livePrice > 0 ? _livePrice : 150.0;

    double selectedShares = 10.0;
    final sharesController = TextEditingController(text: "10");

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            final double totalCost = cmp * selectedShares;
            final double available = _paperService.availableCash;
            final bool canAfford = totalCost <= available;
            final Color sideColor = side == 'BUY' ? kAccentGreen : kAccentRed;

            return Container(
              padding: EdgeInsets.fromLTRB(
                  16, 16, 16, MediaQuery.of(context).viewInsets.bottom + 20),
              decoration: const BoxDecoration(
                color: Color(0xFF0F1726),
                borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
                border: Border(top: BorderSide(color: Color(0xFF1E2B3E), width: 1.5)),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: Colors.white24,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: sideColor.withOpacity(0.18),
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(color: sideColor),
                            ),
                            child: Text(
                              side == 'BUY' ? "PAPER BUY (LONG)" : "PAPER SELL (SHORT)",
                              style: TextStyle(
                                color: sideColor,
                                fontSize: 11,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            symbol,
                            style: GoogleFonts.plusJakartaSans(
                              color: Colors.white,
                              fontSize: 16,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ],
                      ),
                      Text(
                        "\$${cmp.toStringAsFixed(2)}",
                        style: GoogleFonts.robotoMono(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),

                  // Shares Quick Selectors
                  const Text("QUANTITY (SHARES)",
                      style: TextStyle(color: kTextMuted, fontSize: 9, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 6),
                  Row(
                    children: [1, 5, 10, 25, 50, 100].map((qty) {
                      final bool isSel = selectedShares == qty.toDouble();
                      return Expanded(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 2),
                          child: InkWell(
                            onTap: () {
                              HapticFeedback.selectionClick();
                              setSheetState(() {
                                selectedShares = qty.toDouble();
                                sharesController.text = qty.toString();
                              });
                            },
                            borderRadius: BorderRadius.circular(6),
                            child: Container(
                              height: 32,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: isSel ? sideColor.withOpacity(0.2) : kCardDark,
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(
                                  color: isSel ? sideColor : kBorderSubtle,
                                ),
                              ),
                              child: Text(
                                "$qty",
                                style: GoogleFonts.robotoMono(
                                  color: isSel ? sideColor : Colors.white70,
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 14),

                  // Order Summary Card
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: const Color(0xFF090D16),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: kBorderSubtle),
                    ),
                    child: Column(
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text("Estimated Total Cost:",
                                style: TextStyle(color: kTextMuted, fontSize: 11)),
                            Text(
                              "\$${totalCost.toStringAsFixed(2)}",
                              style: GoogleFonts.robotoMono(
                                color: canAfford ? Colors.white : kAccentRed,
                                fontSize: 13,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text("Available Virtual Cash:",
                                style: TextStyle(color: kTextMuted, fontSize: 11)),
                            Text(
                              "\$${available.toStringAsFixed(2)}",
                              style: GoogleFonts.robotoMono(
                                color: kAccentCyan,
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                        if (!canAfford) ...[
                          const SizedBox(height: 8),
                          Row(
                            children: const [
                              Icon(Icons.warning_amber_rounded, color: kAccentRed, size: 14),
                              SizedBox(width: 4),
                              Text(
                                "Insufficient virtual cash! Please reload funds.",
                                style: TextStyle(color: kAccentRed, fontSize: 9.5),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),

                  // Submit Order Button
                  SizedBox(
                    width: double.infinity,
                    height: 46,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: canAfford ? sideColor : Colors.grey.shade800,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                      onPressed: canAfford
                          ? () {
                              HapticFeedback.heavyImpact();
                              final ok = _paperService.executeOrder(
                                symbol: symbol,
                                name: name,
                                side: side,
                                price: cmp,
                                shares: selectedShares,
                              );
                              Navigator.pop(ctx);
                              if (ok) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      "✅ Paper $side Executed: $selectedShares shares of $symbol @ \$${cmp.toStringAsFixed(2)}",
                                      style: const TextStyle(fontWeight: FontWeight.bold),
                                    ),
                                    backgroundColor: sideColor,
                                  ),
                                );
                                setState(() {});
                              }
                            }
                          : null,
                      child: Text(
                        "SUBMIT PAPER ${side == 'BUY' ? 'BUY' : 'SELL'} ORDER",
                        style: GoogleFonts.plusJakartaSans(
                          color: canAfford ? Colors.black : Colors.white54,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 0.5,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  void _showReloadFundsDialog() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF0F1726),
        title: Row(
          children: const [
            Icon(Icons.account_balance_wallet_rounded, color: kAccentCyan, size: 20),
            SizedBox(width: 8),
            Text(
              "Reload Virtual Funds",
              style: TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w900),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              "Choose an amount to top-up your paper trading cash balance, or reset your ledger back to \$100,000:",
              style: TextStyle(color: kTextMuted, fontSize: 11),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      side: const BorderSide(color: kAccentCyan),
                    ),
                    onPressed: () {
                      _paperService.reloadFunds(10000.0);
                      Navigator.pop(ctx);
                      setState(() {});
                    },
                    child: const Text("+\$10,000", style: TextStyle(color: kAccentCyan, fontSize: 11)),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      side: const BorderSide(color: kAccentCyan),
                    ),
                    onPressed: () {
                      _paperService.reloadFunds(50000.0);
                      Navigator.pop(ctx);
                      setState(() {});
                    },
                    child: const Text("+\$50,000", style: TextStyle(color: kAccentCyan, fontSize: 11)),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: kAccentRed.withOpacity(0.2),
                  side: const BorderSide(color: kAccentRed),
                ),
                icon: const Icon(Icons.restart_alt_rounded, color: kAccentRed, size: 16),
                label: const Text("Reset to \$100,000 Starting Cash",
                    style: TextStyle(color: kAccentRed, fontSize: 11, fontWeight: FontWeight.bold)),
                onPressed: () {
                  _paperService.resetWallet(initialCash: 100000.0);
                  Navigator.pop(ctx);
                  setState(() {});
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final String symbol = widget.stock['symbol'] ?? 'AAPL';
    final String name = widget.stock['name'] ?? 'US Asset';
    final bool isUp = _liveChange >= 0;
    final Color trendColor = isUp ? kAccentGreen : kAccentRed;

    final UsCandlePoint? activePoint =
        (_scrubIndex != null && _scrubIndex! < _candles.length)
            ? _candles[_scrubIndex!]
            : null;

    final double displayPrice = activePoint?.close ?? _livePrice;
    final double displayChange = activePoint != null && _candles.isNotEmpty
        ? activePoint.close - _candles.first.open
        : _liveChange;
    final double displayChangePct = activePoint != null && _candles.isNotEmpty && _candles.first.open > 0
        ? ((activePoint.close - _candles.first.open) / _candles.first.open) * 100
        : _liveChangePct;
    final bool displayIsUp = displayChange >= 0;
    final Color displayColor = displayIsUp ? kAccentGreen : kAccentRed;

    final activePosition = _paperService.getPositionForSymbol(symbol);

    return AnimatedBuilder(
      animation: _paperService,
      builder: (context, _) {
        return Container(
          decoration: const BoxDecoration(
            color: kBgDark,
            borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
          ),
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Drag handle
                Center(
                  child: Container(
                    margin: const EdgeInsets.only(top: 10, bottom: 6),
                    width: 38,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Colors.white24,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),

                // Top Header: Symbol, Name, Live Status, Close Button
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(7),
                            decoration: BoxDecoration(
                              color: kAccentCyan.withOpacity(0.12),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: kAccentCyan.withOpacity(0.3)),
                            ),
                            child: const Icon(Icons.candlestick_chart_rounded,
                                color: kAccentCyan, size: 18),
                          ),
                          const SizedBox(width: 10),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Text(
                                    symbol,
                                    style: GoogleFonts.plusJakartaSans(
                                      color: Colors.white,
                                      fontSize: 15,
                                      fontWeight: FontWeight.w900,
                                      letterSpacing: 0.5,
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 4, vertical: 1.5),
                                    decoration: BoxDecoration(
                                      color: kAccentGreen.withOpacity(0.15),
                                      borderRadius: BorderRadius.circular(4),
                                      border: Border.all(color: kAccentGreen.withOpacity(0.4)),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Container(
                                          width: 4,
                                          height: 4,
                                          decoration: const BoxDecoration(
                                            color: kAccentGreen,
                                            shape: BoxShape.circle,
                                          ),
                                        ),
                                        const SizedBox(width: 3),
                                        const Text(
                                          "LIVE 3S TICK",
                                          style: TextStyle(
                                            color: kAccentGreen,
                                            fontSize: 7.5,
                                            fontWeight: FontWeight.w900,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 1),
                              ConstrainedBox(
                                constraints: const BoxConstraints(maxWidth: 180),
                                child: Text(
                                  name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(color: kTextMuted, fontSize: 9.5),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                      Row(
                        children: [
                          IconButton(
                            icon: Icon(
                              _isCandleMode
                                  ? Icons.show_chart_rounded
                                  : Icons.candlestick_chart_rounded,
                              color: kAccentCyan,
                              size: 20,
                            ),
                            tooltip: _isCandleMode ? "Switch to Area Chart" : "Switch to Candlesticks",
                            onPressed: () {
                              HapticFeedback.selectionClick();
                              setState(() {
                                _isCandleMode = !_isCandleMode;
                              });
                            },
                          ),
                          IconButton(
                            icon: const Icon(Icons.close_rounded,
                                color: Colors.white70, size: 20),
                            onPressed: () => Navigator.pop(context),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

                // Live Price Display with Animated Flash Glow
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          AnimatedContainer(
                            duration: const Duration(milliseconds: 300),
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: _flashGlowColor,
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              "\$${displayPrice.toStringAsFixed(2)}",
                              style: GoogleFonts.robotoMono(
                                color: Colors.white,
                                fontSize: 24,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ),
                          const SizedBox(height: 2),
                          Row(
                            children: [
                              Icon(
                                displayIsUp
                                    ? Icons.arrow_drop_up_rounded
                                    : Icons.arrow_drop_down_rounded,
                                color: displayColor,
                                size: 20,
                              ),
                              Text(
                                "${displayIsUp ? '+' : ''}\$${displayChange.abs().toStringAsFixed(2)} (${displayChangePct.toStringAsFixed(2)}%)",
                                style: GoogleFonts.robotoMono(
                                  color: displayColor,
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const SizedBox(width: 6),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 4, vertical: 1),
                                decoration: BoxDecoration(
                                  color: Colors.white.withOpacity(0.06),
                                  borderRadius: BorderRadius.circular(3),
                                ),
                                child: Text(
                                  "$_selectedRange • $_selectedInterval",
                                  style: const TextStyle(
                                    color: Colors.white70,
                                    fontSize: 8,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),

                      // Point-in-time Scrubbing Tooltip pill
                      if (activePoint != null)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                          decoration: BoxDecoration(
                            color: kCardDark,
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: kAccentCyan.withOpacity(0.35)),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(
                                DateFormat('dd MMM, hh:mm a').format(activePoint.timestamp.toLocal()),
                                style: const TextStyle(color: kAccentCyan, fontSize: 8, fontWeight: FontWeight.bold),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                "O: \$${activePoint.open.toStringAsFixed(2)} • H: \$${activePoint.high.toStringAsFixed(2)}",
                                style: const TextStyle(color: Colors.white70, fontSize: 7.5),
                              ),
                              Text(
                                "L: \$${activePoint.low.toStringAsFixed(2)} • C: \$${activePoint.close.toStringAsFixed(2)}",
                                style: const TextStyle(color: Colors.white70, fontSize: 7.5),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),

                // Dual Selectors: Range Row (1D, 5D, 1M, 6M, 1Y, 5Y) & Interval Row (1m, 5m, 15m, 1h, 1D)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  child: Row(
                    children: [
                      // Timeframe Range
                      Expanded(
                        flex: 3,
                        child: Container(
                          height: 30,
                          padding: const EdgeInsets.all(2),
                          decoration: BoxDecoration(
                            color: const Color(0xFF0F1726),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: kBorderSubtle),
                          ),
                          child: Row(
                            children: _ranges.map((range) {
                              final bool isSel = _selectedRange == range;
                              return Expanded(
                                child: InkWell(
                                  onTap: () {
                                    HapticFeedback.selectionClick();
                                    _fetchChartData(range, _selectedInterval);
                                  },
                                  borderRadius: BorderRadius.circular(6),
                                  child: Container(
                                    alignment: Alignment.center,
                                    decoration: BoxDecoration(
                                      color: isSel ? kAccentCyan.withOpacity(0.2) : Colors.transparent,
                                      borderRadius: BorderRadius.circular(6),
                                      border: isSel ? Border.all(color: kAccentCyan.withOpacity(0.4)) : null,
                                    ),
                                    child: Text(
                                      range,
                                      style: GoogleFonts.robotoMono(
                                        color: isSel ? kAccentCyan : kTextMuted,
                                        fontSize: 9,
                                        fontWeight: isSel ? FontWeight.w900 : FontWeight.bold,
                                      ),
                                    ),
                                  ),
                                ),
                              );
                            }).toList(),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      // Candle Resolution / Interval (1m, 5m, 15m, 1h, 1D)
                      Expanded(
                        flex: 2,
                        child: Container(
                          height: 30,
                          padding: const EdgeInsets.all(2),
                          decoration: BoxDecoration(
                            color: const Color(0xFF0F1726),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: kAccentAmber.withOpacity(0.3)),
                          ),
                          child: Row(
                            children: _intervals.map((inv) {
                              final bool isSel = _selectedInterval == inv;
                              return Expanded(
                                child: InkWell(
                                  onTap: () {
                                    HapticFeedback.selectionClick();
                                    _fetchChartData(_selectedRange, inv);
                                  },
                                  borderRadius: BorderRadius.circular(6),
                                  child: Container(
                                    alignment: Alignment.center,
                                    decoration: BoxDecoration(
                                      color: isSel ? kAccentAmber.withOpacity(0.22) : Colors.transparent,
                                      borderRadius: BorderRadius.circular(6),
                                      border: isSel ? Border.all(color: kAccentAmber.withOpacity(0.5)) : null,
                                    ),
                                    child: Text(
                                      inv,
                                      style: GoogleFonts.robotoMono(
                                        color: isSel ? kAccentAmber : kTextMuted,
                                        fontSize: 9,
                                        fontWeight: isSel ? FontWeight.w900 : FontWeight.bold,
                                      ),
                                    ),
                                  ),
                                ),
                              );
                            }).toList(),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),

                // TradingView Gesture Hint
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        "🔍 Pinch to Stretch/Compress • Drag to Pan • Tap to Inspect",
                        style: TextStyle(color: Color(0xFF6B7A99), fontSize: 8),
                      ),
                      if (_zoomLevel != 1.0 || _scrollOffset != 0.0)
                        InkWell(
                          onTap: () {
                            setState(() {
                              _zoomLevel = 1.0;
                              _scrollOffset = 0.0;
                            });
                          },
                          child: const Text(
                            "RESET FIT ↺",
                            style: TextStyle(color: kAccentCyan, fontSize: 8, fontWeight: FontWeight.bold),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 4),

                // Chart Canvas with Pinch-to-Zoom, Stretch/Compress & Drag
                Container(
                  height: 230,
                  margin: const EdgeInsets.symmetric(horizontal: 14),
                  padding: const EdgeInsets.only(top: 8, bottom: 4),
                  decoration: BoxDecoration(
                    color: const Color(0xFF0D1424),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: kBorderSubtle),
                  ),
                  child: _isLoadingChart
                      ? const Center(
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: kAccentCyan,
                          ),
                        )
                      : _candles.isEmpty
                          ? const Center(
                              child: Text(
                                "No market data available",
                                style: TextStyle(color: kTextMuted, fontSize: 11),
                              ),
                            )
                          : GestureDetector(
                              onDoubleTap: () {
                                HapticFeedback.selectionClick();
                                setState(() {
                                  _zoomLevel = 1.0;
                                  _scrollOffset = 0.0;
                                  _scrubIndex = null;
                                });
                              },
                              onScaleStart: (details) {
                                _baseZoom = _zoomLevel;
                                _baseScrollOffset = _scrollOffset;
                              },
                              onScaleUpdate: (details) {
                                if (details.pointerCount == 2) {
                                  // Pinch to zoom / stretch / compress
                                  setState(() {
                                    _zoomLevel = (_baseZoom * details.scale).clamp(0.4, 3.5);
                                    _isScrubbing = false;
                                  });
                                } else if (details.pointerCount == 1) {
                                  // Single finger: drag to pan horizontally
                                  final double delta = details.focalPointDelta.dx;
                                  if (delta.abs() > 1.2) {
                                    setState(() {
                                      _scrollOffset = (_scrollOffset + delta).clamp(-300.0, 300.0);
                                      _isScrubbing = false;
                                    });
                                  } else {
                                    _handleScrub(details.localFocalPoint.dx);
                                  }
                                }
                              },
                              onScaleEnd: (_) {
                                setState(() => _isScrubbing = false);
                              },
                              onTapDown: (details) => _handleScrub(details.localPosition.dx),
                              onTapUp: (_) => setState(() => _scrubIndex = null),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(12),
                                child: CustomPaint(
                                  size: const Size(double.infinity, 230),
                                  painter: UsStockChartPainter(
                                    candles: _candles,
                                    isCandleMode: _isCandleMode,
                                    scrubIndex: _scrubIndex,
                                    accentColor: trendColor,
                                    zoomLevel: _zoomLevel,
                                    scrollOffset: _scrollOffset,
                                  ),
                                ),
                              ),
                            ),
                ),
                const SizedBox(height: 10),

                // 💼 PAPER TRADING ACTION HUB ON CHART
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  child: _buildPaperTradingActionHub(symbol, name),
                ),
                const SizedBox(height: 14),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildPaperTradingActionHub(String symbol, String name) {
    final active = _paperService.getPositionForSymbol(symbol);
    final available = _paperService.availableCash;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: kCardDark,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: kBorderSubtle),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Wallet Row: Available Cash + Reload Funds
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  const Icon(Icons.account_balance_wallet_rounded, color: kAccentCyan, size: 15),
                  const SizedBox(width: 6),
                  const Text(
                    "VIRTUAL CASH:",
                    style: TextStyle(color: kTextMuted, fontSize: 9, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(width: 4),
                  Text(
                    "\$${available.toStringAsFixed(2)}",
                    style: GoogleFonts.robotoMono(
                      color: Colors.white,
                      fontSize: 11,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ],
              ),
              InkWell(
                onTap: _showReloadFundsDialog,
                borderRadius: BorderRadius.circular(4),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2.5),
                  decoration: BoxDecoration(
                    color: kAccentCyan.withOpacity(0.12),
                    borderRadius: BorderRadius.circular(4),
                    border: Border.all(color: kAccentCyan.withOpacity(0.3)),
                  ),
                  child: Row(
                    children: const [
                      Icon(Icons.add_circle_outline_rounded, color: kAccentCyan, size: 12),
                      SizedBox(width: 3),
                      Text(
                        "Reload",
                        style: TextStyle(color: kAccentCyan, fontSize: 8.5, fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),

          // If User Holds Active Position in this stock: Show Live P&L card & Square Off
          if (active != null) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(9),
              decoration: BoxDecoration(
                color: const Color(0xFF090D16),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: active.unrealizedPnl >= 0 ? kAccentGreen.withOpacity(0.4) : kAccentRed.withOpacity(0.4),
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                            decoration: BoxDecoration(
                              color: active.side == 'BUY'
                                  ? kAccentGreen.withOpacity(0.2)
                                  : kAccentRed.withOpacity(0.2),
                              borderRadius: BorderRadius.circular(3),
                            ),
                            child: Text(
                              active.side,
                              style: TextStyle(
                                color: active.side == 'BUY' ? kAccentGreen : kAccentRed,
                                fontSize: 8,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            "${active.shares.toStringAsFixed(0)} shares @ \$${active.entryPrice.toStringAsFixed(2)}",
                            style: GoogleFonts.robotoMono(color: Colors.white70, fontSize: 9.5),
                          ),
                        ],
                      ),
                      const SizedBox(height: 3),
                      Text(
                        "Live P&L: ${active.unrealizedPnl >= 0 ? '+' : ''}\$${active.unrealizedPnl.toStringAsFixed(2)} (${active.unrealizedPnlPct.toStringAsFixed(2)}%)",
                        style: GoogleFonts.robotoMono(
                          color: active.unrealizedPnl >= 0 ? kAccentGreen : kAccentRed,
                          fontSize: 10.5,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ],
                  ),
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFFFF2A6D),
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    onPressed: () {
                      HapticFeedback.heavyImpact();
                      _paperService.closePosition(active.id, _livePrice);
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text("🏁 Position Squared Off @ \$${_livePrice.toStringAsFixed(2)}!"),
                          backgroundColor: const Color(0xFF00C853),
                        ),
                      );
                      setState(() {});
                    },
                    child: const Text("Square Off", style: TextStyle(color: Colors.white, fontSize: 9.5, fontWeight: FontWeight.bold)),
                  ),
                ],
              ),
            ),
          ],

          const SizedBox(height: 10),

          // BUY & SELL Action Buttons
          Row(
            children: [
              Expanded(
                child: SizedBox(
                  height: 38,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF00FF88),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                    ),
                    onPressed: () => _openOrderSheet('BUY'),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: const [
                        Icon(Icons.arrow_upward_rounded, color: Colors.black, size: 16),
                        SizedBox(width: 4),
                        Text(
                          "BUY (LONG)",
                          style: TextStyle(
                            color: Colors.black,
                            fontSize: 11,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 0.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: SizedBox(
                  height: 38,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFFFF2A6D),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                    ),
                    onPressed: () => _openOrderSheet('SELL'),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: const [
                        Icon(Icons.arrow_downward_rounded, color: Colors.white, size: 16),
                        SizedBox(width: 4),
                        Text(
                          "SELL (SHORT)",
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 11,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 0.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  void _handleScrub(double localX) {
    if (_candles.isEmpty) return;
    const double rightMargin = 55.0;
    final renderBox = context.findRenderObject() as RenderBox?;
    final double width = (renderBox?.size.width ?? 360.0) - 28.0 - rightMargin;
    if (width <= 0) return;

    final double clampedX = localX.clamp(0.0, width);
    final double pct = clampedX / width;
    final int index = (pct * (_candles.length - 1)).round().clamp(0, _candles.length - 1);

    if (_scrubIndex != index) {
      HapticFeedback.selectionClick();
      setState(() {
        _scrubIndex = index;
        _isScrubbing = true;
      });
    }
  }
}

// ---------------- TRADINGVIEW-STYLE PAINTER WITH ZOOM & STRETCH ----------------
class UsStockChartPainter extends CustomPainter {
  final List<UsCandlePoint> candles;
  final bool isCandleMode;
  final int? scrubIndex;
  final Color accentColor;
  final double zoomLevel;
  final double scrollOffset;

  UsStockChartPainter({
    required this.candles,
    required this.isCandleMode,
    required this.scrubIndex,
    required this.accentColor,
    required this.zoomLevel,
    required this.scrollOffset,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (candles.isEmpty) return;

    const double rightMargin = 55.0; // Price axis space
    const double volumeHeight = 45.0;
    final double chartWidth = size.width - rightMargin;
    final double priceChartHeight = size.height - volumeHeight - 10.0;

    // Viewport slice based on zoomLevel and scrollOffset
    final int totalCount = candles.length;
    final int baseCount = 50;
    final int visibleCount = (baseCount / zoomLevel).round().clamp(12, totalCount);

    final int maxStart = max(0, totalCount - visibleCount);
    final double normalizedScroll = (scrollOffset / 200.0).clamp(-1.0, 1.0);
    final int startIndex = ((maxStart / 2) - (normalizedScroll * (maxStart / 2)))
        .round()
        .clamp(0, maxStart);
    final int endIndex = min(totalCount, startIndex + visibleCount);

    final visibleCandles = candles.sublist(startIndex, endIndex);
    if (visibleCandles.isEmpty) return;

    // Local High & Low for dynamic vertical scale
    double maxP = visibleCandles.map((c) => c.high).reduce(max);
    double minP = visibleCandles.map((c) => c.low).reduce(min);
    if (maxP == minP) {
      maxP += 1.0;
      minP -= 1.0;
    }
    final double priceRange = maxP - minP;

    // Volume Max
    final double maxVol = visibleCandles.map((c) => c.volume).reduce(max);

    // Grid lines & price labels
    final gridPaint = Paint()
      ..color = const Color(0xFF1E2B3E).withOpacity(0.4)
      ..strokeWidth = 0.8;

    for (int i = 1; i <= 3; i++) {
      final y = priceChartHeight * (i / 4.0);
      canvas.drawLine(Offset(0, y), Offset(chartWidth, y), gridPaint);

      final pVal = maxP - (priceRange * (i / 4.0));
      _drawText(
        canvas,
        "\$${pVal.toStringAsFixed(1)}",
        Offset(chartWidth + 5, y - 6),
        const TextStyle(color: Color(0xFF8896AB), fontSize: 8),
      );
    }

    _drawText(
      canvas,
      "\$${maxP.toStringAsFixed(1)}",
      Offset(chartWidth + 5, 2),
      const TextStyle(color: Color(0xFF8896AB), fontSize: 8),
    );
    _drawText(
      canvas,
      "\$${minP.toStringAsFixed(1)}",
      Offset(chartWidth + 5, priceChartHeight - 12),
      const TextStyle(color: Color(0xFF8896AB), fontSize: 8),
    );

    final int count = visibleCandles.length;
    final double stepX = chartWidth / max(1, count - 1);

    if (isCandleMode) {
      // 🕯️ DYNAMIC CANDLESTICKS (Stretch & Compress)
      final double candleWidth = max(2.0, (chartWidth / count) * 0.7);

      for (int i = 0; i < count; i++) {
        final c = visibleCandles[i];
        final double x = (i * (chartWidth / count)) + (candleWidth / 2);
        final bool isGreen = c.close >= c.open;
        final Color col = isGreen ? const Color(0xFF00FF88) : const Color(0xFFFF2A6D);

        final double yOpen = priceChartHeight - (((c.open - minP) / priceRange) * priceChartHeight);
        final double yClose = priceChartHeight - (((c.close - minP) / priceRange) * priceChartHeight);
        final double yHigh = priceChartHeight - (((c.high - minP) / priceRange) * priceChartHeight);
        final double yLow = priceChartHeight - (((c.low - minP) / priceRange) * priceChartHeight);

        // Wick
        final wickPaint = Paint()
          ..color = col
          ..strokeWidth = 1.0;
        canvas.drawLine(Offset(x, yHigh), Offset(x, yLow), wickPaint);

        // Body
        final bodyPaint = Paint()
          ..color = col
          ..style = PaintingStyle.fill;
        final top = min(yOpen, yClose);
        final bot = max(yOpen, yClose);
        final h = max(1.5, bot - top);
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(center: Offset(x, top + (h / 2)), width: candleWidth, height: h),
            const Radius.circular(1.5),
          ),
          bodyPaint,
        );

        _drawVolumeBar(canvas, size, c, i, count, chartWidth, maxVol);
      }
    } else {
      // 📈 SMOOTH AREA MOUNTAIN
      final path = Path();
      final fillPath = Path();

      for (int i = 0; i < count; i++) {
        final double x = i * stepX;
        final double y = priceChartHeight - (((visibleCandles[i].close - minP) / priceRange) * priceChartHeight);

        if (i == 0) {
          path.moveTo(x, y);
          fillPath.moveTo(x, priceChartHeight);
          fillPath.lineTo(x, y);
        } else {
          path.lineTo(x, y);
          fillPath.lineTo(x, y);
        }

        _drawVolumeBar(canvas, size, visibleCandles[i], i, count, chartWidth, maxVol);
      }

      fillPath.lineTo(chartWidth, priceChartHeight);
      fillPath.close();

      final isBull = visibleCandles.last.close >= visibleCandles.first.close;
      final Color lineCol = isBull ? const Color(0xFF00FF88) : const Color(0xFFFF2A6D);

      final fillPaint = Paint()
        ..shader = LinearGradient(
          colors: [
            lineCol.withOpacity(0.35),
            lineCol.withOpacity(0.02),
          ],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ).createShader(Rect.fromLTWH(0, 0, chartWidth, priceChartHeight));

      canvas.drawPath(fillPath, fillPaint);

      final linePaint = Paint()
        ..color = lineCol
        ..strokeWidth = 2.0
        ..style = PaintingStyle.stroke;
      canvas.drawPath(path, linePaint);
    }

    // Scrubbing Crosshair
    if (scrubIndex != null && scrubIndex! < totalCount) {
      final double scrubPct = scrubIndex! / max(1, totalCount - 1);
      final double scrubX = scrubPct * chartWidth;
      final double scrubY = priceChartHeight -
          (((candles[scrubIndex!].close - minP) / priceRange) * priceChartHeight);

      final crossPaint = Paint()
        ..color = Colors.white.withOpacity(0.6)
        ..strokeWidth = 1.0;
      canvas.drawLine(Offset(scrubX, 0), Offset(scrubX, size.height), crossPaint);
      canvas.drawLine(Offset(0, scrubY), Offset(chartWidth, scrubY), crossPaint);

      final dotPaint = Paint()..color = Colors.white;
      canvas.drawCircle(Offset(scrubX, scrubY), 4.5, dotPaint);

      final haloPaint = Paint()
        ..color = accentColor.withOpacity(0.6)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5;
      canvas.drawCircle(Offset(scrubX, scrubY), 7.5, haloPaint);
    }
  }

  void _drawVolumeBar(
    Canvas canvas,
    Size size,
    UsCandlePoint c,
    int index,
    int count,
    double chartWidth,
    double maxVol,
  ) {
    if (maxVol <= 0) return;
    final double volHeight = 40.0;
    final double botY = size.height - 2.0;
    final double h = (c.volume / maxVol) * volHeight;

    final double barW = max(1.5, (chartWidth / count) * 0.6);
    final double barX = (index * (chartWidth / count)) + (barW / 2);

    final bool isUp = c.close >= c.open;
    final Color volColor = (isUp ? const Color(0xFF00FF88) : const Color(0xFFFF2A6D)).withOpacity(0.4);

    final paint = Paint()
      ..color = volColor
      ..style = PaintingStyle.fill;

    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(barX - (barW / 2), botY - h, barW, h),
        const Radius.circular(1.0),
      ),
      paint,
    );
  }

  void _drawText(Canvas canvas, String text, Offset offset, TextStyle style) {
    final textPainter = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: ui.TextDirection.ltr,
    );
    textPainter.layout();
    textPainter.paint(canvas, offset);
  }

  @override
  bool shouldRepaint(covariant UsStockChartPainter oldDelegate) {
    return oldDelegate.candles != candles ||
        oldDelegate.isCandleMode != isCandleMode ||
        oldDelegate.scrubIndex != scrubIndex ||
        oldDelegate.zoomLevel != zoomLevel ||
        oldDelegate.scrollOffset != scrollOffset;
  }
}
