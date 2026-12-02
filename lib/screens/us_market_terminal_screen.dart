import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import '../widgets/us_stock_chart_viewer.dart';

class UsMarketTerminalScreen extends StatefulWidget {
  const UsMarketTerminalScreen({super.key});

  @override
  State<UsMarketTerminalScreen> createState() => _UsMarketTerminalScreenState();
}

class _UsMarketTerminalScreenState extends State<UsMarketTerminalScreen> {
  static const Color kBgDark = Color(0xFF090D16);
  static const Color kCardDark = Color(0xFF131B2A);
  static const Color kBorderSubtle = Color(0xFF1E2B3E);
  static const Color kAccentCyan = Color(0xFF00E5FF);
  static const Color kAccentGreen = Color(0xFF00FF88);
  static const Color kAccentRed = Color(0xFFFF2A6D);
  static const Color kAccentAmber = Color(0xFFFFB703);
  static const Color kTextMuted = Color(0xFF8896AB);

  static const List<String> dataUrls = [
    'https://raw.githubusercontent.com/zxcty54/stock-crypto-tracker/main/assets/data/us_market_screener.json',
    'https://raw.githubusercontent.com/zxcty54/stock-crypto-tracker/main/us_market_screener.json',
    'https://cdn.jsdelivr.net/gh/zxcty54/stock-crypto-tracker@main/assets/data/us_market_screener.json',
    'https://fastly.jsdelivr.net/gh/zxcty54/stock-crypto-tracker@main/assets/data/us_market_screener.json',
  ];

  bool _isLoading = true;
  bool _isSyncing = false;
  String _selectedTab = 'GAINERS';
  String _searchQuery = '';
  final TextEditingController _searchController = TextEditingController();

  Map<String, dynamic> _metadata = {};
  List<dynamic> _indices = [];
  List<dynamic> _gainers = [];
  List<dynamic> _losers = [];
  List<dynamic> _volumeShockers = [];
  List<dynamic> _highs52w = [];
  List<dynamic> _lows52w = [];
  List<dynamic> _mag7 = [];

  final List<Map<String, dynamic>> _tabs = const [
    {'id': 'GAINERS', 'label': 'Top Gainers', 'icon': '🚀'},
    {'id': 'LOSERS', 'label': 'Top Losers', 'icon': '🔻'},
    {'id': 'VOLUME', 'label': 'Volume Shockers', 'icon': '⚡'},
    {'id': '52W_HIGH', 'label': '52W Highs', 'icon': '🎯'},
    {'id': '52W_LOW', 'label': '52W Lows', 'icon': '⚠️'},
    {'id': 'MAG7', 'label': 'Mag 7 Leaders', 'icon': '👑'},
  ];

