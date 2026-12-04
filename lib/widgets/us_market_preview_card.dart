import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import '../screens/us_market_terminal_screen.dart';
import '../services/us_quote_sync_service.dart';

class UsMarketPreviewCard extends StatefulWidget {
  const UsMarketPreviewCard({super.key});

  @override
  State<UsMarketPreviewCard> createState() => _UsMarketPreviewCardState();
}

class _UsMarketPreviewCardState extends State<UsMarketPreviewCard> {
  final UsQuoteSyncService _quoteSync = UsQuoteSyncService();
  String _sp500Str = "S&P 500: Syncing...";
  String _nasdaqStr = "Nasdaq: Syncing...";
  String _topGainerStr = "Market: Live";
  String _marketStatus = "MARKET OPEN";
  Color _statusColor = const Color(0xFF00FF88);
  bool _spIsBull = true;
  bool _nqIsBull = true;

  @override
  void initState() {
    super.initState();
    _computeMarketState();
    _quoteSync.addListener(_onSyncUpdated);
    _loadPreviewStats();
  }

  @override
  void dispose() {
    _quoteSync.removeListener(_onSyncUpdated);
    super.dispose();
  }

  void _onSyncUpdated() {
    if (mounted) {
      _applyLiveQuotes();
    }
  }

  void _computeMarketState() {
    final nowUtc = DateTime.now().toUtc();
    final bool isDst = (nowUtc.month > 3 && nowUtc.month < 11) ||
        (nowUtc.month == 3 && nowUtc.day >= 8) ||
        (nowUtc.month == 11 && nowUtc.day < 7);
    final int tzOffset = isDst ? -4 : -5;
    final nowEst = nowUtc.add(Duration(hours: tzOffset));

    final weekday = nowEst.weekday;
    final totalMinutes = nowEst.hour * 60 + nowEst.minute;

    if (weekday == DateTime.saturday || weekday == DateTime.sunday) {
      _marketStatus = "WEEKEND CLOSED";
      _statusColor = const Color(0xFFFF2A6D);
    } else if (totalMinutes >= 570 && totalMinutes < 960) {
      _marketStatus = "MARKET OPEN";
      _statusColor = const Color(0xFF00FF88);
    } else if (totalMinutes >= 240 && totalMinutes < 570) {
      _marketStatus = "PRE-MARKET";
      _statusColor = const Color(0xFFFFB703);
    } else if (totalMinutes >= 960 && totalMinutes < 1200) {
      _marketStatus = "AFTER-HOURS";
      _statusColor = const Color(0xFFFFB703);
    } else {
      _marketStatus = "MARKET CLOSED";
      _statusColor = const Color(0xFFFF2A6D);
    }
  }

  void _applyLiveQuotes() {
    final sp = _quoteSync.getQuote('^GSPC');
    final nq = _quoteSync.getQuote('^IXIC');

    if (sp != null) {
      _spIsBull = sp.changePct >= 0;
      _sp500Str = "S&P: ${sp.price.toStringAsFixed(0)} (${_spIsBull ? '+' : ''}${sp.changePct.toStringAsFixed(2)}%)";
    }

    if (nq != null) {
      _nqIsBull = nq.changePct >= 0;
      _nasdaqStr = "Nasdaq: ${nq.price.toStringAsFixed(0)} (${_nqIsBull ? '+' : ''}${nq.changePct.toStringAsFixed(2)}%)";
    }

    // Find top gainer from quote cache
    UsStockQuote? topGainer;
    for (final q in _quoteSync.allQuotes.values) {
      if (!q.symbol.startsWith('^') && q.changePct > 0) {
        if (topGainer == null || q.changePct > topGainer.changePct) {
          topGainer = q;
        }
      }
    }

    if (topGainer != null) {
      _topGainerStr = "${topGainer.symbol}: +${topGainer.changePct.toStringAsFixed(1)}% 🚀";
    }

    if (mounted) setState(() {});
  }

