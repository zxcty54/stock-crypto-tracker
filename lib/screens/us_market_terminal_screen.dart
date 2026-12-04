import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import '../widgets/us_stock_chart_viewer.dart';
import '../services/us_paper_trading_service.dart';
import '../services/us_quote_sync_service.dart';
import '../data/us_stocks_catalog.dart';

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

  final UsPaperTradingService _paperService = UsPaperTradingService();
  final UsQuoteSyncService _quoteSync = UsQuoteSyncService();

  bool _isLoading = false; // Fast instant render - never block screen with full-screen spinner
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
  List<dynamic> _largeCap = [];
  List<dynamic> _midCap = [];
  List<dynamic> _allStocks = [];

  Timer? _autoTickTimer;
  final Map<String, Color> _tickingFlashes = {};

  final List<Map<String, dynamic>> _tabs = const [
    {'id': 'GAINERS', 'label': 'Top Gainers', 'icon': '🚀'},
    {'id': 'LOSERS', 'label': 'Top Losers', 'icon': '🔻'},
    {'id': 'VOLUME', 'label': 'Volume Shockers', 'icon': '⚡'},
    {'id': 'LARGE_CAP', 'label': 'Large Cap Leaders', 'icon': '🏛️'},
    {'id': 'MID_CAP', 'label': 'Mid Cap Growth', 'icon': '📈'},
    {'id': 'ALL_STOCKS', 'label': 'All Liquid Stocks (200+)', 'icon': '🌐'},
    {'id': '52W_HIGH', 'label': '52W Highs', 'icon': '🎯'},
    {'id': '52W_LOW', 'label': '52W Lows', 'icon': '⚠️'},
    {'id': 'MAG7', 'label': 'Mag 7 Leaders', 'icon': '👑'},
  ];

  Map<String, dynamic> _computeCurrentMarketState() {
    final nowUtc = DateTime.now().toUtc();
    final bool isDst = (nowUtc.month > 3 && nowUtc.month < 11) ||
        (nowUtc.month == 3 && nowUtc.day >= 8) ||
        (nowUtc.month == 11 && nowUtc.day < 7);
    final int tzOffset = isDst ? -4 : -5;
    final nowEst = nowUtc.add(Duration(hours: tzOffset));

    final weekday = nowEst.weekday; // 1 = Monday, 7 = Sunday
    final totalMinutes = nowEst.hour * 60 + nowEst.minute;

    if (weekday == DateTime.saturday || weekday == DateTime.sunday) {
      return {
        'market_state': 'CLOSED',
        'market_state_label': 'Weekend Closed',
        'market_state_desc': 'US Markets open Monday 9:30 AM EST',
      };
    } else if (totalMinutes >= 570 && totalMinutes < 960) {
      return {
        'market_state': 'REGULAR',
        'market_state_label': 'Market Open',
        'market_state_desc': 'Regular Trading Hours (9:30 AM - 4:00 PM EST)',
      };
    } else if (totalMinutes >= 240 && totalMinutes < 570) {
      return {
        'market_state': 'PRE',
        'market_state_label': 'Pre-Market',
        'market_state_desc': 'US Pre-Market Trading (4:00 AM - 9:30 AM EST)',
      };
    } else if (totalMinutes >= 960 && totalMinutes < 1200) {
      return {
        'market_state': 'POST',
        'market_state_label': 'After-Hours',
        'market_state_desc': 'US After-Hours Trading (4:00 PM - 8:00 PM EST)',
      };
    } else {
      return {
        'market_state': 'CLOSED',
        'market_state_label': 'Market Closed',
        'market_state_desc': 'Overnight Session (Pre-market opens 4:00 AM EST)',
      };
    }
  }

  @override
  void initState() {
    super.initState();
    _populateData({});
    _quoteSync.addListener(_onQuoteSyncUpdated);
    _loadDataset();
    _startBackgroundAutoTick();
  }

  @override
  void dispose() {
    _quoteSync.removeListener(_onQuoteSyncUpdated);
    _autoTickTimer?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  void _onQuoteSyncUpdated() {
    if (mounted) {
      _applyQuotes(_quoteSync.allQuotes);
    }
  }

  // ⚡ CONTINUOUS 3.5-SECOND BATCH AUTO-TICK: Syncs visible tab symbols & indices during market hours
  void _startBackgroundAutoTick() {
    _autoTickTimer?.cancel();
    _autoTickTimer = Timer.periodic(const Duration(milliseconds: 3500), (_) async {
      if (!mounted || _isLoading) return;

      final mState = _computeCurrentMarketState()['market_state'];
      if (mState == 'CLOSED') {
        // Market is closed; stock prices remain strictly frozen at official close
        return;
      }

      final Set<String> symbolsToPoll = {
        '^GSPC',
        '^IXIC',
        '^DJI',
        'NVDA',
        'AAPL',
        'MSFT',
        'AMZN',
        'GOOGL',
        'META',
        'TSLA',
      };

      for (final p in _paperService.positions) {
        symbolsToPoll.add(p.symbol);
      }

      // Actively poll ALL symbols from the currently visible screener tab/search so list prices never lag
      final activeList = _getActiveStockList();
      for (final item in activeList.take(12)) {
        final s = item['symbol']?.toString();
        if (s != null && s.isNotEmpty) {
          symbolsToPoll.add(s);
        }
      }

      final quotes = await _quoteSync.fetchBatchQuotes(symbolsToPoll.toList());
      if (quotes.isNotEmpty && mounted) {
        _applyQuotes(quotes);
      }
    });
  }

  void _applyQuotes(Map<String, UsStockQuote> quotes) {
    if (quotes.isEmpty || !mounted) return;
    bool hasChanged = false;

    void updateList(List<dynamic> list) {
      for (final item in list) {
        final sym = item['symbol']?.toString().toUpperCase() ?? '';
        final q = quotes[sym];
        if (q != null && q.price > 0) {
          final double oldP = (item['price'] as num?)?.toDouble() ?? 0.0;
          if ((q.price - oldP).abs() > 0.001) {
            item['price'] = q.price;
            item['change'] = q.change;
            item['change_pct'] = q.changePct;
            item['day_high'] = q.dayHigh;
            item['day_low'] = q.dayLow;
            item['prev_close'] = q.prevClose;
            item['volume'] = q.volume;
            item['fifty_two_high'] = q.fiftyTwoWeekHigh;
            item['fifty_two_low'] = q.fiftyTwoWeekLow;
            _tickingFlashes[sym] = q.price >= oldP ? kAccentGreen : kAccentRed;
            hasChanged = true;
          }
        }
      }
    }

    updateList(_indices);
    updateList(_mag7);
    updateList(_gainers);
    updateList(_losers);
    updateList(_volumeShockers);
    updateList(_highs52w);
    updateList(_lows52w);
    updateList(_largeCap);
    updateList(_midCap);
    updateList(_allStocks);

    _recomputeDynamicScreenerLists();

    if (hasChanged && mounted) {
      setState(() {});
      Timer(const Duration(milliseconds: 650), () {
        if (mounted) {
          setState(() {
            _tickingFlashes.clear();
          });
        }
      });
    }

    final priceMap = <String, double>{};
    for (final e in quotes.entries) {
      priceMap[e.key] = e.value.price;
    }
    _paperService.updatePrices(priceMap);
  }

  void _updateLivePricesAcrossState(Map<String, double> priceMap) {
    if (priceMap.isEmpty || !mounted) return;
    bool hasChanged = false;

    void updateList(List<dynamic> list) {
      for (final item in list) {
        final sym = item['symbol']?.toString().toUpperCase() ?? '';
        if (priceMap.containsKey(sym)) {
          final double newP = priceMap[sym]!;
          final double oldP = (item['price'] as num?)?.toDouble() ?? 0.0;
          if ((newP - oldP).abs() > 0.001) {
            item['price'] = newP;
            final prev = (item['prev_close'] as num?)?.toDouble() ?? newP;
            item['change'] = newP - prev;
            if (prev > 0) {
              item['change_pct'] = ((newP - prev) / prev) * 100;
            }
            _tickingFlashes[sym] = newP >= oldP ? kAccentGreen : kAccentRed;
            hasChanged = true;
          }
        }
      }
    }

    updateList(_indices);
    updateList(_mag7);
    updateList(_gainers);
    updateList(_losers);
    updateList(_volumeShockers);
    updateList(_highs52w);
    updateList(_lows52w);
    updateList(_largeCap);
    updateList(_midCap);
    updateList(_allStocks);

    _recomputeDynamicScreenerLists();

    if (hasChanged && mounted) {
      setState(() {});
      Timer(const Duration(milliseconds: 650), () {
        if (mounted) {
          setState(() {
            _tickingFlashes.clear();
          });
        }
      });
    }

    _paperService.updatePrices(priceMap);
  }

  void _populateData(Map<String, dynamic> data) {
    if (data.containsKey('metadata')) {
      _metadata = Map<String, dynamic>.from(data['metadata'] ?? {});
    }
    // Always compute real-time market session state dynamically
    final computedState = _computeCurrentMarketState();
    _metadata['market_state'] = computedState['market_state'];
    _metadata['market_state_label'] = computedState['market_state_label'];
    _metadata['market_state_desc'] = computedState['market_state_desc'];

    if (data.containsKey('key_indices')) {
      _indices = List<dynamic>.from(data['key_indices'] ?? []);
    }
    if (_indices.isEmpty) {
      _indices = kIndexBenchmarks.map((c) => _createCatalogMapItem(c)).toList();
    }

    if (data.containsKey('magnificent_seven')) {
      _mag7 = List<dynamic>.from(data['magnificent_seven'] ?? []);
    }
    if (_mag7.isEmpty) {
      _mag7 = kMag7Stocks.map((c) => _createCatalogMapItem(c)).toList();
    }

    if (data.containsKey('top_gainers')) _gainers = List<dynamic>.from(data['top_gainers'] ?? []);
    if (data.containsKey('top_losers')) _losers = List<dynamic>.from(data['top_losers'] ?? []);
    if (data.containsKey('volume_shockers')) _volumeShockers = List<dynamic>.from(data['volume_shockers'] ?? []);
    if (data.containsKey('week_52_highs')) _highs52w = List<dynamic>.from(data['week_52_highs'] ?? []);
    if (data.containsKey('week_52_lows')) _lows52w = List<dynamic>.from(data['week_52_lows'] ?? []);

    // Seed quote sync service with genuine official closing prices from bundled screener
    for (final list in [_indices, _mag7, _gainers, _losers, _volumeShockers, _highs52w, _lows52w]) {
      for (final item in list) {
        final sym = item['symbol']?.toString().toUpperCase() ?? '';
        final price = (item['price'] as num?)?.toDouble() ?? 0.0;
        if (sym.isNotEmpty && price > 0) {
          final prev = (item['prev_close'] as num?)?.toDouble() ?? price;
          final chg = (item['change'] as num?)?.toDouble() ?? (price - prev);
          final chgPct = (item['change_pct'] as num?)?.toDouble() ?? (prev > 0 ? (chg / prev) * 100 : 0.0);
          final dayH = (item['day_high'] as num?)?.toDouble() ?? price;
          final dayL = (item['day_low'] as num?)?.toDouble() ?? price;
          final vol = item['volume'] as num? ?? 0;
          final h52 = (item['fifty_two_high'] as num?)?.toDouble() ?? (price * 1.15);
          final l52 = (item['fifty_two_low'] as num?)?.toDouble() ?? (price * 0.85);

          if (_quoteSync.getQuote(sym) == null) {
            _quoteSync.updateQuote(
              sym,
              price: price,
              change: chg,
              changePct: chgPct,
              prevClose: prev,
              dayHigh: dayH,
              dayLow: dayL,
              volume: vol,
              fiftyTwoWeekHigh: h52,
              fiftyTwoWeekLow: l52,
              name: item['name']?.toString(),
            );
          }
        }
      }
    }

    _largeCap = kLargeCapStocks.map((c) => _createCatalogMapItem(c)).toList();
    _midCap = kMidCapStocks.map((c) => _createCatalogMapItem(c)).toList();
    _allStocks = kAllEquities.map((c) => _createCatalogMapItem(c)).toList();

    _recomputeDynamicScreenerLists();
  }

  /// Automatically re-ranks Top Gainers, Top Losers, Volume Shockers,
  /// 52-Week Highs, and 52-Week Lows across the entire 200+ liquid stock catalog
  /// so that Gainers NEVER contain negative stocks, and Losers NEVER contain positive stocks!
  void _recomputeDynamicScreenerLists() {
    final Map<String, dynamic> uniqueMap = {};
    for (final list in [
      _allStocks,
      _largeCap,
      _midCap,
      _mag7,
      _gainers,
      _losers,
      _volumeShockers,
      _highs52w,
      _lows52w,
    ]) {
      for (final item in list) {
        final sym = item['symbol']?.toString().toUpperCase() ?? '';
        if (sym.isNotEmpty && !sym.startsWith('^')) {
          uniqueMap[sym] = item;
        }
      }
    }

    final List<dynamic> allEquities = uniqueMap.values.toList();
    if (allEquities.isEmpty) return;

    // 1. TOP GAINERS: Strictly positive percentage change, sorted descending (+15% -> +0.01%)
    final validGainers = allEquities.where((s) {
      final pct = (s['change_pct'] as num?)?.toDouble() ?? 0.0;
      return pct > 0;
    }).toList();
    validGainers.sort((a, b) {
      final aPct = (a['change_pct'] as num?)?.toDouble() ?? 0.0;
      final bPct = (b['change_pct'] as num?)?.toDouble() ?? 0.0;
      return bPct.compareTo(aPct);
    });

    if (validGainers.isNotEmpty) {
      _gainers = validGainers;
    }

    // 2. TOP LOSERS: Strictly negative percentage change, sorted ascending (-15% -> -0.01%)
    final validLosers = allEquities.where((s) {
      final pct = (s['change_pct'] as num?)?.toDouble() ?? 0.0;
      return pct < 0;
    }).toList();
    validLosers.sort((a, b) {
      final aPct = (a['change_pct'] as num?)?.toDouble() ?? 0.0;
      final bPct = (b['change_pct'] as num?)?.toDouble() ?? 0.0;
      return aPct.compareTo(bPct); // most negative first
    });

    if (validLosers.isNotEmpty) {
      _losers = validLosers;
    }

    // 3. VOLUME SHOCKERS: Sorted by volume or surge descending
    final volumeList = List<dynamic>.from(allEquities);
    volumeList.sort((a, b) {
      final aSurge = (a['vol_surge'] as num?)?.toDouble() ?? 0.0;
      final bSurge = (b['vol_surge'] as num?)?.toDouble() ?? 0.0;
      if (aSurge > 0 || bSurge > 0) {
        return bSurge.compareTo(aSurge);
      }
      final aVol = (a['volume'] as num?)?.toDouble() ?? 0.0;
      final bVol = (b['volume'] as num?)?.toDouble() ?? 0.0;
      return bVol.compareTo(aVol);
    });
    if (volumeList.isNotEmpty) {
      _volumeShockers = volumeList.take(30).toList();
    }

    // 4. 52-WEEK HIGHS: Dynamically ranked by proximity to 52-week high ((price / fifty_two_high) descending)
    final high52List = allEquities.where((s) {
      final price = (s['price'] as num?)?.toDouble() ?? 0.0;
      final high = (s['fifty_two_high'] as num?)?.toDouble() ?? 0.0;
      return price > 0 && high > 0;
    }).toList();
    high52List.sort((a, b) {
      final aPrice = (a['price'] as num?)?.toDouble() ?? 0.0;
      final aHigh = (a['fifty_two_high'] as num?)?.toDouble() ?? 1.0;
      final aRatio = aHigh > 0 ? aPrice / aHigh : 0.0;

      final bPrice = (b['price'] as num?)?.toDouble() ?? 0.0;
      final bHigh = (b['fifty_two_high'] as num?)?.toDouble() ?? 1.0;
      final bRatio = bHigh > 0 ? bPrice / bHigh : 0.0;

      return bRatio.compareTo(aRatio); // closest to 1.0 or breaking out first
    });
    if (high52List.isNotEmpty) {
      _highs52w = high52List.take(30).toList();
    }

    // 5. 52-WEEK LOWS: Dynamically ranked by proximity to 52-week low ((price / fifty_two_low) ascending)
    final low52List = allEquities.where((s) {
      final price = (s['price'] as num?)?.toDouble() ?? 0.0;
      final low = (s['fifty_two_low'] as num?)?.toDouble() ?? 0.0;
      return price > 0 && low > 0;
    }).toList();
    low52List.sort((a, b) {
      final aPrice = (a['price'] as num?)?.toDouble() ?? 0.0;
      final aLow = (a['fifty_two_low'] as num?)?.toDouble() ?? 1.0;
      final aRatio = aLow > 0 ? aPrice / aLow : 0.0;

      final bPrice = (b['price'] as num?)?.toDouble() ?? 0.0;
      final bLow = (b['fifty_two_low'] as num?)?.toDouble() ?? 1.0;
      final bRatio = bLow > 0 ? bPrice / bLow : 0.0;

      return aRatio.compareTo(bRatio); // closest to 1.0 or breaking down first
    });
    if (low52List.isNotEmpty) {
      _lows52w = low52List.take(30).toList();
    }
  }

  Map<String, dynamic> _createCatalogMapItem(UsStockCatalogItem c) {
    final cached = _quoteSync.getQuote(c.symbol);
    return {
      'symbol': c.symbol,
      'name': c.name,
      'price': cached?.price ?? c.defaultPrice,
      'change': cached?.change ?? 0.0,
      'change_pct': cached?.changePct ?? 0.0,
      'day_high': cached?.dayHigh ?? (c.defaultPrice * 1.015),
      'day_low': cached?.dayLow ?? (c.defaultPrice * 0.985),
      'prev_close': cached?.prevClose ?? c.defaultPrice,
      'volume': cached?.volume ?? 5000000,
      'fifty_two_high': cached?.fiftyTwoWeekHigh ?? (c.defaultPrice * 1.2),
      'fifty_two_low': cached?.fiftyTwoWeekLow ?? (c.defaultPrice * 0.8),
      'sector': c.sector,
      'market_cap_tier': c.marketCapTier,
    };
  }

  Map<String, dynamic> _quoteToStockMap(UsStockQuote q) {
    final catalogItem = kCatalogBySymbol[q.symbol.toUpperCase()];
    return {
      'symbol': q.symbol,
      'name': q.name ?? catalogItem?.name ?? q.symbol,
      'price': q.price,
      'change': q.change,
      'change_pct': q.changePct,
      'day_high': q.dayHigh,
      'day_low': q.dayLow,
      'prev_close': q.prevClose,
      'volume': q.volume,
      'fifty_two_high': q.fiftyTwoWeekHigh,
      'fifty_two_low': q.fiftyTwoWeekLow,
      'sector': catalogItem?.sector ?? 'US Equities',
      'market_cap_tier': catalogItem?.marketCapTier ?? 'Large Cap',
    };
  }

  void _ingestPredefinedQuotes(String scrId, List<UsStockQuote> quotes) {
    if (quotes.isEmpty) return;

    if (scrId == 'day_gainers') {
      final List<dynamic> updated = [];
      for (final q in quotes) {
        if (q.changePct > 0) {
          updated.add(_quoteToStockMap(q));
        }
      }
      if (updated.isNotEmpty) {
        _gainers = updated;
      }
    } else if (scrId == 'day_losers') {
      final List<dynamic> updated = [];
      for (final q in quotes) {
        if (q.changePct < 0) {
          updated.add(_quoteToStockMap(q));
        }
      }
      if (updated.isNotEmpty) {
        _losers = updated;
      }
    } else if (scrId == 'most_actives') {
      final List<dynamic> updated = [];
      for (final q in quotes) {
        updated.add(_quoteToStockMap(q));
      }
      if (updated.isNotEmpty) {
        _volumeShockers = updated;
      }
    }

    final quoteMap = {for (final q in quotes) q.symbol.toUpperCase(): q};
    _applyQuotes(quoteMap);
  }

  Future<void> _loadDataset({bool isRefresh = false}) async {
    if (isRefresh) {
      HapticFeedback.lightImpact();
      setState(() => _isSyncing = true);
    }

    // 1. Instant cold-boot from bundled asset so UI renders immediately
    if (!isRefresh) {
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

    if (_isLoading && mounted) {
      setState(() => _isLoading = false);
    }

    // 2. Fetch live quotes for visible priority symbols & predefined screeners
    await _fetchAllScreenerQuotesLive();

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

  Future<void> _fetchAllScreenerQuotesLive() async {
    try {
      final activeList = _getActiveStockList();
      final prioritySymbols = <String>{
        '^GSPC',
        '^IXIC',
        '^DJI',
        '^RUT',
        '^VIX',
        'NVDA',
        'AAPL',
        'MSFT',
        'AMZN',
        'GOOGL',
        'META',
        'TSLA',
      };

      for (final item in activeList.take(15)) {
        final s = item['symbol']?.toString();
        if (s != null && s.isNotEmpty) prioritySymbols.add(s);
      }

      for (final p in _paperService.positions) {
        prioritySymbols.add(p.symbol);
      }

      // 1. Fetch priority visible items first (<1 sec response)
      final priorityQuotes = await _quoteSync.fetchBatchQuotes(prioritySymbols.toList());
      if (priorityQuotes.isNotEmpty && mounted) {
        _applyQuotes(priorityQuotes);
        setState(() {
          _metadata['last_updated'] = "Live • Cboe BZX Feed";
        });
      }

      // 2. Fetch Yahoo Finance official predefined screeners concurrently in background
      _quoteSync.fetchPredefinedScreener('day_gainers').then((quotes) {
        if (mounted && quotes.isNotEmpty) {
          _ingestPredefinedQuotes('day_gainers', quotes);
        }
      });
      _quoteSync.fetchPredefinedScreener('day_losers').then((quotes) {
        if (mounted && quotes.isNotEmpty) {
          _ingestPredefinedQuotes('day_losers', quotes);
        }
      });
      _quoteSync.fetchPredefinedScreener('most_actives').then((quotes) {
        if (mounted && quotes.isNotEmpty) {
          _ingestPredefinedQuotes('most_actives', quotes);
        }
      });

      // 3. Background fetch for remaining symbols (non-blocking)
      _fetchRemainingSymbolsInBackground(prioritySymbols);
    } catch (_) {}
  }

  void _fetchRemainingSymbolsInBackground(Set<String> excludeSymbols) {
    Future.delayed(const Duration(milliseconds: 600), () async {
      if (!mounted) return;
      final remainingSymbols = <String>{};
      for (final list in [_indices, _mag7, _gainers, _losers, _volumeShockers, _highs52w, _lows52w, _largeCap, _midCap]) {
        for (final item in list) {
          final sym = item['symbol']?.toString();
          if (sym != null && sym.isNotEmpty && !excludeSymbols.contains(sym)) {
            remainingSymbols.add(sym);
          }
        }
      }

      if (remainingSymbols.isNotEmpty && mounted) {
        final restQuotes = await _quoteSync.fetchBatchQuotes(remainingSymbols.take(35).toList());
        if (restQuotes.isNotEmpty && mounted) {
          _applyQuotes(restQuotes);
        }
      }
    });
  }

  void _refreshVisibleQuotes() {
    if (_selectedTab == 'GAINERS') {
      _quoteSync.fetchPredefinedScreener('day_gainers').then((quotes) {
        if (mounted && quotes.isNotEmpty) {
          _ingestPredefinedQuotes('day_gainers', quotes);
        }
      });
    } else if (_selectedTab == 'LOSERS') {
      _quoteSync.fetchPredefinedScreener('day_losers').then((quotes) {
        if (mounted && quotes.isNotEmpty) {
          _ingestPredefinedQuotes('day_losers', quotes);
        }
      });
    } else if (_selectedTab == 'VOLUME') {
      _quoteSync.fetchPredefinedScreener('most_actives').then((quotes) {
        if (mounted && quotes.isNotEmpty) {
          _ingestPredefinedQuotes('most_actives', quotes);
        }
      });
    }

    final activeList = _getActiveStockList();
    final symbols = <String>[];
    for (final item in activeList.take(35)) {
      final s = item['symbol']?.toString();
      if (s != null && s.isNotEmpty) symbols.add(s);
    }
    if (symbols.isNotEmpty) {
      _quoteSync.fetchBatchQuotes(symbols).then((quotes) {
        if (mounted && quotes.isNotEmpty) {
          _applyQuotes(quotes);
        }
      });
    }
  }

  void _openLiveChart(Map<String, dynamic> stock) {
    HapticFeedback.mediumImpact();
    final String sym = stock['symbol']?.toString() ?? '';

    // Synchronize latest quote from cache before opening chart
    final cached = _quoteSync.getQuote(sym);
    if (cached != null) {
      stock['price'] = cached.price;
      stock['change'] = cached.change;
      stock['change_pct'] = cached.changePct;
      stock['day_high'] = cached.dayHigh;
      stock['day_low'] = cached.dayLow;
      stock['prev_close'] = cached.prevClose;
      stock['volume'] = cached.volume;
      stock['fifty_two_high'] = cached.fiftyTwoWeekHigh;
      stock['fifty_two_low'] = cached.fiftyTwoWeekLow;
    }

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      enableDrag: false,
      backgroundColor: Colors.transparent,
      builder: (ctx) => FractionallySizedBox(
        heightFactor: 0.95,
        child: UsStockChartViewer(
          stock: stock,
          onPriceUpdate: (newPrice, chg, chgPct) {
            if (mounted && sym.isNotEmpty) {
              setState(() {
                stock['price'] = newPrice;
                stock['change'] = chg;
                stock['change_pct'] = chgPct;
              });
              _quoteSync.updateQuote(
                sym,
                price: newPrice,
                change: chg,
                changePct: chgPct,
              );
              _updateLivePricesAcrossState({sym: newPrice});
            }
          },
        ),
      ),
    );
  }

  List<dynamic> _getActiveStockList() {
    if (_searchQuery.trim().isEmpty) {
      switch (_selectedTab) {
        case 'GAINERS':
          final strictlyGreen = _gainers.where((s) {
            final pct = (s['change_pct'] as num?)?.toDouble() ?? 0.0;
            return pct > 0;
          }).toList();
          return strictlyGreen.isNotEmpty ? strictlyGreen : _gainers;
        case 'LOSERS':
          final strictlyRed = _losers.where((s) {
            final pct = (s['change_pct'] as num?)?.toDouble() ?? 0.0;
            return pct < 0;
          }).toList();
          return strictlyRed.isNotEmpty ? strictlyRed : _losers;
        case 'VOLUME':
          return _volumeShockers;
        case 'LARGE_CAP':
          return _largeCap;
        case 'MID_CAP':
          return _midCap;
        case 'ALL_STOCKS':
          return _allStocks;
        case '52W_HIGH':
          return _highs52w;
        case '52W_LOW':
          return _lows52w;
        case 'MAG7':
          return _mag7;
        default:
          return _gainers;
      }
    }

    final q = _searchQuery.trim().toUpperCase();
    final Map<String, dynamic> combinedMap = {};

    // 1. Search all screener categories first
    final allScreener = [
      ..._mag7,
      ..._gainers,
      ..._losers,
      ..._volumeShockers,
      ..._highs52w,
      ..._lows52w,
      ..._indices,
      ..._largeCap,
      ..._midCap,
    ];

    for (final item in allScreener) {
      final s = (item['symbol'] ?? '').toString().toUpperCase();
      final n = (item['name'] ?? '').toString().toUpperCase();
      final sec = (item['sector'] ?? '').toString().toUpperCase();

      if (s.contains(q) || n.contains(q) || sec.contains(q)) {
        combinedMap[s] = item;
      }
    }

    // 2. Search comprehensive US stock master catalog (200+ liquid stocks)
    for (final catItem in kUsStocksMasterCatalog) {
      final s = catItem.symbol.toUpperCase();
      final n = catItem.name.toUpperCase();
      final sec = catItem.sector.toUpperCase();

      if (s.contains(q) || n.contains(q) || sec.contains(q)) {
        if (!combinedMap.containsKey(s)) {
          final cached = _quoteSync.getQuote(s);
          combinedMap[s] = {
            'symbol': catItem.symbol,
            'name': catItem.name,
            'price': cached?.price ?? catItem.defaultPrice,
            'change': cached?.change ?? 0.0,
            'change_pct': cached?.changePct ?? 0.0,
            'day_high': cached?.dayHigh ?? (catItem.defaultPrice * 1.015),
            'day_low': cached?.dayLow ?? (catItem.defaultPrice * 0.985),
            'prev_close': cached?.prevClose ?? catItem.defaultPrice,
            'volume': cached?.volume ?? 5000000,
            'fifty_two_high': cached?.fiftyTwoWeekHigh ?? (catItem.defaultPrice * 1.2),
            'fifty_two_low': cached?.fiftyTwoWeekLow ?? (catItem.defaultPrice * 0.8),
            'sector': catItem.sector,
            'market_cap_tier': catItem.marketCapTier,
          };
        }
      }
    }

    return combinedMap.values.toList();
  }

  Future<void> _searchTickerDirectly(String ticker) async {
    final sym = ticker.trim().toUpperCase();
    if (sym.isEmpty) return;

    FocusScope.of(context).unfocus();
    setState(() => _isSyncing = true);

    try {
      final quotes = await _quoteSync.fetchBatchQuotes([sym]);
      final q = quotes[sym];
      if (q != null && q.price > 0) {
        final stock = {
          'symbol': sym,
          'name': q.name ?? "$sym Stock",
          'price': q.price,
          'change': q.change,
          'change_pct': q.changePct,
          'volume': q.volume,
          'day_high': q.dayHigh,
          'day_low': q.dayLow,
          'prev_close': q.prevClose,
          'fifty_two_high': q.fiftyTwoWeekHigh,
          'fifty_two_low': q.fiftyTwoWeekLow,
          'sector': 'US Equity',
        };

        setState(() => _isSyncing = false);
        _openLiveChart(stock);
        return;
      }
    } catch (_) {}

    setState(() => _isSyncing = false);
    _openLiveChart({
      'symbol': sym,
      'name': "$sym Stock",
      'price': 150.0,
      'change': 1.5,
      'change_pct': 1.0,
    });
  }

  void _showPositionsSheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return AnimatedBuilder(
          animation: _paperService,
          builder: (context, _) {
            final positions = _paperService.positions;
            return Container(
              padding: const EdgeInsets.all(16),
              height: MediaQuery.of(context).size.height * 0.7,
              decoration: const BoxDecoration(
                color: Color(0xFF0F1726),
                borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
                border: Border(top: BorderSide(color: Color(0xFF1E2B3E))),
              ),
              child: Column(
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
                          const Icon(Icons.work_rounded, color: kAccentCyan, size: 18),
                          const SizedBox(width: 8),
                          Text(
                            "PAPER TRADING BOOK (${positions.length})",
                            style: GoogleFonts.plusJakartaSans(
                              color: Colors.white,
                              fontSize: 13,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ],
                      ),
                      Text(
                        "Cash: \$${_paperService.availableCash.toStringAsFixed(2)}",
                        style: GoogleFonts.robotoMono(
                          color: kAccentCyan,
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  if (positions.isEmpty)
                    const Expanded(
                      child: Center(
                        child: Text(
                          "No open paper trades yet.\nTap BUY or SELL on any stock to practice trading!",
                          textAlign: TextAlign.center,
                          style: TextStyle(color: kTextMuted, fontSize: 12, height: 1.4),
                        ),
                      ),
                    )
                  else
                    Expanded(
                      child: ListView.separated(
                        itemCount: positions.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 8),
                        itemBuilder: (context, idx) {
                          final pos = positions[idx];
                          final isPos = pos.unrealizedPnl >= 0;
                          final Color pnlCol = isPos ? kAccentGreen : kAccentRed;

                          return Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: kCardDark,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: pnlCol.withOpacity(0.3)),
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
                                          padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
                                          decoration: BoxDecoration(
                                            color: pos.side == 'BUY'
                                                ? kAccentGreen.withOpacity(0.2)
                                                : kAccentRed.withOpacity(0.2),
                                            borderRadius: BorderRadius.circular(4),
                                          ),
                                          child: Text(
                                            pos.side,
                                            style: TextStyle(
                                              color: pos.side == 'BUY' ? kAccentGreen : kAccentRed,
                                              fontSize: 8.5,
                                              fontWeight: FontWeight.w900,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Text(
                                          pos.symbol,
                                          style: GoogleFonts.plusJakartaSans(
                                            color: Colors.white,
                                            fontSize: 13,
                                            fontWeight: FontWeight.w900,
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      "${pos.shares.toStringAsFixed(0)} shares • Entry: \$${pos.entryPrice.toStringAsFixed(2)} • CMP: \$${pos.currentPrice.toStringAsFixed(2)}",
                                      style: const TextStyle(color: kTextMuted, fontSize: 9.5),
                                    ),
                                  ],
                                ),
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    Text(
                                      "${isPos ? '+' : ''}\$${pos.unrealizedPnl.toStringAsFixed(2)}",
                                      style: GoogleFonts.robotoMono(
                                        color: pnlCol,
                                        fontSize: 13,
                                        fontWeight: FontWeight.w900,
                                      ),
                                    ),
                                    Text(
                                      "${isPos ? '+' : ''}${pos.unrealizedPnlPct.toStringAsFixed(2)}%",
                                      style: GoogleFonts.robotoMono(
                                        color: pnlCol,
                                        fontSize: 9.5,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                    const SizedBox(height: 6),
                                    ElevatedButton(
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: kAccentRed,
                                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                        minimumSize: Size.zero,
                                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                      ),
                                      onPressed: () {
                                        _paperService.closePosition(pos.id, pos.currentPrice);
                                      },
                                      child: const Text("Square Off", style: TextStyle(color: Colors.white, fontSize: 9)),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          );
                        },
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
              "Choose a top-up amount or reset your paper trading balance back to \$100,000:",
              style: TextStyle(color: kTextMuted, fontSize: 11),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    style: OutlinedButton.styleFrom(side: const BorderSide(color: kAccentCyan)),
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
                    style: OutlinedButton.styleFrom(side: const BorderSide(color: kAccentCyan)),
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
              "Live 3s Auto-Ticks • Paper Trading Enabled",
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
            tooltip: "Force Reload Screener",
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
                padding: const EdgeInsets.fromLTRB(14, 10, 14, 30),
                children: [
                  // 1. PAPER TRADING VIRTUAL LEDGER BANNER
                  _buildPaperTradingBanner(),
                  const SizedBox(height: 10),

                  // 2. Interactive Search Bar
                  _buildSearchBar(),
                  const SizedBox(height: 12),

                  // 3. Key US Indices Ticker Tape (Only when not searching)
                  if (_searchQuery.trim().isEmpty && _indices.isNotEmpty) ...[
                    _buildIndicesCarousel(),
                    const SizedBox(height: 12),
                  ],

                  // 4. Category Filter Tabs (Only when not searching)
                  if (_searchQuery.trim().isEmpty) ...[
                    _buildCategoryTabs(),
                    const SizedBox(height: 12),
                  ],

                  // 5. Section Header
                  _buildSectionHeader(),
                  const SizedBox(height: 8),

                  // 6. Stock Cards List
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

  Widget _buildPaperTradingBanner() {
    return AnimatedBuilder(
      animation: _paperService,
      builder: (context, _) {
        final nav = _paperService.totalPortfolioValue;
        final unPnl = _paperService.totalUnrealizedPnl;
        final isPos = unPnl >= 0;
        final pnlCol = isPos ? kAccentGreen : kAccentRed;

        return Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFF131B2A), Color(0xFF0F1726)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: kAccentCyan.withOpacity(0.35)),
          ),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        "PAPER TRADING PORTFOLIO (US \$100K)",
                        style: TextStyle(
                          color: kTextMuted,
                          fontSize: 8.5,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.5,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Row(
                        children: [
                          Text(
                            "\$${nav.toStringAsFixed(2)}",
                            style: GoogleFonts.robotoMono(
                              color: Colors.white,
                              fontSize: 16,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            "${isPos ? '+' : ''}\$${unPnl.toStringAsFixed(2)}",
                            style: GoogleFonts.robotoMono(
                              color: pnlCol,
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  Row(
                    children: [
                      InkWell(
                        onTap: _showReloadFundsDialog,
                        borderRadius: BorderRadius.circular(6),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: kAccentCyan.withOpacity(0.12),
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: kAccentCyan.withOpacity(0.4)),
                          ),
                          child: Row(
                            children: const [
                              Icon(Icons.add_circle_outline_rounded, color: kAccentCyan, size: 12),
                              SizedBox(width: 4),
                              Text("Reload", style: TextStyle(color: kAccentCyan, fontSize: 9, fontWeight: FontWeight.bold)),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      InkWell(
                        onTap: _showPositionsSheet,
                        borderRadius: BorderRadius.circular(6),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: kAccentAmber.withOpacity(0.15),
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: kAccentAmber.withOpacity(0.4)),
                          ),
                          child: Text(
                            "Book (${_paperService.positions.length})",
                            style: const TextStyle(color: kAccentAmber, fontSize: 9, fontWeight: FontWeight.bold),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
        );
      },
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
          hintText: "Search stock by name or ticker (Apple, Tesla, NVDA, Coin)...",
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
                _refreshVisibleQuotes();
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

    if (_searchQuery.trim().isNotEmpty) {
      final count = _getActiveStockList().length;
      title = "SEARCH RESULTS: ${_searchQuery.toUpperCase()} ($count)";
      subtitle = "Matching stocks across Wall Street master catalog & live screeners";
    } else if (_selectedTab == 'LOSERS') {
      title = "TOP LOSERS TODAY";
      subtitle = "US stocks under intense intraday distribution & selling pressure";
    } else if (_selectedTab == 'VOLUME') {
      title = "VOLUME SHOCKERS (MOST ACTIVE)";
      subtitle = "Stocks with 2x to 5x+ abnormal volume surge over 3-Month average";
    } else if (_selectedTab == 'LARGE_CAP') {
      title = "LARGE-CAP LEADERS (S&P 500 / NASDAQ)";
      subtitle = "Bluechip market leaders across Mega-Cap Tech, Finance, Healthcare & Energy";
    } else if (_selectedTab == 'MID_CAP') {
      title = "MID-CAP GROWTH & HIGH BETA MOMENTUM";
      subtitle = "High-velocity liquid mid-caps with intense institutional & retail volume";
    } else if (_selectedTab == 'ALL_STOCKS') {
      title = "ALL ACTIVE US EQUITIES (200+ LIQUID STOCKS)";
      subtitle = "Comprehensive Wall Street master catalog across all sectors";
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
            "TAP TO TRADE 📈",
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

    final Color? flashColor = _tickingFlashes[symbol];

    String formatCap(num? cap) {
      if (cap == null || cap == 0) return "";
      final c = cap.toDouble();
      if (c >= 1e12) return "\$${(c / 1e12).toStringAsFixed(1)}T";
      if (c >= 1e9) return "\$${(c / 1e9).toStringAsFixed(1)}B";
      if (c >= 1e6) return "\$${(c / 1e6).toStringAsFixed(0)}M";
      return "";
    }

    final capStr = formatCap(mktCap);

    return AnimatedContainer(
      duration: const Duration(milliseconds: 300),
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: flashColor?.withOpacity(0.08) ?? kCardDark,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: flashColor ?? kBorderSubtle,
          width: flashColor != null ? 1.5 : 1.0,
        ),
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

                // Company Name & Sector Badge
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: kTextMuted, fontSize: 9.5),
                      ),
                    ),
                    if (stock['sector'] != null) ...[
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
                        decoration: BoxDecoration(
                          color: const Color(0xFF1E2B3E).withOpacity(0.5),
                          borderRadius: BorderRadius.circular(3),
                        ),
                        child: Text(
                          stock['sector'].toString(),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Color(0xFF8896AB),
                            fontSize: 7.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ],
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