  @override
  void initState() {
    super.initState();
    _loadDataset();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _populateData(Map<String, dynamic> data) {
    _metadata = Map<String, dynamic>.from(data['metadata'] ?? {});
    _indices = List<dynamic>.from(data['key_indices'] ?? []);
    _gainers = List<dynamic>.from(data['top_gainers'] ?? []);
    _losers = List<dynamic>.from(data['top_losers'] ?? []);
    _volumeShockers = List<dynamic>.from(data['volume_shockers'] ?? []);
    _highs52w = List<dynamic>.from(data['week_52_highs'] ?? []);
    _lows52w = List<dynamic>.from(data['week_52_lows'] ?? []);
    _mag7 = List<dynamic>.from(data['magnificent_seven'] ?? []);
  }

  Future<void> _loadDataset({bool isRefresh = false}) async {
    if (isRefresh) {
      HapticFeedback.lightImpact();
      setState(() => _isSyncing = true);
    }

    // 1. Instant cold-boot from bundled asset
    if (!isRefresh && _indices.isEmpty) {
      try {
        final localJson = await rootBundle
            .loadString('assets/data/us_market_screener.json');
        final dynamic parsed = jsonDecode(localJson);
        if (parsed is Map<String, dynamic> && parsed['key_indices'] != null) {
          if (mounted) {
            setState(() {
              _populateData(parsed);
              _isLoading = false;
            });
          }
        }
      } catch (_) {}
    }

    // 2. Fetch live from Yahoo Finance API directly
    bool fetchedLive = await _fetchLiveYahooFinance();

    // 3. Fallback to remote CDN if Yahoo direct is rate-limited
    if (!fetchedLive) {
      for (final url in dataUrls) {
        try {
          final uri = Uri.parse("$url?t=${DateTime.now().millisecondsSinceEpoch}");
          final response = await http.get(
            uri,
            headers: {
              'Cache-Control': 'no-cache, no-store, must-revalidate',
              'Pragma': 'no-cache',
              'Accept': 'application/json',
            },
          ).timeout(const Duration(seconds: 8));

          if (response.statusCode == 200 && response.body.isNotEmpty) {
            final dynamic parsed = jsonDecode(utf8.decode(response.bodyBytes));
            if (parsed is Map<String, dynamic> && parsed['key_indices'] != null) {
              if (mounted) {
                setState(() {
                  _populateData(parsed);
                  _isSyncing = false;
                  _isLoading = false;
                });
              }
              break;
            }
          }
        } catch (_) {}
      }
    }

    if (mounted) {
      setState(() {
        _isSyncing = false;
        _isLoading = false;
      });

      if (isRefresh) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              '✅ US Market Screener Synced (${_metadata['last_updated'] ?? 'Live'})',
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            backgroundColor: const Color(0xFF00C853),
            duration: const Duration(seconds: 2),
          ),
        );
      }
    }
  }

  Future<bool> _fetchLiveYahooFinance() async {
    try {
      const headers = {
        'User-Agent':
            'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0.0.0 Safari/537.36',
        'Accept': 'application/json',
      };

      // Query Key Indices + Mag 7 quotes
      final quoteUri = Uri.parse(
        'https://query1.finance.yahoo.com/v7/finance/quote?symbols=^GSPC,^IXIC,^DJI,^RUT,^VIX,NVDA,AAPL,MSFT,AMZN,GOOGL,META,TSLA,AMD,AVGO,PLTR,SMCI,ARM,COIN,MSTR,NFLX',
      );
      final resp = await http.get(quoteUri, headers: headers).timeout(const Duration(seconds: 6));

      if (resp.statusCode == 200 && resp.body.isNotEmpty) {
        final data = jsonDecode(resp.body);
        final List quotes = data['quoteResponse']?['result'] ?? [];

        if (quotes.isNotEmpty) {
          final List<dynamic> updatedIndices = [];
          final List<dynamic> updatedMag7 = [];

          for (final q in quotes) {
            final sym = q['symbol']?.toString() ?? '';
            final price = (q['regularMarketPrice'] as num?)?.toDouble() ?? 0.0;
            final chg = (q['regularMarketChange'] as num?)?.toDouble() ?? 0.0;
            final chgPct = (q['regularMarketChangePercent'] as num?)?.toDouble() ?? 0.0;

            if (sym.startsWith('^')) {
              String name = "Index";
              if (sym == '^GSPC') name = "S&P 500";
              if (sym == '^IXIC') name = "Nasdaq";
              if (sym == '^DJI') name = "Dow Jones";
              if (sym == '^RUT') name = "Russell 2000";
              if (sym == '^VIX') name = "CBOE VIX";

              updatedIndices.add({
                'symbol': sym,
                'name': name,
                'price': price,
                'change': chg,
                'change_pct': chgPct,
                'day_high': (q['regularMarketDayHigh'] as num?)?.toDouble() ?? price,
                'day_low': (q['regularMarketDayLow'] as num?)?.toDouble() ?? price,
                'prev_close': (q['regularMarketPreviousClose'] as num?)?.toDouble() ?? price,
              });
            } else if (['NVDA', 'AAPL', 'MSFT', 'AMZN', 'GOOGL', 'META', 'TSLA'].contains(sym)) {
              updatedMag7.add({
                'symbol': sym,
                'name': q['shortName'] ?? sym,
                'price': price,
                'change': chg,
                'change_pct': chgPct,
                'volume': q['regularMarketVolume'] ?? 0,
                'avg_volume': q['averageDailyVolume3Month'] ?? 0,
                'market_cap': q['marketCap'] ?? 0,
                'pe_ratio': q['trailingPE'],
                'fifty_two_high': q['fiftyTwoWeekHigh'] ?? (price * 1.1),
                'fifty_two_low': q['fiftyTwoWeekLow'] ?? (price * 0.9),
                'day_high': q['regularMarketDayHigh'] ?? price,
                'day_low': q['regularMarketDayLow'] ?? price,
                'prev_close': q['regularMarketPreviousClose'] ?? price,
                'sector': 'Mega-Cap Leader',
              });
            }
          }

          if (mounted && updatedIndices.isNotEmpty) {
            setState(() {
              if (updatedIndices.isNotEmpty) _indices = updatedIndices;
              if (updatedMag7.isNotEmpty) _mag7 = updatedMag7;
              _metadata['last_updated'] = "Live • Yahoo Finance";
            });
            return true;
          }
        }
      }
    } catch (_) {}
    return false;
  }

  void _openLiveChart(Map<String, dynamic> stock) {
    HapticFeedback.mediumImpact();
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => FractionallySizedBox(
        heightFactor: 0.88,
        child: UsStockChartViewer(stock: stock),
      ),
    );
  }

  List<dynamic> _getActiveStockList() {
    List<dynamic> baseList;
    switch (_selectedTab) {
      case 'GAINERS':
        baseList = _gainers;
        break;
      case 'LOSERS':
        baseList = _losers;
        break;
      case 'VOLUME':
        baseList = _volumeShockers;
        break;
      case '52W_HIGH':
        baseList = _highs52w;
        break;
      case '52W_LOW':
        baseList = _lows52w;
        break;
      case 'MAG7':
        baseList = _mag7;
        break;
      default:
        baseList = _gainers;
    }

    if (_searchQuery.trim().isEmpty) {
      return baseList;
    }

    final q = _searchQuery.trim().toUpperCase();
    final filtered = baseList.where((item) {
      final s = (item['symbol'] ?? '').toString().toUpperCase();
      final n = (item['name'] ?? '').toString().toUpperCase();
      return s.contains(q) || n.contains(q);
    }).toList();

    return filtered;
  }

  Future<void> _searchTickerDirectly(String ticker) async {
    final sym = ticker.trim().toUpperCase();
    if (sym.isEmpty) return;

    FocusScope.of(context).unfocus();
    setState(() => _isSyncing = true);

    try {
      final uri = Uri.parse(
        'https://query1.finance.yahoo.com/v7/finance/quote?symbols=$sym',
      );
      final resp = await http.get(
        uri,
        headers: {
          'User-Agent':
              'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0.0.0 Safari/537.36',
          'Accept': 'application/json',
        },
      ).timeout(const Duration(seconds: 5));

      if (resp.statusCode == 200 && resp.body.isNotEmpty) {
        final data = jsonDecode(resp.body);
        final q = data['quoteResponse']?['result']?[0];
        if (q != null) {
          final price = (q['regularMarketPrice'] as num?)?.toDouble() ?? 0.0;
          final chg = (q['regularMarketChange'] as num?)?.toDouble() ?? 0.0;
          final chgPct = (q['regularMarketChangePercent'] as num?)?.toDouble() ?? 0.0;

          final stock = {
            'symbol': q['symbol'] ?? sym,
            'name': q['shortName'] ?? q['longName'] ?? sym,
            'price': price,
            'change': chg,
            'change_pct': chgPct,
            'volume': q['regularMarketVolume'] ?? 0,
            'avg_volume': q['averageDailyVolume3Month'] ?? 0,
            'market_cap': q['marketCap'] ?? 0,
            'pe_ratio': q['trailingPE'],
            'fifty_two_high': q['fiftyTwoWeekHigh'] ?? (price * 1.1),
            'fifty_two_low': q['fiftyTwoWeekLow'] ?? (price * 0.9),
            'day_high': q['regularMarketDayHigh'] ?? price,
            'day_low': q['regularMarketDayLow'] ?? price,
            'prev_close': q['regularMarketPreviousClose'] ?? price,
            'sector': q['financialCurrency'] ?? 'US Equity',
          };

          _openLiveChart(stock);
          setState(() => _isSyncing = false);
          return;
        }
      }
    } catch (_) {}

    setState(() => _isSyncing = false);
    // If not found online, open with simulated model
    _openLiveChart({
      'symbol': sym,
      'name': "$sym Stock",
      'price': 150.0,
      'change': 1.5,
      'change_pct': 1.0,
    });
  }

  @override
  Widget build(BuildContext context) {
    final activeList = _getActiveStockList();
    final String marketState = _metadata['market_state'] ?? 'REGULAR';
    final String marketStateLabel = _metadata['market_state_label'] ?? 'Market Open';
    final bool isMarketOpen = marketState == 'REGULAR';
    final Color stateColor = isMarketOpen
        ? kAccentGreen
        : (marketState == 'PRE' || marketState == 'POST' ? kAccentAmber : kAccentRed);

    return Scaffold(
      backgroundColor: kBgDark,
      appBar: AppBar(
        backgroundColor: const Color(0xFF0F1726),
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded,
              color: Colors.white, size: 18),
          onPressed: () => Navigator.pop(context),
        ),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Row(
              children: [
                Text(
                  "US MARKET TERMINAL",
                  style: GoogleFonts.plusJakartaSans(
                    color: Colors.white,
                    fontWeight: FontWeight.w900,
                    fontSize: 13,
                    letterSpacing: 0.5,
                  ),
                ),
                const SizedBox(width: 6),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                  decoration: BoxDecoration(
                    color: stateColor.withOpacity(0.15),
                    borderRadius: BorderRadius.circular(3),
                    border: Border.all(color: stateColor.withOpacity(0.4)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 5,
                        height: 5,
                        decoration: BoxDecoration(
                          color: stateColor,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 3),
                      Text(
                        marketStateLabel.toUpperCase(),
                        style: TextStyle(
                          color: stateColor,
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
            Text(
              "Yahoo Finance Live Feed • NYC 9:30 AM - 4:00 PM EST",
              style: const TextStyle(color: kTextMuted, fontSize: 8.5),
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: _isSyncing
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: kAccentCyan,
                    ),
                  )
                : const Icon(Icons.sync_rounded, color: kAccentCyan, size: 20),
            tooltip: "Refresh Live Quotes",
            onPressed: () => _loadDataset(isRefresh: true),
          ),
        ],
      ),
      body: _isLoading
          ? const Center(
              child: CircularProgressIndicator(
                color: kAccentCyan,
                strokeWidth: 2,
              ),
            )
          : RefreshIndicator(
              color: kAccentCyan,
              backgroundColor: kCardDark,
              onRefresh: () => _loadDataset(isRefresh: true),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 30),
                children: [
                  // 1. Interactive Search Bar
                  _buildSearchBar(),
                  const SizedBox(height: 12),

                  // 2. Key US Indices Ticker Tape
                  if (_indices.isNotEmpty) ...[
                    _buildIndicesCarousel(),
                    const SizedBox(height: 12),
                  ],

                  // 3. Category Filter Tabs (Gainers, Losers, Shockers, 52W High, etc.)
                  _buildCategoryTabs(),
                  const SizedBox(height: 12),

                  // 4. Tab Title & Action Hint
                  _buildSectionHeader(),
                  const SizedBox(height: 8),

                  // 5. Stock Cards List
                  if (activeList.isEmpty)
                    Container(
                      padding: const EdgeInsets.symmetric(vertical: 40),
                      alignment: Alignment.center,
                      child: Column(
                        children: [
                          const Icon(Icons.search_off_rounded, color: kTextMuted, size: 36),
                          const SizedBox(height: 8),
                          Text(
                            "No stocks matching '$_searchQuery'",
                            style: const TextStyle(color: kTextMuted, fontSize: 12),
                          ),
                          const SizedBox(height: 6),
                          OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              side: BorderSide(color: kAccentCyan.withOpacity(0.4)),
                            ),
                            icon: const Icon(Icons.show_chart_rounded, color: kAccentCyan, size: 16),
                            label: Text(
                              "Look up '$_searchQuery' on Yahoo Finance",
                              style: const TextStyle(color: kAccentCyan, fontSize: 11),
                            ),
                            onPressed: () => _searchTickerDirectly(_searchQuery),
                          ),
                        ],
                      ),
                    )
                  else
                    ...activeList.map((stock) => _buildStockCard(stock)),

                  const SizedBox(height: 16),
                  _buildDisclaimerNotice(),
                ],
              ),
            ),
    );
  }

  Widget _buildSearchBar() {
    return Container(
      decoration: BoxDecoration(
        color: kCardDark,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: kBorderSubtle),
      ),
      child: TextField(
        controller: _searchController,
        style: const TextStyle(color: Colors.white, fontSize: 12),
        textInputAction: TextInputAction.search,
        onChanged: (val) {
          setState(() {
            _searchQuery = val;
          });
        },
        onSubmitted: (val) => _searchTickerDirectly(val),
        decoration: InputDecoration(
          hintText: "Search US Tickers (e.g. NVDA, TSLA, PLTR, AMD, COIN)...",
          hintStyle: const TextStyle(color: kTextMuted, fontSize: 11),
          prefixIcon: const Icon(Icons.search_rounded, color: kAccentCyan, size: 18),
          suffixIcon: _searchQuery.isNotEmpty
              ? IconButton(
                  icon: const Icon(Icons.clear_rounded, color: kTextMuted, size: 16),
                  onPressed: () {
                    _searchController.clear();
                    setState(() => _searchQuery = '');
                  },
                )
              : null,
          contentPadding: const EdgeInsets.symmetric(vertical: 10),
          border: InputBorder.none,
        ),
      ),
    );
  }

  Widget _buildIndicesCarousel() {
    return SizedBox(
      height: 72,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: _indices.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (ctx, idx) {
          final item = _indices[idx];
          final String sym = item['symbol'] ?? '';
          final String name = item['name'] ?? sym;
          final double price = (item['price'] as num?)?.toDouble() ?? 0.0;
          final double chg = (item['change'] as num?)?.toDouble() ?? 0.0;
          final double chgPct = (item['change_pct'] as num?)?.toDouble() ?? 0.0;
          final bool isUp = chg >= 0;
          final Color color = isUp ? kAccentGreen : kAccentRed;

          return InkWell(
            onTap: () => _openLiveChart(item),
            borderRadius: BorderRadius.circular(10),
            child: Container(
              width: 135,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: kCardDark,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: color.withOpacity(0.25)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Flexible(
                        child: Text(
                          name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white70,
                            fontSize: 9.5,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      Icon(
                        isUp ? Icons.arrow_drop_up_rounded : Icons.arrow_drop_down_rounded,
                        color: color,
                        size: 16,
                      ),
                    ],
                  ),
                  Text(
                    price.toStringAsFixed(price > 1000 ? 0 : 2),
                    style: GoogleFonts.robotoMono(
                      color: Colors.white,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  Text(
                    "${isUp ? '+' : ''}${chgPct.toStringAsFixed(2)}%",
                    style: GoogleFonts.robotoMono(
                      color: color,
                      fontSize: 9.5,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildCategoryTabs() {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: _tabs.map((tab) {
          final bool isSel = _selectedTab == tab['id'];
          return Padding(
            padding: const EdgeInsets.only(right: 8),
            child: InkWell(
              onTap: () {
                HapticFeedback.selectionClick();
                setState(() {
                  _selectedTab = tab['id'];
                });
              },
              borderRadius: BorderRadius.circular(8),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: isSel ? kAccentCyan.withOpacity(0.18) : kCardDark,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: isSel ? kAccentCyan.withOpacity(0.5) : kBorderSubtle,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(tab['icon'], style: const TextStyle(fontSize: 12)),
                    const SizedBox(width: 5),
                    Text(
                      tab['label'],
                      style: GoogleFonts.plusJakartaSans(
                        color: isSel ? kAccentCyan : Colors.white70,
                        fontSize: 10.5,
                        fontWeight: isSel ? FontWeight.w900 : FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildSectionHeader() {
    String title = "TOP GAINERS TODAY";
    String subtitle = "US stocks with highest intraday percentage expansion";

    if (_selectedTab == 'LOSERS') {
      title = "TOP LOSERS TODAY";
      subtitle = "US stocks under intense intraday distribution & selling pressure";
    } else if (_selectedTab == 'VOLUME') {
      title = "VOLUME SHOCKERS (MOST ACTIVE)";
      subtitle = "Stocks with 2x to 5x+ abnormal volume surge over 3-Month average";
    } else if (_selectedTab == '52W_HIGH') {
      title = "52-WEEK HIGH BREAKOUTS";
      subtitle = "Stocks trading at or within 2% of their 52-week all-time record highs";
    } else if (_selectedTab == '52W_LOW') {
      title = "52-WEEK LOWS (OVERSOLD)";
      subtitle = "Stocks re-testing 52-week trough support levels or breakdowns";
    } else if (_selectedTab == 'MAG7') {
      title = "MAGNIFICENT 7 TECH TITANS";
      subtitle = "Mega-cap US technology giants driving global equity liquidity";
    }

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: GoogleFonts.plusJakartaSans(
                color: Colors.white,
                fontSize: 11,
                fontWeight: FontWeight.w900,
                letterSpacing: 0.4,
              ),
            ),
            Text(
              subtitle,
              style: const TextStyle(color: kTextMuted, fontSize: 8.5),
            ),
          ],
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
          decoration: BoxDecoration(
            color: kAccentCyan.withOpacity(0.12),
            borderRadius: BorderRadius.circular(4),
          ),
          child: const Text(
            "TAP FOR CHART 📈",
            style: TextStyle(
              color: kAccentCyan,
              fontSize: 7.5,
              fontWeight: FontWeight.w900,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildStockCard(dynamic stock) {
    final String symbol = stock['symbol'] ?? '—';
    final String name = stock['name'] ?? symbol;
    final double price = (stock['price'] as num?)?.toDouble() ?? 0.0;
    final double change = (stock['change'] as num?)?.toDouble() ?? 0.0;
    final double changePct = (stock['change_pct'] as num?)?.toDouble() ?? 0.0;
    final bool isUp = change >= 0;
    final Color trendCol = isUp ? kAccentGreen : kAccentRed;

    final String? trigger = stock['trigger'] ?? stock['shock_label'] ?? stock['status'];
    final num? volSurge = stock['vol_surge'];
    final num? mktCap = stock['market_cap'];
    final List<dynamic>? sparkline = stock['sparkline'];

    String formatCap(num? cap) {
      if (cap == null || cap == 0) return "";
      final c = cap.toDouble();
      if (c >= 1e12) return "\$${(c / 1e12).toStringAsFixed(1)}T";
      if (c >= 1e9) return "\$${(c / 1e9).toStringAsFixed(1)}B";
      if (c >= 1e6) return "\$${(c / 1e6).toStringAsFixed(0)}M";
      return "";
    }

    final capStr = formatCap(mktCap);

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: kCardDark,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: kBorderSubtle),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () => _openLiveChart(stock),
          borderRadius: BorderRadius.circular(10),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Top Row: Symbol, Tag, Price & Change
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        Text(
                          symbol,
                          style: GoogleFonts.plusJakartaSans(
                            color: Colors.white,
                            fontSize: 13,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        if (volSurge != null && volSurge >= 1.5) ...[
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                            decoration: BoxDecoration(
                              color: kAccentAmber.withOpacity(0.18),
                              borderRadius: BorderRadius.circular(3),
                            ),
                            child: Text(
                              "⚡ ${volSurge.toStringAsFixed(1)}x Vol",
                              style: const TextStyle(
                                color: kAccentAmber,
                                fontSize: 7.5,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ],
                        if (capStr.isNotEmpty) ...[
                          const SizedBox(width: 6),
                          Text(
                            capStr,
                            style: const TextStyle(color: kTextMuted, fontSize: 8.5),
                          ),
                        ],
                      ],
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          "\$${price.toStringAsFixed(2)}",
                          style: GoogleFonts.robotoMono(
                            color: Colors.white,
                            fontSize: 13,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        Row(
                          children: [
                            Icon(
                              isUp ? Icons.arrow_drop_up_rounded : Icons.arrow_drop_down_rounded,
                              color: trendCol,
                              size: 14,
                            ),
                            Text(
                              "${isUp ? '+' : ''}${changePct.toStringAsFixed(2)}%",
                              style: GoogleFonts.robotoMono(
                                color: trendCol,
                                fontSize: 9.5,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 2),

                // Company Name
                Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: kTextMuted, fontSize: 9.5),
                ),

                if (trigger != null) ...[
                  const SizedBox(height: 6),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3.5),
                    decoration: BoxDecoration(
                      color: const Color(0xFF090D16),
                      borderRadius: BorderRadius.circular(5),
                      border: Border.all(color: Colors.white.withOpacity(0.06)),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.bolt_rounded, color: kAccentAmber, size: 11),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            trigger,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white70,
                              fontSize: 8,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                        const Icon(Icons.chevron_right_rounded, color: kTextMuted, size: 14),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildDisclaimerNotice() {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: const Color(0xFF0D1424),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.white10),
      ),
      child: const Text(
        "Data provided via Yahoo Finance public telemetry. Prices delayed or real-time Cboe BZX depending on US market session. Strictly educational market intelligence; does not constitute investment advice.",
        style: TextStyle(color: Colors.white38, fontSize: 8, height: 1.35),
      ),
    );
  }
}
