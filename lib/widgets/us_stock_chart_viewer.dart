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
import '../services/us_quote_sync_service.dart';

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
  final void Function(double price, double change, double changePct)? onPriceUpdate;

  const UsStockChartViewer({
    super.key,
    required this.stock,
    this.isFullScreen = false,
    this.onPriceUpdate,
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
  static const Color kAccentPurple = Color(0xFFB388FF);
  static const Color kTextMuted = Color(0xFF8896AB);

  final UsPaperTradingService _paperService = UsPaperTradingService();

  String _selectedRange = '1D';
  String _selectedInterval = '5m';
  bool _isCandleMode = true;
  bool _isLoadingChart = true;
  List<UsCandlePoint> _candles = [];
  int? _scrubIndex;
  Map<String, dynamic> _metaStats = {};

  // 🎯 TECHNICAL INDICATORS TOGGLE
  bool _showVwap = true;
  bool _showEma9 = true;
  bool _showEma20 = true;

  // ⚡ DYNAMIC AUTO-TICK STREAMER (Active only during market hours)
  Timer? _liveTickTimer;
  double _livePrice = 0.0;
  double _liveChange = 0.0;
  double _liveChangePct = 0.0;
  Color _flashGlowColor = Colors.transparent;
  Timer? _flashResetTimer;

  // 🔍 TRADINGVIEW SCALE & ZOOM CONTROLLERS
  double _zoomLevel = 1.0; // 0.35 (compressed) to 3.5 (stretched)
  double _baseZoom = 1.0;
  double _scrollOffset = 0.0; // Pan across time
  double _baseScrollOffset = 0.0;
  double _verticalScale = 1.0; // Price scale stretch/compress (Y-axis)
  double _baseVerticalScale = 1.0;

  final List<String> _ranges = const ['1D', '5D', '1M', '6M', '1Y', '5Y'];
  final List<String> _intervals = const ['1m', '5m', '15m', '1h', '1D'];

  bool _isUsMarketOpen() {
    final nowUtc = DateTime.now().toUtc();
    final bool isDst = (nowUtc.month > 3 && nowUtc.month < 11) ||
        (nowUtc.month == 3 && nowUtc.day >= 8) ||
        (nowUtc.month == 11 && nowUtc.day < 7);
    final int tzOffset = isDst ? -4 : -5;
    final nowEst = nowUtc.add(Duration(hours: tzOffset));

    final weekday = nowEst.weekday; // 1 = Mon, 7 = Sun
    final totalMinutes = nowEst.hour * 60 + nowEst.minute;

    if (weekday == DateTime.saturday || weekday == DateTime.sunday) {
      return false;
    }
    // Pre-market (4:00 AM) to After-hours (8:00 PM) EST: 240 to 1200 minutes
    return totalMinutes >= 240 && totalMinutes < 1200;
  }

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

  // ⚡ AUTO-TICK STREAM: Syncs authentic prices from Yahoo Finance during open market
  void _startLiveTickStream() {
    _liveTickTimer?.cancel();
    final symbol = widget.stock['symbol'] ?? 'AAPL';

    // When market is closed, DO NOT run micro-ticks. Stock price stays static at actual closing price.
    if (!_isUsMarketOpen()) {
      return;
    }

    _liveTickTimer = Timer.periodic(const Duration(seconds: 4), (_) async {
      if (!mounted || !_isUsMarketOpen()) return;

      try {
        final quote = await UsQuoteSyncService().fetchSingleQuote(symbol);
        if (quote != null && mounted) {
          final double qPrice = quote.price;
          final double prevClose = quote.prevClose > 0 ? quote.prevClose : _livePrice;

          // Only apply if an authentic price change occurred on the exchange
          if (qPrice > 0 && (qPrice - _livePrice).abs() >= 0.005) {
            _applyPriceUpdate(qPrice, prevClose, symbol);
          }
        }
      } catch (_) {}
    });
  }

  void _applyPriceUpdate(double newPrice, double prevClose, String symbol) {
    if (!mounted) return;
    // Strict guard: Never modify price unless there is genuine market movement
    if ((newPrice - _livePrice).abs() < 0.005) {
      return;
    }

    final double newChg = newPrice - prevClose;
    final double newChgPct = prevClose > 0 ? (newChg / prevClose) * 100 : 0.0;
    final Color flash = newPrice >= _livePrice ? kAccentGreen : kAccentRed;

    _triggerPriceFlash(flash);

    setState(() {
      _livePrice = newPrice;
      _liveChange = newChg;
      _liveChangePct = newChgPct;

      if (_candles.isNotEmpty) {
        final last = _candles.last;
        _candles[_candles.length - 1] = last.copyWith(
          close: newPrice,
          high: max(last.high, newPrice),
          low: min(last.low, newPrice),
        );
      }
    });

    // Notify centralized quote sync service & parent terminal
    UsQuoteSyncService().updateQuote(
      symbol,
      price: newPrice,
      change: newChg,
      changePct: newChgPct,
      prevClose: prevClose,
    );
    widget.onPriceUpdate?.call(newPrice, newChg, newChgPct);

    // Auto-update paper trading portfolio live P&L
    _paperService.updatePrices({symbol: newPrice});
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
      'https://query1.finance.yahoo.com/v8/finance/chart/$symbol?range=$yahooRange&interval=$yahooInterval&includePrePost=false',
      'https://query2.finance.yahoo.com/v8/finance/chart/$symbol?range=$yahooRange&interval=$yahooInterval&includePrePost=false',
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
        ).timeout(const Duration(seconds: 6));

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
                final double latestClose = points.last.close;
                final double pClose = (result['meta']?['chartPreviousClose'] as num?)?.toDouble() ??
                    (result['meta']?['previousClose'] as num?)?.toDouble() ??
                    (points.first.open);
                final double chg = latestClose - pClose;
                final double chgPct = pClose > 0 ? (chg / pClose) * 100 : 0.0;

                setState(() {
                  _candles = points;
                  _metaStats = Map<String, dynamic>.from(result['meta'] ?? {});
                  _isLoadingChart = false;
                  _livePrice = latestClose;
                  _liveChange = chg;
                  _liveChangePct = chgPct;
                });

                UsQuoteSyncService().updateQuote(
                  symbol,
                  price: latestClose,
                  change: chg,
                  changePct: chgPct,
                  prevClose: pClose,
                );
                widget.onPriceUpdate?.call(latestClose, chg, chgPct);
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
    final String symbol = widget.stock['symbol'] ?? 'AAPL';
    final double cmp = _livePrice > 0 ? _livePrice : ((widget.stock['price'] as num?)?.toDouble() ?? 150.0);
    final double prev = (widget.stock['prev_close'] as num?)?.toDouble() ?? cmp * 0.985;
    final double dayHigh = (widget.stock['day_high'] as num?)?.toDouble() ?? max(cmp, prev) * 1.02;
    final double dayLow = (widget.stock['day_low'] as num?)?.toDouble() ?? min(cmp, prev) * 0.98;
    final double baseVol = (widget.stock['volume'] as num?)?.toDouble() ?? 6000000.0;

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
      final double h = max(o, c) + (random.nextDouble() * (dayHigh - dayLow) * 0.16);
      final double l = min(o, c) - (random.nextDouble() * (dayHigh - dayLow) * 0.16);
      final double vol = (baseVol / count) * (0.6 + random.nextDouble() * 0.85);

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

    final double actualPrice = cmp;
    final double actualChg = (widget.stock['change'] as num?)?.toDouble() ?? (cmp - prev);
    final double actualChgPct = (widget.stock['change_pct'] as num?)?.toDouble() ??
        (prev > 0 ? (actualChg / prev) * 100 : 0.0);

    setState(() {
      _candles = points;
      _isLoadingChart = false;
      _livePrice = actualPrice;
      _liveChange = actualChg;
      _liveChangePct = actualChgPct;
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

    // Calculate Latest Indicator Values for HUD
    double? curVwap;
    double? curEma9;
    double? curEma20;
    if (_candles.isNotEmpty) {
      if (_showVwap) {
        final vwaps = calculateVwap(_candles);
        curVwap = vwaps.isNotEmpty ? vwaps.last : null;
      }
      if (_showEma9) {
        final ema9s = calculateEma(_candles, 9);
        curEma9 = ema9s.isNotEmpty ? ema9s.last : null;
      }
      if (_showEma20) {
        final ema20s = calculateEma(_candles, 20);
        curEma20 = ema20s.isNotEmpty ? ema20s.last : null;
      }
    }

    return AnimatedBuilder(
      animation: _paperService,
      builder: (context, _) {
        return Container(
          decoration: BoxDecoration(
            color: kBgDark,
            borderRadius: widget.isFullScreen
                ? BorderRadius.zero
                : const BorderRadius.vertical(top: Radius.circular(20)),
          ),
          child: SafeArea(
            top: widget.isFullScreen,
            bottom: true,
            child: Column(
              mainAxisSize: MainAxisSize.max,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Drag handle (if bottom sheet)
                if (!widget.isFullScreen)
                  Center(
                    child: Container(
                      margin: const EdgeInsets.only(top: 8, bottom: 4),
                      width: 38,
                      height: 4,
                      decoration: BoxDecoration(
                        color: Colors.white24,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),

                // Top Header: Symbol, Name, 24/7 Tick Status, Close/Fullscreen
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(6),
                            decoration: BoxDecoration(
                              color: kAccentCyan.withOpacity(0.12),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: kAccentCyan.withOpacity(0.3)),
                            ),
                            child: const Icon(Icons.candlestick_chart_rounded,
                                color: kAccentCyan, size: 18),
                          ),
                          const SizedBox(width: 8),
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
                                          "LIVE TICKING",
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
                              ConstrainedBox(
                                constraints: const BoxConstraints(maxWidth: 160),
                                child: Text(
                                  name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(color: kTextMuted, fontSize: 9),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                      Row(
                        children: [
                          // Candlestick / Line Mode Toggle
                          IconButton(
                            icon: Icon(
                              _isCandleMode
                                  ? Icons.show_chart_rounded
                                  : Icons.candlestick_chart_rounded,
                              color: kAccentCyan,
                              size: 19,
                            ),
                            tooltip: _isCandleMode ? "Area View" : "Candle View",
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

                // Live Price & Indicator Telemetry HUD
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          AnimatedContainer(
                            duration: const Duration(milliseconds: 250),
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: _flashGlowColor,
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              "\$${displayPrice.toStringAsFixed(2)}",
                              style: GoogleFonts.robotoMono(
                                color: Colors.white,
                                fontSize: 23,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ),
                          const SizedBox(height: 1),
                          Row(
                            children: [
                              Icon(
                                displayIsUp
                                    ? Icons.arrow_drop_up_rounded
                                    : Icons.arrow_drop_down_rounded,
                                color: displayColor,
                                size: 18,
                              ),
                              Text(
                                "${displayIsUp ? '+' : ''}\$${displayChange.abs().toStringAsFixed(2)} (${displayChangePct.toStringAsFixed(2)}%)",
                                style: GoogleFonts.robotoMono(
                                  color: displayColor,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),

                      // Indicators HUD Chips
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          if (_showVwap && curVwap != null)
                            Text(
                              "VWAP: \$${curVwap.toStringAsFixed(2)}",
                              style: GoogleFonts.robotoMono(color: kAccentAmber, fontSize: 8.5, fontWeight: FontWeight.bold),
                            ),
                          if (_showEma9 && curEma9 != null)
                            Text(
                              "EMA 9: \$${curEma9.toStringAsFixed(2)}",
                              style: GoogleFonts.robotoMono(color: kAccentCyan, fontSize: 8.5, fontWeight: FontWeight.bold),
                            ),
                          if (_showEma20 && curEma20 != null)
                            Text(
                              "EMA 20: \$${curEma20.toStringAsFixed(2)}",
                              style: GoogleFonts.robotoMono(color: kAccentPurple, fontSize: 8.5, fontWeight: FontWeight.bold),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 6),

                // Indicator Toggles: [ VWAP ] [ EMA 9 ] [ EMA 20 ]
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  child: Row(
                    children: [
                      const Text("INDICATORS: ",
                          style: TextStyle(color: kTextMuted, fontSize: 8.5, fontWeight: FontWeight.w800)),
                      const SizedBox(width: 6),
                      _buildIndicatorChip("VWAP", _showVwap, kAccentAmber, () {
                        setState(() => _showVwap = !_showVwap);
                      }),
                      const SizedBox(width: 6),
                      _buildIndicatorChip("EMA 9", _showEma9, kAccentCyan, () {
                        setState(() => _showEma9 = !_showEma9);
                      }),
                      const SizedBox(width: 6),
                      _buildIndicatorChip("EMA 20", _showEma20, kAccentPurple, () {
                        setState(() => _showEma20 = !_showEma20);
                      }),
                    ],
                  ),
                ),
                const SizedBox(height: 6),

                // Dual Selector: Ranges (1D, 5D, 1M, 6M, 1Y, 5Y) & Candle Intervals (1m, 5m, 15m, 1h, 1D)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  child: Row(
                    children: [
                      // Timeframe Range
                      Expanded(
                        flex: 3,
                        child: Container(
                          height: 28,
                          padding: const EdgeInsets.all(2),
                          decoration: BoxDecoration(
                            color: const Color(0xFF0F1726),
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: kBorderSubtle),
                          ),
                          child: Row(
                            children: _ranges.map((range) {
                              final bool isSel = _selectedRange == range;
                              return Expanded(
                                child: InkWell(
                                  onTap: () {
                                    HapticFeedback.selectionClick();
                                    // Smart Range-Interval Coordination (TradingView standard)
                                    String targetInterval = _selectedInterval;
                                    if (range == '1D') {
                                      targetInterval = '5m';
                                    } else if (range == '5D') {
                                      targetInterval = '15m';
                                    } else if (range == '1M') {
                                      targetInterval = '1h';
                                    } else if (range == '6M' || range == '1Y' || range == '5Y') {
                                      targetInterval = '1D';
                                    }
                                    _fetchChartData(range, targetInterval);
                                  },
                                  borderRadius: BorderRadius.circular(4),
                                  child: Container(
                                    alignment: Alignment.center,
                                    decoration: BoxDecoration(
                                      color: isSel ? kAccentCyan.withOpacity(0.2) : Colors.transparent,
                                      borderRadius: BorderRadius.circular(4),
                                      border: isSel ? Border.all(color: kAccentCyan.withOpacity(0.4)) : null,
                                    ),
                                    child: Text(
                                      range,
                                      style: GoogleFonts.robotoMono(
                                        color: isSel ? kAccentCyan : kTextMuted,
                                        fontSize: 8.5,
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
                      const SizedBox(width: 6),
                      // Candle Resolution (1m, 5m, 15m, 1h, 1D)
                      Expanded(
                        flex: 2,
                        child: Container(
                          height: 28,
                          padding: const EdgeInsets.all(2),
                          decoration: BoxDecoration(
                            color: const Color(0xFF0F1726),
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: kAccentAmber.withOpacity(0.35)),
                          ),
                          child: Row(
                            children: _intervals.map((inv) {
                              final bool isSel = _selectedInterval == inv;
                              return Expanded(
                                child: InkWell(
                                  onTap: () {
                                    HapticFeedback.selectionClick();
                                    // Smart Range coordination for selected interval
                                    String targetRange = _selectedRange;
                                    if (inv == '1m') {
                                      targetRange = '1D';
                                    } else if (inv == '5m') {
                                      if (targetRange != '1D' && targetRange != '5D') {
                                        targetRange = '1D';
                                      }
                                    } else if (inv == '15m') {
                                      if (targetRange != '5D' && targetRange != '1D') {
                                        targetRange = '5D';
                                      }
                                    } else if (inv == '1h') {
                                      if (targetRange == '1D' || targetRange == '5D') {
                                        targetRange = '1M';
                                      }
                                    } else if (inv == '1D') {
                                      if (targetRange == '1D' || targetRange == '5D') {
                                        targetRange = '1Y';
                                      }
                                    }
                                    _fetchChartData(targetRange, inv);
                                  },
                                  borderRadius: BorderRadius.circular(4),
                                  child: Container(
                                    alignment: Alignment.center,
                                    decoration: BoxDecoration(
                                      color: isSel ? kAccentAmber.withOpacity(0.25) : Colors.transparent,
                                      borderRadius: BorderRadius.circular(4),
                                      border: isSel ? Border.all(color: kAccentAmber.withOpacity(0.5)) : null,
                                    ),
                                    child: Text(
                                      inv,
                                      style: GoogleFonts.robotoMono(
                                        color: isSel ? kAccentAmber : kTextMuted,
                                        fontSize: 8.5,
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
                const SizedBox(height: 6),

                // TradingView Quick Zoom & Scale Toolbar
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          _buildZoomButton("+ ZOOM", () {
                            setState(() {
                              _zoomLevel = (_zoomLevel * 1.35).clamp(0.35, 3.5);
                            });
                          }),
                          const SizedBox(width: 4),
                          _buildZoomButton("- ZOOM", () {
                            setState(() {
                              _zoomLevel = (_zoomLevel / 1.35).clamp(0.35, 3.5);
                            });
                          }),
                          const SizedBox(width: 4),
                          _buildZoomButton("↕ Y-SCALE", () {
                            setState(() {
                              _verticalScale = _verticalScale == 1.0 ? 1.4 : 1.0;
                            });
                          }),
                          const SizedBox(width: 4),
                          _buildZoomButton("RESET ↺", () {
                            setState(() {
                              _zoomLevel = 1.0;
                              _scrollOffset = 0.0;
                              _verticalScale = 1.0;
                              _scrubIndex = null;
                            });
                          }),
                        ],
                      ),
                      const Text(
                        "Drag Chart/Axis to Stretch",
                        style: TextStyle(color: Color(0xFF6B7A99), fontSize: 7.5),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 4),

                // CHART CANVAS WITH TRADINGVIEW GESTURES & ENHANCED VOLUME PANEL
                Expanded(
                  child: Container(
                    margin: const EdgeInsets.symmetric(horizontal: 14),
                    decoration: BoxDecoration(
                      color: const Color(0xFF131722),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: const Color(0xFF2A2E39)),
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
                            : LayoutBuilder(
                                builder: (context, boxConstraints) {
                                  final double boxW = boxConstraints.maxWidth;
                                  final double rightAxisBoundary = max(260.0, boxW - 58.0);
                                  final double plotW = boxW - 58.0;

                                  return Column(
                                    children: [
                                      _buildTradingViewOhlcvHud(),
                                      Expanded(
                                        child: GestureDetector(
                                          behavior: HitTestBehavior.opaque,
                                          onDoubleTap: () {
                                            HapticFeedback.selectionClick();
                                            setState(() {
                                              _zoomLevel = 1.0;
                                              _scrollOffset = 0.0;
                                              _verticalScale = 1.0;
                                              _scrubIndex = null;
                                            });
                                          },
                                          onScaleStart: (details) {
                                            _baseZoom = _zoomLevel;
                                            _baseScrollOffset = _scrollOffset;
                                            _baseVerticalScale = _verticalScale;
                                          },
                                          onScaleUpdate: (details) {
                                            if (details.pointerCount == 2) {
                                              // Pinch to zoom / stretch / compress horizontally
                                              setState(() {
                                                _zoomLevel = (_baseZoom * details.scale).clamp(0.4, 3.2);
                                              });
                                            } else if (details.pointerCount == 1) {
                                              final double deltaX = details.focalPointDelta.dx;
                                              final double deltaY = details.focalPointDelta.dy;

                                              // If dragging near the right edge (price scale Y-axis): stretch vertical scale!
                                              if (details.localFocalPoint.dx >= rightAxisBoundary) {
                                                setState(() {
                                                  _verticalScale = (_verticalScale - (deltaY * 0.015)).clamp(0.5, 3.0);
                                                });
                                              } else if (deltaX.abs() > 1.2) {
                                                // Pan horizontally through time
                                                final double maxPan = max(600.0, _candles.length * 9.0 * _zoomLevel);
                                                setState(() {
                                                  _scrollOffset = (_scrollOffset + deltaX).clamp(-maxPan, 160.0);
                                                });
                                              } else {
                                                _handleScrub(details.localFocalPoint.dx, details.localFocalPoint.dy, plotW);
                                              }
                                            }
                                          },
                                          onTapDown: (details) => _handleScrub(details.localPosition.dx, details.localPosition.dy, plotW),
                                          onTapUp: (_) => setState(() => _scrubIndex = null),
                                          onLongPressStart: (details) => _handleScrub(details.localPosition.dx, details.localPosition.dy, plotW),
                                          onLongPressMoveUpdate: (details) => _handleScrub(details.localPosition.dx, details.localPosition.dy, plotW),
                                          onLongPressEnd: (_) => setState(() => _scrubIndex = null),
                                          child: ClipRRect(
                                            borderRadius: const BorderRadius.vertical(bottom: Radius.circular(10)),
                                            child: CustomPaint(
                                              size: const Size(double.infinity, double.infinity),
                                              painter: UsStockChartPainter(
                                                candles: _candles,
                                                isCandleMode: _isCandleMode,
                                                scrubIndex: _scrubIndex,
                                                accentColor: trendColor,
                                                zoomLevel: _zoomLevel,
                                                scrollOffset: _scrollOffset,
                                                verticalScale: _verticalScale,
                                                showVwap: _showVwap,
                                                showEma9: _showEma9,
                                                showEma20: _showEma20,
                                                livePrice: _livePrice,
                                                prevClose: (widget.stock['prev_close'] as num?)?.toDouble() ?? _livePrice,
                                                selectedRange: _selectedRange,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  );
                                },
                              ),
                  ),
                ),
                const SizedBox(height: 8),

                // 💼 PAPER TRADING ACTION HUB
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  child: _buildPaperTradingActionHub(symbol, name),
                ),
                const SizedBox(height: 6),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildIndicatorChip(String label, bool isEnabled, Color color, VoidCallback onTap) {
    return InkWell(
      onTap: () {
        HapticFeedback.selectionClick();
        onTap();
      },
      borderRadius: BorderRadius.circular(4),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        decoration: BoxDecoration(
          color: isEnabled ? color.withOpacity(0.18) : Colors.transparent,
          borderRadius: BorderRadius.circular(4),
          border: Border.all(color: isEnabled ? color : Colors.white24),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 5,
              height: 5,
              decoration: BoxDecoration(
                color: isEnabled ? color : Colors.white30,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 4),
            Text(
              label,
              style: TextStyle(
                color: isEnabled ? color : Colors.white60,
                fontSize: 8,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildZoomButton(String label, VoidCallback onTap) {
    return InkWell(
      onTap: () {
        HapticFeedback.selectionClick();
        onTap();
      },
      borderRadius: BorderRadius.circular(4),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
        decoration: BoxDecoration(
          color: const Color(0xFF131B2A),
          borderRadius: BorderRadius.circular(4),
          border: Border.all(color: Colors.white24),
        ),
        child: Text(
          label,
          style: GoogleFonts.robotoMono(
            color: Colors.white70,
            fontSize: 7.5,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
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

  Widget _buildTradingViewOhlcvHud() {
    final UsCandlePoint? c = (_scrubIndex != null && _scrubIndex! < _candles.length)
        ? _candles[_scrubIndex!]
        : (_candles.isNotEmpty ? _candles.last : null);

    if (c == null) return const SizedBox.shrink();

    final bool isUp = c.close >= c.open;
    final Color barColor = isUp ? const Color(0xFF089981) : const Color(0xFFF23645);
    final double diff = c.close - c.open;
    final double diffPct = c.open > 0 ? (diff / c.open) * 100 : 0.0;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3.5),
      decoration: const BoxDecoration(
        color: Color(0xFF131722),
        border: Border(bottom: BorderSide(color: Color(0xFF2A2E39), width: 0.8)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              _buildOhlcStat("O", c.open.toStringAsFixed(2), barColor),
              const SizedBox(width: 7),
              _buildOhlcStat("H", c.high.toStringAsFixed(2), barColor),
              const SizedBox(width: 7),
              _buildOhlcStat("L", c.low.toStringAsFixed(2), barColor),
              const SizedBox(width: 7),
              _buildOhlcStat("C", c.close.toStringAsFixed(2), barColor),
              const SizedBox(width: 7),
              Text(
                "Vol ${UsStockChartPainter.formatCompactVol(c.volume)}",
                style: const TextStyle(
                  color: Color(0xFF787B86),
                  fontSize: 8.5,
                  fontFamily: 'monospace',
                ),
              ),
            ],
          ),
          Text(
            "${isUp ? '+' : ''}${diff.toStringAsFixed(2)} (${diffPct.toStringAsFixed(2)}%)",
            style: GoogleFonts.robotoMono(
              color: barColor,
              fontSize: 9.0,
              fontWeight: FontWeight.w900,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildOhlcStat(String label, String val, Color col) {
    return RichText(
      text: TextSpan(
        children: [
          TextSpan(
            text: "$label ",
            style: const TextStyle(
              color: Color(0xFF787B86),
              fontSize: 8.5,
              fontWeight: FontWeight.bold,
            ),
          ),
          TextSpan(
            text: val,
            style: GoogleFonts.robotoMono(
              color: col,
              fontSize: 8.5,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  void _handleScrub(double localX, [double? localY, double? explicitPlotWidth]) {
    if (_candles.isEmpty) return;
    const double rightScaleWidth = 58.0;
    const double defaultRightBlank = 35.0;
    double plotWidth = explicitPlotWidth ?? 0.0;
    if (plotWidth <= 0) {
      final renderBox = context.findRenderObject() as RenderBox?;
      final double totalW = (renderBox?.size.width ?? 360.0) - 28.0;
      plotWidth = totalW - rightScaleWidth;
    }
    if (plotWidth <= 0) return;

    final int targetFitCount = _candles.length <= 75 ? _candles.length : 65;
    final double baseSlotWidth = (plotWidth - 30.0) / max(20, targetFitCount);
    final double slotWidth = max(2.5, baseSlotWidth * _zoomLevel);
    final double latestCandleX = (plotWidth - defaultRightBlank) + _scrollOffset;

    int? bestIndex;
    double minDistance = double.infinity;

    for (int i = 0; i < _candles.length; i++) {
      final double x = latestCandleX - ((_candles.length - 1 - i) * slotWidth);
      final double dist = (x - localX).abs();
      if (dist < minDistance) {
        minDistance = dist;
        bestIndex = i;
      }
    }

    if (bestIndex != null && _scrubIndex != bestIndex) {
      HapticFeedback.selectionClick();
      setState(() {
        _scrubIndex = bestIndex;
      });
    }
  }
}

// ---------------- MATHEMATICAL INDICATOR FUNCTIONS ----------------
List<double?> calculateVwap(List<UsCandlePoint> candles) {
  List<double?> vwap = [];
  double cumVol = 0.0;
  double cumTypVol = 0.0;
  int lastDay = -1;

  for (final c in candles) {
    if (c.timestamp.day != lastDay) {
      cumVol = 0.0;
      cumTypVol = 0.0;
      lastDay = c.timestamp.day;
    }

    final double vol = c.volume > 0 ? c.volume : 1000.0;
    final typ = (c.high + c.low + c.close) / 3.0;
    cumVol += vol;
    cumTypVol += typ * vol;
    vwap.add(cumTypVol / cumVol);
  }
  return vwap;
}

List<double?> calculateEma(List<UsCandlePoint> candles, int period) {
  List<double?> ema = List.filled(candles.length, null);
  if (candles.length < period) return ema;

  double sum = 0.0;
  for (int i = 0; i < period; i++) {
    sum += candles[i].close;
  }
  double prevEma = sum / period;
  ema[period - 1] = prevEma;

  final multiplier = 2.0 / (period + 1.0);
  for (int i = period; i < candles.length; i++) {
    prevEma = (candles[i].close - prevEma) * multiplier + prevEma;
    ema[i] = prevEma;
  }
  return ema;
}

List<double> calculateVolumeSma(List<UsCandlePoint> candles, int period) {
  List<double> sma = [];
  double runningSum = 0.0;

  for (int i = 0; i < candles.length; i++) {
    runningSum += candles[i].volume;
    if (i >= period) {
      runningSum -= candles[i - period].volume;
      sma.add(runningSum / period);
    } else {
      sma.add(runningSum / (i + 1));
    }
  }
  return sma;
}

// ---------------- ADVANCED TRADINGVIEW PAINTER WITH INDICATORS & ENHANCED VOLUME ----------------
class UsStockChartPainter extends CustomPainter {
  final List<UsCandlePoint> candles;
  final bool isCandleMode;
  final int? scrubIndex;
  final Color accentColor;
  final double zoomLevel;
  final double scrollOffset;
  final double verticalScale;
  final bool showVwap;
  final bool showEma9;
  final bool showEma20;
  final double livePrice;
  final double prevClose;
  final String selectedRange;

  UsStockChartPainter({
    required this.candles,
    required this.isCandleMode,
    required this.scrubIndex,
    required this.accentColor,
    required this.zoomLevel,
    required this.scrollOffset,
    required this.verticalScale,
    required this.showVwap,
    required this.showEma9,
    required this.showEma20,
    required this.livePrice,
    required this.prevClose,
    this.selectedRange = '1D',
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (candles.isEmpty) return;

    const double rightScaleWidth = 58.0;
    const double timeScaleHeight = 22.0;
    final double volumePanelHeight = (size.height * 0.12).clamp(38.0, 50.0);
    final double chartWidth = size.width - rightScaleWidth;
    final double priceChartHeight = size.height - timeScaleHeight - volumePanelHeight - 6.0;
    final double volumeTopY = priceChartHeight + 4.0;
    final double volumeBottomY = volumeTopY + volumePanelHeight;
    final double timeScaleTopY = volumeBottomY + 2.0;

    // Authentic TradingView Colors
    const Color tvBg = Color(0xFF131722);
    const Color tvBorder = Color(0xFF2A2E39);
    const Color tvGrid = Color(0xFF1E222D);
    const Color tvGreen = Color(0xFF089981); // TradingView Pine Green
    const Color tvRed = Color(0xFFF23645);   // TradingView Carmine Red
    const Color tvMutedText = Color(0xFF787B86);

    // Canvas Background
    canvas.drawRect(Rect.fromLTWH(0, 0, size.width, size.height), Paint()..color = tvBg);

    // Panel Dividers
    final borderPaint = Paint()..color = tvBorder..strokeWidth = 1.0;
    canvas.drawLine(Offset(chartWidth, 0), Offset(chartWidth, size.height), borderPaint);
    canvas.drawLine(Offset(0, volumeTopY), Offset(size.width, volumeTopY), borderPaint);
    canvas.drawLine(Offset(0, timeScaleTopY), Offset(size.width, timeScaleTopY), borderPaint);

    final int totalCount = candles.length;

    // RESPONSIVE CANDLE FIT: Automatically fits ~65-75 candles across the screen at zoom 1.0
    final int targetFitCount = totalCount <= 75 ? totalCount : 65;
    final double baseSlotWidth = (chartWidth - 30.0) / max(20, targetFitCount);
    final double slotWidth = max(2.5, baseSlotWidth * zoomLevel);
    final double candleBodyWidth = max(1.5, slotWidth * 0.72);
    const double defaultRightBlank = 35.0;
    final double latestCandleX = (chartWidth - defaultRightBlank) + scrollOffset;

    double getCandleX(int i) {
      return latestCandleX - ((totalCount - 1 - i) * slotWidth);
    }

    // Determine visible indices inside chart
    final List<int> visibleIndices = [];
    for (int i = 0; i < totalCount; i++) {
      final double x = getCandleX(i);
      if (x >= -slotWidth && x <= chartWidth + slotWidth) {
        visibleIndices.add(i);
      }
    }

    if (visibleIndices.isEmpty) {
      for (int i = max(0, totalCount - 25); i < totalCount; i++) {
        visibleIndices.add(i);
      }
    }

    // Dynamic Price Range
    double rawMaxP = visibleIndices.map((i) => candles[i].high).reduce(max);
    double rawMinP = visibleIndices.map((i) => candles[i].low).reduce(min);
    if (livePrice > 0) {
      rawMaxP = max(rawMaxP, livePrice);
      rawMinP = min(rawMinP, livePrice);
    }
    if (rawMaxP == rawMinP) {
      rawMaxP += 1.0;
      rawMinP -= 1.0;
    }

    final double midP = (rawMaxP + rawMinP) / 2.0;
    final double span = rawMaxP - rawMinP;
    final double vertPadding = span * 0.08;
    final double halfSpan = ((span / 2.0) + vertPadding) / verticalScale;
    final double maxP = midP + halfSpan;
    final double minP = midP - halfSpan;
    final double priceRange = max(0.001, maxP - minP);

    double getPriceY(double p) {
      return priceChartHeight - (((p - minP) / priceRange) * priceChartHeight);
    }

    // Indicators for entire series
    final List<double?> vwapSeries = showVwap ? calculateVwap(candles) : [];
    final List<double?> ema9Series = showEma9 ? calculateEma(candles, 9) : [];
    final List<double?> ema20Series = showEma20 ? calculateEma(candles, 20) : [];

    // Subtle Horizontal Price Grid & Right Axis Ticks
    final int numYGrid = (priceChartHeight / 55.0).clamp(3, 7).round();
    for (int step = 0; step <= numYGrid; step++) {
      final double ratio = step / numYGrid;
      final double pVal = minP + (priceRange * ratio);
      final double y = getPriceY(pVal);

      if (y >= 4 && y <= priceChartHeight - 2) {
        _drawDottedLine(canvas, 0, chartWidth, y, tvGrid);
        _drawText(
          canvas,
          pVal.toStringAsFixed(2),
          Offset(chartWidth + 5.0, y - 5.5),
          const TextStyle(color: tvMutedText, fontSize: 8.5, fontFamily: 'monospace'),
        );
      }
    }

    // CLIP CANVAS TO PRICE CHART PANEL (Prevents indicator or wick bleed)
    canvas.save();
    canvas.clipRect(Rect.fromLTWH(0, 0, chartWidth, priceChartHeight));

    // DRAW CANDLESTICKS OR AREA LINE
    if (isCandleMode) {
      for (final i in visibleIndices) {
        final c = candles[i];
        final double x = getCandleX(i);
        final bool isUp = c.close >= c.open;
        final Color col = isUp ? tvGreen : tvRed;

        final double yOpen = getPriceY(c.open);
        final double yClose = getPriceY(c.close);
        final double yHigh = getPriceY(c.high);
        final double yLow = getPriceY(c.low);

        // Wick
        final wickPaint = Paint()
          ..color = col
          ..strokeWidth = 1.2;
        canvas.drawLine(Offset(x, yHigh), Offset(x, yLow), wickPaint);

        // Body
        final double top = min(yOpen, yClose);
        final double bot = max(yOpen, yClose);
        final double h = max(1.5, bot - top);
        final bodyRect = Rect.fromLTWH(x - (candleBodyWidth / 2), top, candleBodyWidth, h);
        canvas.drawRect(bodyRect, Paint()..color = col);
      }
    } else {
      // Neon Area Line
      final path = Path();
      final fillPath = Path();
      bool started = false;
      double firstX = 0.0;
      double lastX = 0.0;

      for (final i in visibleIndices) {
        final c = candles[i];
        final double x = getCandleX(i);
        final double y = getPriceY(c.close);

        if (!started) {
          path.moveTo(x, y);
          fillPath.moveTo(x, priceChartHeight);
          fillPath.lineTo(x, y);
          firstX = x;
          started = true;
        } else {
          path.lineTo(x, y);
          fillPath.lineTo(x, y);
        }
        lastX = x;
      }

      if (started) {
        fillPath.lineTo(lastX, priceChartHeight);
        fillPath.close();

        final bool isBull = candles.last.close >= candles.first.close;
        final Color lineCol = isBull ? tvGreen : tvRed;

        final fillPaint = Paint()
          ..shader = LinearGradient(
            colors: [lineCol.withOpacity(0.35), lineCol.withOpacity(0.01)],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ).createShader(Rect.fromLTWH(0, 0, chartWidth, priceChartHeight));

        canvas.drawPath(fillPath, fillPaint);

        final linePaint = Paint()
          ..color = lineCol
          ..strokeWidth = 1.8
          ..style = PaintingStyle.stroke;
        canvas.drawPath(path, linePaint);
      }
    }

    // DRAW INDICATORS (VWAP, EMA 9, EMA 20)
    if (showVwap && vwapSeries.isNotEmpty) {
      _drawIndicatorSeries(canvas, chartWidth, getCandleX, getPriceY, vwapSeries, slotWidth, const Color(0xFFFFB703), 1.6);
    }
    if (showEma9 && ema9Series.isNotEmpty) {
      _drawIndicatorSeries(canvas, chartWidth, getCandleX, getPriceY, ema9Series, slotWidth, const Color(0xFF00E5FF), 1.5);
    }
    if (showEma20 && ema20Series.isNotEmpty) {
      _drawIndicatorSeries(canvas, chartWidth, getCandleX, getPriceY, ema20Series, slotWidth, const Color(0xFFB388FF), 1.5);
    }

    canvas.restore(); // End price chart clipping

    // DRAW CURRENT PRICE DASHED LINE & LIVE PRICE BADGE (TRADINGVIEW SIGNATURE)
    final double displayP = livePrice > 0 ? livePrice : (candles.isNotEmpty ? candles.last.close : 0.0);
    if (displayP > 0) {
      final double currentY = getPriceY(displayP).clamp(2.0, priceChartHeight - 2.0);
      final bool isBullish = displayP >= prevClose;
      final Color curColor = isBullish ? tvGreen : tvRed;

      // 1. Dashed line cutting across entire chart & right blank space
      _drawDashedHorizontalLine(canvas, 0, chartWidth, currentY, curColor.withOpacity(0.85));

      // 2. Pulsing / Glowing live dot at latest candle
      canvas.drawCircle(Offset(latestCandleX, currentY), 3.0, Paint()..color = curColor);
      canvas.drawCircle(
        Offset(latestCandleX, currentY),
        6.5,
        Paint()
          ..color = curColor.withOpacity(0.35)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5,
      );

      // 3. Live Price Badge on Right Y-Axis Scale
      final double badgeH = 17.0;
      final double badgeTop = (currentY - (badgeH / 2)).clamp(2.0, priceChartHeight - badgeH);
      final badgeRect = RRect.fromRectAndRadius(
        Rect.fromLTWH(chartWidth + 1.5, badgeTop, rightScaleWidth - 3.0, badgeH),
        const Radius.circular(3.0),
      );
      canvas.drawRRect(badgeRect, Paint()..color = curColor);

      _drawText(
        canvas,
        displayP.toStringAsFixed(2),
        Offset(chartWidth + 5.0, badgeTop + 2.5),
        const TextStyle(color: Colors.white, fontSize: 9.0, fontWeight: FontWeight.w900, fontFamily: 'monospace'),
      );
    }

    // VOLUME SUB-PANEL
    double maxVol = 1.0;
    for (final i in visibleIndices) {
      if (candles[i].volume > maxVol) maxVol = candles[i].volume;
    }

    canvas.save();
    canvas.clipRect(Rect.fromLTWH(0, volumeTopY, chartWidth, volumePanelHeight));

    for (final i in visibleIndices) {
      final c = candles[i];
      final double x = getCandleX(i);
      final double barH = (c.volume / maxVol) * (volumePanelHeight - 6.0);
      final double y = volumeBottomY - barH;
      final bool isUp = c.close >= c.open;
      final Color volCol = (isUp ? tvGreen : tvRed).withOpacity(0.40);

      canvas.drawRect(
        Rect.fromLTWH(x - (candleBodyWidth / 2), y, candleBodyWidth, barH),
        Paint()..color = volCol,
      );
    }

    // Volume SMA 14
    final List<double> volSma = calculateVolumeSma(candles, 14);
    if (volSma.isNotEmpty && maxVol > 0) {
      final volSmaPath = Path();
      bool started = false;
      for (final i in visibleIndices) {
        if (i < volSma.length) {
          final double x = getCandleX(i);
          final double barH = (volSma[i] / maxVol) * (volumePanelHeight - 6.0);
          final double y = volumeBottomY - barH;
          if (!started) {
            volSmaPath.moveTo(x, y);
            started = true;
          } else {
            volSmaPath.lineTo(x, y);
          }
        }
      }
      if (started) {
        canvas.drawPath(
          volSmaPath,
          Paint()
            ..color = const Color(0xFF00E5FF).withOpacity(0.55) // Cyan tone for volume trend
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.2,
        );
      }
    }
    canvas.restore(); // End volume clipping

    // Volume Metric on right axis
    _drawText(
      canvas,
      formatCompactVol(maxVol),
      Offset(chartWidth + 5.0, volumeTopY + 3.0),
      const TextStyle(color: tvMutedText, fontSize: 7.5, fontWeight: FontWeight.bold),
    );

    // TIME SCALE (BOTTOM X-AXIS)
    final int stepInterval = max(1, (visibleIndices.length / 5).round());
    for (int k = 0; k < visibleIndices.length; k += stepInterval) {
      final int i = visibleIndices[k];
      final double x = getCandleX(i);
      if (x >= 20 && x <= chartWidth - 25) {
        _drawDottedLine(canvas, x, x, priceChartHeight, tvGrid, vertical: true);
        final String timeStr = _formatCandleTime(candles[i].timestamp, selectedRange);
        _drawText(
          canvas,
          timeStr,
          Offset(x - 14.0, timeScaleTopY + 4.0),
          const TextStyle(color: tvMutedText, fontSize: 8.0, fontWeight: FontWeight.w600),
        );
      }
    }

    // CROSSHAIR & SCRUBBING
    if (scrubIndex != null && scrubIndex! < totalCount) {
      final double scrubCandleX = getCandleX(scrubIndex!);
      final UsCandlePoint sc = candles[scrubIndex!];
      final double scrubY = getPriceY(sc.close).clamp(0.0, priceChartHeight);

      final crossPaint = Paint()
        ..color = const Color(0xFF9598A1)
        ..strokeWidth = 0.9;

      _drawDashedLine(canvas, Offset(scrubCandleX, 0), Offset(scrubCandleX, size.height), crossPaint);
      _drawDashedLine(canvas, Offset(0, scrubY), Offset(chartWidth, scrubY), crossPaint);

      // Bottom time badge
      final String timeBadgeStr = _formatFullCandleTime(sc.timestamp);
      final timeBadgeRect = RRect.fromRectAndRadius(
        Rect.fromLTWH(scrubCandleX - 22, timeScaleTopY + 2, 44, 16),
        const Radius.circular(3),
      );
      canvas.drawRRect(timeBadgeRect, Paint()..color = const Color(0xFF2A2E39));
      _drawText(
        canvas,
        timeBadgeStr,
        Offset(scrubCandleX - 18, timeScaleTopY + 4.5),
        const TextStyle(color: Colors.white, fontSize: 8.0, fontWeight: FontWeight.bold),
      );

      // Right price badge
      final priceBadgeRect = RRect.fromRectAndRadius(
        Rect.fromLTWH(chartWidth + 1.5, scrubY - 8.5, rightScaleWidth - 3.0, 17),
        const Radius.circular(3),
      );
      canvas.drawRRect(priceBadgeRect, Paint()..color = const Color(0xFF2A2E39));
      _drawText(
        canvas,
        sc.close.toStringAsFixed(2),
        Offset(chartWidth + 5.0, scrubY - 6.0),
        const TextStyle(color: Colors.white, fontSize: 9.0, fontWeight: FontWeight.bold, fontFamily: 'monospace'),
      );
    }
  }

  static String formatCompactVol(double v) {
    if (v >= 1e9) return "${(v / 1e9).toStringAsFixed(1)}B";
    if (v >= 1e6) return "${(v / 1e6).toStringAsFixed(1)}M";
    if (v >= 1e3) return "${(v / 1e3).toStringAsFixed(0)}K";
    return v.toStringAsFixed(0);
  }

  static String _formatCandleTime(DateTime dt, String range) {
    if (range == '1D') {
      final h = dt.hour.toString().padLeft(2, '0');
      final m = dt.minute.toString().padLeft(2, '0');
      return "$h:$m";
    } else {
      const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
      final mName = months[(dt.month - 1).clamp(0, 11)];
      final h = dt.hour.toString().padLeft(2, '0');
      final m = dt.minute.toString().padLeft(2, '0');
      if (range == '5D') {
        return "${dt.day} $mName $h:$m";
      }
      return "${dt.day} $mName";
    }
  }

  static String _formatFullCandleTime(DateTime dt) {
    final h = dt.hour.toString().padLeft(2, '0');
    final m = dt.minute.toString().padLeft(2, '0');
    return "$h:$m";
  }

  void _drawDottedLine(
    Canvas canvas,
    double startX,
    double endX,
    double y,
    Color color, {
    bool vertical = false,
  }) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 0.8;

    if (vertical) {
      const double dotSpace = 4.0;
      double curY = 0;
      while (curY < y) {
        canvas.drawCircle(Offset(startX, curY), 0.7, paint);
        curY += dotSpace;
      }
    } else {
      const double dotSpace = 4.0;
      double curX = startX;
      while (curX < endX) {
        canvas.drawCircle(Offset(curX, y), 0.7, paint);
        curX += dotSpace;
      }
    }
  }

  void _drawDashedHorizontalLine(
    Canvas canvas,
    double startX,
    double endX,
    double y,
    Color color, {
    double dashWidth = 4.0,
    double dashSpace = 3.0,
    double strokeWidth = 1.0,
  }) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = strokeWidth;

    double curX = startX;
    while (curX < endX) {
      final double nextX = min(curX + dashWidth, endX);
      canvas.drawLine(Offset(curX, y), Offset(nextX, y), paint);
      curX += dashWidth + dashSpace;
    }
  }

  void _drawDashedLine(Canvas canvas, Offset p1, Offset p2, Paint paint) {
    const double dashWidth = 3.5;
    const double dashSpace = 2.5;
    final double dx = p2.dx - p1.dx;
    final double dy = p2.dy - p1.dy;
    final double distance = sqrt(dx * dx + dy * dy);
    if (distance <= 0) return;

    double curDist = 0;
    while (curDist < distance) {
      final double curX = p1.dx + (curDist / distance) * dx;
      final double curY = p1.dy + (curDist / distance) * dy;
      final double endDist = min(curDist + dashWidth, distance);
      final double endX = p1.dx + (endDist / distance) * dx;
      final double endY = p1.dy + (endDist / distance) * dy;
      canvas.drawLine(Offset(curX, curY), Offset(endX, endY), paint);
      curDist += dashWidth + dashSpace;
    }
  }

  void _drawIndicatorSeries(
    Canvas canvas,
    double chartWidth,
    double Function(int) getCandleX,
    double Function(double) getPriceY,
    List<double?> series,
    double slotWidth,
    Color color,
    double strokeWidth,
  ) {
    final path = Path();
    bool started = false;

    for (int i = 0; i < series.length; i++) {
      final val = series[i];
      if (val == null) {
        started = false;
        continue;
      }

      final double x = getCandleX(i);
      if (x < -slotWidth || x > chartWidth + slotWidth) continue;

      final double y = getPriceY(val);

      if (!started) {
        path.moveTo(x, y);
        started = true;
      } else {
        path.lineTo(x, y);
      }
    }

    if (started) {
      final paint = Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.round;
      canvas.drawPath(path, paint);
    }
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
        oldDelegate.scrollOffset != scrollOffset ||
        oldDelegate.verticalScale != verticalScale ||
        oldDelegate.showVwap != showVwap ||
        oldDelegate.showEma9 != showEma9 ||
        oldDelegate.showEma20 != showEma20 ||
        oldDelegate.livePrice != livePrice ||
        oldDelegate.prevClose != prevClose ||
        oldDelegate.selectedRange != selectedRange;
  }
}