  Future<void> _loadPreviewStats() async {
    _computeMarketState();

    // 1. Check if quotes are already cached in sync service
    _applyLiveQuotes();

    // 2. Fetch live quotes for market index preview
    try {
      final quotes = await _quoteSync.fetchBatchQuotes(['^GSPC', '^IXIC', 'NVDA', 'TSLA', 'AAPL']);
      if (mounted && quotes.isNotEmpty) {
        _applyLiveQuotes();
      }
    } catch (_) {}

    // 3. Fallback from local json if still empty
    if (_quoteSync.getQuote('^GSPC') == null) {
      try {
        final jsonStr = await rootBundle.loadString('assets/data/us_market_screener.json');
        final data = jsonDecode(jsonStr);
        final indices = data['key_indices'] as List<dynamic>? ?? [];
        final gainers = data['top_gainers'] as List<dynamic>? ?? [];

        if (mounted) {
          setState(() {
            if (indices.length >= 2) {
              final sp = indices[0];
              final nq = indices[1];
              final double spChg = (sp['change_pct'] as num?)?.toDouble() ?? 0.0;
              final double nqChg = (nq['change_pct'] as num?)?.toDouble() ?? 0.0;
              final String spPrice = (sp['price'] as num?)?.toStringAsFixed(0) ?? '5,983';
              final String nqPrice = (nq['price'] as num?)?.toStringAsFixed(0) ?? '19,081';
              _spIsBull = spChg >= 0;
              _nqIsBull = nqChg >= 0;

              _sp500Str = "S&P: $spPrice (${spChg >= 0 ? '+' : ''}${spChg.toStringAsFixed(2)}%)";
              _nasdaqStr = "Nasdaq: $nqPrice (${nqChg >= 0 ? '+' : ''}${nqChg.toStringAsFixed(2)}%)";
            }
            if (gainers.isNotEmpty) {
              final top = gainers[0];
              _topGainerStr = "${top['symbol'] ?? 'NVDA'}: +${(top['change_pct'] as num?)?.toStringAsFixed(1) ?? '3.5'}% 🚀";
            }
          });
        }
      } catch (_) {}
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14.0, vertical: 5.0),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: () {
            HapticFeedback.selectionClick();
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => const UsMarketTerminalScreen(),
              ),
            );
          },
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF131B2A), Color(0xFF0A101C)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: const Color(0xFF00E5FF).withOpacity(0.35),
                width: 1.0,
              ),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF00E5FF).withOpacity(0.06),
                  blurRadius: 10,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Top Header Row
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            color: const Color(0xFF00E5FF).withOpacity(0.15),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: const Icon(
                            Icons.candlestick_chart_rounded,
                            color: Color(0xFF00E5FF),
                            size: 16,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Text(
                                  "🇺🇸 US MARKET TERMINAL",
                                  style: GoogleFonts.plusJakartaSans(
                                    color: Colors.white,
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w900,
                                    letterSpacing: 0.5,
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 5, vertical: 1),
                                  decoration: BoxDecoration(
                                    color: _statusColor.withOpacity(0.15),
                                    borderRadius: BorderRadius.circular(4),
                                    border: Border.all(
                                        color: _statusColor.withOpacity(0.4)),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Container(
                                        width: 5,
                                        height: 5,
                                        decoration: BoxDecoration(
                                          color: _statusColor,
                                          shape: BoxShape.circle,
                                        ),
                                      ),
                                      const SizedBox(width: 3),
                                      Text(
                                        _marketStatus,
                                        style: TextStyle(
                                          color: _statusColor,
                                          fontSize: 7.5,
                                          fontWeight: FontWeight.w900,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            const Text(
                              "Real-time Screener • Top Gainers, Losers & Interactive OHLC Charts",
                              style: TextStyle(
                                color: Color(0xFF8896AB),
                                fontSize: 8.5,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                    const Icon(
                      Icons.arrow_forward_ios_rounded,
                      color: Color(0xFF00E5FF),
                      size: 13,
                    ),
                  ],
                ),
                const SizedBox(height: 10),

                // 3 telemetry capsules
                Row(
                  children: [
                    Expanded(
                      child: _buildCapsule(
                        label: _sp500Str,
                        isBullish: _spIsBull,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: _buildCapsule(
                        label: _nasdaqStr,
                        isBullish: _nqIsBull,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: _buildCapsule(
                        label: _topGainerStr,
                        isBullish: true,
                        accentColor: const Color(0xFFFFB703),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCapsule({
    required String label,
    required bool isBullish,
    Color? accentColor,
  }) {
    final col = accentColor ??
        (isBullish ? const Color(0xFF00FF88) : const Color(0xFFFF2A6D));
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 5),
      decoration: BoxDecoration(
        color: const Color(0xFF090D16),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: col.withOpacity(0.3)),
      ),
      child: Center(
        child: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: GoogleFonts.robotoMono(
            color: col,
            fontSize: 8,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
    );
  }
}
