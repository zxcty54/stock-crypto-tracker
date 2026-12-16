import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

class UsStockQuote {
  final String symbol;
  final String? name;
  final double price;
  final double change;
  final double changePct;
  final double dayHigh;
  final double dayLow;
  final double prevClose;
  final num volume;
  final double fiftyTwoWeekHigh;
  final double fiftyTwoWeekLow;
  final DateTime updatedAt;

  UsStockQuote({
    required this.symbol,
    this.name,
    required this.price,
    required this.change,
    required this.changePct,
    required this.dayHigh,
    required this.dayLow,
    required this.prevClose,
    required this.volume,
    required this.fiftyTwoWeekHigh,
    required this.fiftyTwoWeekLow,
    required this.updatedAt,
  });

  Map<String, dynamic> toMap() {
    return {
      'symbol': symbol,
      if (name != null) 'name': name,
      'price': price,
      'change': change,
      'change_pct': changePct,
      'day_high': dayHigh,
      'day_low': dayLow,
      'prev_close': prevClose,
      'volume': volume,
      'fifty_two_high': fiftyTwoWeekHigh,
      'fifty_two_low': fiftyTwoWeekLow,
    };
  }
}

/// Structured representation of the current US market trading session
class UsMarketSession {
  final String state; // 'REGULAR', 'PRE', 'POST', 'CLOSED'
  final String label; // 'Market Open', 'Pre-Market Active', 'After-Hours Active', 'Overnight Closed', 'Weekend Closed'
  final String description; // Descriptive session timing string with US EST and India IST timings
  final bool isTradingActive; // true if REGULAR, PRE, or POST (exchanges active)
  final bool isRegularOpen; // true if REGULAR (9:30 AM - 4:00 PM EST)
  final Color statusColor;

  const UsMarketSession({
    required this.state,
    required this.label,
    required this.description,
    required this.isTradingActive,
    required this.isRegularOpen,
    required this.statusColor,
  });

  Map<String, dynamic> toMap() => {
    'market_state': state,
    'market_state_label': label,
    'market_state_desc': description,
    'is_trading_active': isTradingActive,
    'is_regular_open': isRegularOpen,
  };
}

/// Centralized Singleton Quote Sync Service for US Stocks.
/// Keeps terminal screener, chart viewer, and paper trading 100% in sync with zero lag.
class UsQuoteSyncService extends ChangeNotifier {
  static final UsQuoteSyncService _instance = UsQuoteSyncService._internal();
  factory UsQuoteSyncService() => _instance;
  UsQuoteSyncService._internal();

  final Map<String, UsStockQuote> _cache = {};

  // Real-time market state telemetry confirmed directly by Yahoo Finance exchange feeds
  String? _liveExchangeState;
  DateTime? _lastExchangeStateTime;

  Map<String, UsStockQuote> get allQuotes => Map.unmodifiable(_cache);
  String? get liveExchangeState => _liveExchangeState;

  UsStockQuote? getQuote(String symbol) => _cache[symbol.toUpperCase()];

  /// Records the real-time marketState returned by Yahoo Finance ('REGULAR', 'PRE', 'POST', 'CLOSED')
  void recordExchangeState(String? rawState) {
    if (rawState == null) return;
    final s = rawState.trim().toUpperCase();
    if (s.isEmpty) return;

    String normalized = s;
    if (s == 'REGULAR') {
      normalized = 'REGULAR';
    } else if (s == 'PRE' || s == 'PREPRE') {
      normalized = 'PRE';
    } else if (s == 'POST' || s == 'POSTPOST') {
      normalized = 'POST';
    } else if (s == 'CLOSED') {
      normalized = 'CLOSED';
    }

    final bool changed = _liveExchangeState != normalized;
    _liveExchangeState = normalized;
    _lastExchangeStateTime = DateTime.now();

    if (changed) {
      notifyListeners();
    }
  }

  /// Determines whether a given UTC time falls within US Daylight Saving Time (EDT: UTC-4 vs EST: UTC-5)
  /// DST begins on 2nd Sunday of March at 2:00 AM EST (7:00 AM UTC).
  /// DST ends on 1st Sunday of November at 2:00 AM EDT (6:00 AM UTC).
  static bool isUsDaylightSavingTime(DateTime utcNow) {
    final year = utcNow.year;
    final march1 = DateTime.utc(year, 3, 1);
    final firstSunMarch = 1 + (7 - march1.weekday) % 7;
    final secondSunMarch = firstSunMarch + 7;
    final dstStart = DateTime.utc(year, 3, secondSunMarch, 7, 0);

    final nov1 = DateTime.utc(year, 11, 1);
    final firstSunNov = 1 + (7 - nov1.weekday) % 7;
    final dstEnd = DateTime.utc(year, 11, firstSunNov, 6, 0);

    return !utcNow.isBefore(dstStart) && utcNow.isBefore(dstEnd);
  }

  /// Computes the authentic US market session combining live exchange telemetry with
  /// high-precision New York Timezone (NYSE / NASDAQ) clock calculations.
  UsMarketSession computeMarketSession() {
    final nowUtc = DateTime.now().toUtc();
    final bool isDst = isUsDaylightSavingTime(nowUtc);
    final int tzOffset = isDst ? -4 : -5;
    final nowEst = nowUtc.add(Duration(hours: tzOffset));

    final weekday = nowEst.weekday; // 1 = Monday, 7 = Sunday
    final totalMinutes = nowEst.hour * 60 + nowEst.minute;

    // 1. If Yahoo Finance has confirmed live exchange status recently (< 15 mins)
    if (_liveExchangeState != null &&
        _lastExchangeStateTime != null &&
        DateTime.now().difference(_lastExchangeStateTime!).inMinutes < 15) {
      final raw = _liveExchangeState!;
      if (raw == 'REGULAR') {
        return const UsMarketSession(
          state: 'REGULAR',
          label: 'Market Open',
          description: 'Regular Trading Hours (9:30 AM - 4:00 PM EST / 8:00 PM - 2:30 AM IST)',
          isTradingActive: true,
          isRegularOpen: true,
          statusColor: Color(0xFF00FF88),
        );
      } else if (raw == 'PRE') {
        return const UsMarketSession(
          state: 'PRE',
          label: 'Pre-Market Active',
          description: 'US Pre-Market Trading (4:00 AM - 9:30 AM EST / 2:30 PM - 8:00 PM IST)',
          isTradingActive: true,
          isRegularOpen: false,
          statusColor: Color(0xFFFFB703),
        );
      } else if (raw == 'POST') {
        return const UsMarketSession(
          state: 'POST',
          label: 'After-Hours Active',
          description: 'US After-Hours Trading (4:00 PM - 8:00 PM EST / 2:30 AM - 6:30 AM IST)',
          isTradingActive: true,
          isRegularOpen: false,
          statusColor: Color(0xFFFFB703),
        );
      } else if (raw == 'CLOSED' && (weekday == DateTime.saturday || weekday == DateTime.sunday)) {
        return const UsMarketSession(
          state: 'CLOSED',
          label: 'Weekend Closed',
          description: 'US Markets open Monday 9:30 AM EST (Pre-market 4:00 AM EST)',
          isTradingActive: false,
          isRegularOpen: false,
          statusColor: Color(0xFFFF2A6D),
        );
      } else if (raw == 'CLOSED' && totalMinutes >= 570 && totalMinutes < 960) {
        // Exchange closed during regular hours indicates an official US Stock Market Holiday (e.g. Thanksgiving, Christmas, MLK Day)
        return const UsMarketSession(
          state: 'CLOSED',
          label: 'Holiday Closed',
          description: 'US Exchange Holiday (NYSE & NASDAQ Closed Today)',
          isTradingActive: false,
          isRegularOpen: false,
          statusColor: Color(0xFFFF2A6D),
        );
      }
    }

    // 2. High-precision New York Time calculation
    if (weekday == DateTime.saturday || weekday == DateTime.sunday) {
      return const UsMarketSession(
        state: 'CLOSED',
        label: 'Weekend Closed',
        description: 'US Markets open Monday 9:30 AM EST (Pre-market 4:00 AM EST)',
        isTradingActive: false,
        isRegularOpen: false,
        statusColor: Color(0xFFFF2A6D),
      );
    } else if (totalMinutes >= 570 && totalMinutes < 960) {
      // 9:30 AM to 4:00 PM EST (8:00 PM to 2:30 AM IST) -> Regular Trading Hours
      return const UsMarketSession(
        state: 'REGULAR',
        label: 'Market Open',
        description: 'Regular Trading Hours (9:30 AM - 4:00 PM EST / 8:00 PM - 2:30 AM IST)',
        isTradingActive: true,
        isRegularOpen: true,
        statusColor: Color(0xFF00FF88),
      );
    } else if (totalMinutes >= 240 && totalMinutes < 570) {
      // 4:00 AM to 9:30 AM EST (2:30 PM to 8:00 PM IST) -> Pre-Market Trading
      return const UsMarketSession(
        state: 'PRE',
        label: 'Pre-Market Active',
        description: 'US Pre-Market Trading (4:00 AM - 9:30 AM EST / 2:30 PM - 8:00 PM IST)',
        isTradingActive: true,
        isRegularOpen: false,
        statusColor: Color(0xFFFFB703),
      );
    } else if (totalMinutes >= 960 && totalMinutes < 1200) {
      // 4:00 PM to 8:00 PM EST (2:30 AM to 6:30 AM IST) -> After-Hours Trading
      return const UsMarketSession(
        state: 'POST',
        label: 'After-Hours Active',
        description: 'US After-Hours Trading (4:00 PM - 8:00 PM EST / 2:30 AM - 6:30 AM IST)',
        isTradingActive: true,
        isRegularOpen: false,
        statusColor: Color(0xFFFFB703),
      );
    } else {
      // 8:00 PM to 4:00 AM EST (6:30 AM to 2:30 PM IST) -> Overnight Session
      return const UsMarketSession(
        state: 'CLOSED',
        label: 'Overnight Closed',
        description: 'Overnight Session (Pre-Market resumes 4:00 AM EST / 2:30 PM IST)',
        isTradingActive: false,
        isRegularOpen: false,
        statusColor: Color(0xFFFF2A6D),
      );
    }
  }

  /// Manually update or sync a quote from chart viewer or WebSocket
  void updateQuote(
    String symbol, {
    required double price,
    double? change,
    double? changePct,
    double? dayHigh,
    double? dayLow,
    double? prevClose,
    num? volume,
    double? fiftyTwoWeekHigh,
    double? fiftyTwoWeekLow,
    String? name,
  }) {
    final sym = symbol.toUpperCase();
    final existing = _cache[sym];

    final pClose = prevClose ?? existing?.prevClose ?? price;
    final chg = change ?? (price - pClose);
    final chgPct = changePct ?? (pClose > 0 ? (chg / pClose) * 100 : 0.0);

    final updated = UsStockQuote(
      symbol: sym,
      name: name ?? existing?.name,
      price: price,
      change: chg,
      changePct: chgPct,
      dayHigh: max(dayHigh ?? (existing?.dayHigh ?? price), price),
      dayLow: min(dayLow ?? (existing?.dayLow ?? price), price),
      prevClose: pClose,
      volume: volume ?? (existing?.volume ?? 0),
      fiftyTwoWeekHigh: fiftyTwoWeekHigh ?? (existing?.fiftyTwoWeekHigh ?? (price * 1.15)),
      fiftyTwoWeekLow: fiftyTwoWeekLow ?? (existing?.fiftyTwoWeekLow ?? (price * 0.85)),
      updatedAt: DateTime.now(),
    );

    _cache[sym] = updated;
    notifyListeners();
  }

  /// Batch fetch quotes for multiple symbols with v7 batch primary and v8 concurrent fallback
  Future<Map<String, UsStockQuote>> fetchBatchQuotes(List<String> symbols, {int maxV8Fallback = 24}) async {
    final uniqueSymbols = symbols
        .map((s) => s.trim().toUpperCase())
        .where((s) => s.isNotEmpty)
        .toSet()
        .toList();

    if (uniqueSymbols.isEmpty) return {};

    // 1. Try Yahoo Finance v7 Batch endpoint (fetches all symbols in one single fast HTTP call)
    final Map<String, UsStockQuote> v7Results = await _fetchYahooV7Batch(uniqueSymbols);
    if (v7Results.isNotEmpty) {
      _cache.addAll(v7Results);
      notifyListeners();
      // If all or most symbols succeeded, return immediately
      if (v7Results.length >= (uniqueSymbols.length * 0.7).floor()) {
        return v7Results;
      }
    }

    // 2. Identify missing symbols and fetch concurrently via v8 endpoint (capped to maxV8Fallback)
    final missingSymbols = uniqueSymbols.where((s) => !v7Results.containsKey(s)).take(maxV8Fallback).toList();
    if (missingSymbols.isNotEmpty) {
      final v8Results = await _fetchYahooV8Concurrent(missingSymbols);
      _cache.addAll(v8Results);
      notifyListeners();
      return {...v7Results, ...v8Results};
    }

    return v7Results;
  }

  /// Single quote convenience method using existing cache & batch logic
  Future<UsStockQuote?> fetchSingleQuote(String symbol) async {
    final sym = symbol.trim().toUpperCase();
    if (sym.isEmpty) return null;
    final results = await fetchBatchQuotes([sym]);
    return results[sym] ?? _cache[sym];
  }

  /// Single HTTP call querying comma-separated symbols from Yahoo Finance v7
  Future<Map<String, UsStockQuote>> _fetchYahooV7Batch(List<String> symbols) async {
    final Map<String, UsStockQuote> results = {};
    const int chunkSize = 40;

    for (int i = 0; i < symbols.length; i += chunkSize) {
      final chunk = symbols.sublist(i, min(i + chunkSize, symbols.length));
      final symParam = chunk.join(',');

      final urls = [
        'https://query1.finance.yahoo.com/v7/finance/quote?symbols=$symParam',
        'https://query2.finance.yahoo.com/v7/finance/quote?symbols=$symParam',
      ];

      for (final url in urls) {
        try {
          final resp = await http.get(
            Uri.parse(url),
            headers: {
              'User-Agent':
                  'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0.0.0 Safari/537.36',
              'Accept': 'application/json',
            },
          ).timeout(const Duration(seconds: 3, milliseconds: 500));

          if (resp.statusCode == 200 && resp.body.isNotEmpty) {
            final data = jsonDecode(resp.body);
            final items = data['quoteResponse']?['result'] as List?;
            if (items != null && items.isNotEmpty) {
              for (final it in items) {
                // Intercept authentic exchange session status
                final String? mState = it['marketState']?.toString();
                if (mState != null && mState.isNotEmpty) {
                  recordExchangeState(mState);
                }

                final sym = it['symbol']?.toString().toUpperCase();
                final double price = (it['regularMarketPrice'] as num?)?.toDouble() ?? 0.0;
                if (sym != null && price > 0) {
                  final double prev = (it['regularMarketPreviousClose'] as num?)?.toDouble() ?? price;
                  final double chg = (it['regularMarketChange'] as num?)?.toDouble() ?? (price - prev);
                  final double chgPct = (it['regularMarketChangePercent'] as num?)?.toDouble() ??
                      (prev > 0 ? (chg / prev) * 100 : 0.0);
                  final double dayHigh = (it['regularMarketDayHigh'] as num?)?.toDouble() ?? price;
                  final double dayLow = (it['regularMarketDayLow'] as num?)?.toDouble() ?? price;
                  final num volume = it['regularMarketVolume'] ?? 0;
                  final double high52 = (it['fiftyTwoWeekHigh'] as num?)?.toDouble() ?? (price * 1.15);
                  final double low52 = (it['fiftyTwoWeekLow'] as num?)?.toDouble() ?? (price * 0.85);
                  final String? name = it['shortName']?.toString() ?? it['longName']?.toString();

                  results[sym] = UsStockQuote(
                    symbol: sym,
                    name: name,
                    price: price,
                    change: chg,
                    changePct: chgPct,
                    dayHigh: dayHigh,
                    dayLow: dayLow,
                    prevClose: prev,
                    volume: volume,
                    fiftyTwoWeekHigh: high52,
                    fiftyTwoWeekLow: low52,
                    updatedAt: DateTime.now(),
                  );
                }
              }
              break; // Chunk succeeded, proceed to next
            }
          }
        } catch (_) {}
      }
    }

    return results;
  }

  /// Concurrent v8 chart endpoint fetches (crumb-less public endpoint)
  Future<Map<String, UsStockQuote>> _fetchYahooV8Concurrent(List<String> symbols) async {
    final Map<String, UsStockQuote> results = {};
    const int batchSize = 12;

    for (int i = 0; i < symbols.length; i += batchSize) {
      final chunk = symbols.sublist(i, min(i + batchSize, symbols.length));
      final chunkFutures = chunk.map((sym) => _fetchSingleV8(sym));
      final chunkResults = await Future.wait(chunkFutures);

      for (final q in chunkResults) {
        if (q != null) {
          results[q.symbol] = q;
        }
      }
    }

    return results;
  }

  Future<UsStockQuote?> _fetchSingleV8(String symbol) async {
    final urls = [
      'https://query1.finance.yahoo.com/v8/finance/chart/$symbol?range=1d&interval=1m',
      'https://query2.finance.yahoo.com/v8/finance/chart/$symbol?range=1d&interval=1m',
    ];

    for (final url in urls) {
      try {
        final resp = await http.get(
          Uri.parse(url),
          headers: {
            'User-Agent':
                'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0.0.0 Safari/537.36',
            'Accept': 'application/json',
          },
        ).timeout(const Duration(seconds: 3));

        if (resp.statusCode == 200 && resp.body.isNotEmpty) {
          final data = jsonDecode(resp.body);
          final meta = data['chart']?['result']?[0]?['meta'];
          if (meta != null) {
            // Intercept authentic exchange session status
            final String? mState = meta['marketState']?.toString();
            if (mState != null && mState.isNotEmpty) {
              recordExchangeState(mState);
            }

            final double price = (meta['regularMarketPrice'] as num?)?.toDouble() ?? 0.0;
            final double prevClose = (meta['chartPreviousClose'] as num?)?.toDouble() ??
                (meta['previousClose'] as num?)?.toDouble() ??
                price;
            final double dayHigh = (meta['regularMarketDayHigh'] as num?)?.toDouble() ?? price;
            final double dayLow = (meta['regularMarketDayLow'] as num?)?.toDouble() ?? price;
            final num volume = meta['regularMarketVolume'] ?? 0;
            final double chg = price - prevClose;
            final double chgPct = prevClose > 0 ? (chg / prevClose) * 100 : 0.0;
            final double high52 = (meta['fiftyTwoWeekHigh'] as num?)?.toDouble() ?? (price * 1.15);
            final double low52 = (meta['fiftyTwoWeekLow'] as num?)?.toDouble() ?? (price * 0.85);

            if (price > 0) {
              return UsStockQuote(
                symbol: symbol.toUpperCase(),
                price: price,
                change: chg,
                changePct: chgPct,
                dayHigh: dayHigh,
                dayLow: dayLow,
                prevClose: prevClose,
                volume: volume,
                fiftyTwoWeekHigh: high52,
                fiftyTwoWeekLow: low52,
                updatedAt: DateTime.now(),
              );
            }
          }
        }
      } catch (_) {}
    }
    return null;
  }

  /// Official Yahoo Finance Predefined Screener Query
  /// scrId: 'day_gainers', 'day_losers', 'most_actives'
  Future<List<UsStockQuote>> fetchPredefinedScreener(String scrId, {int count = 25}) async {
    final urls = [
      'https://query1.finance.yahoo.com/v1/finance/screener/predefined/saved?formatted=false&scrIds=$scrId&count=$count',
      'https://query2.finance.yahoo.com/v1/finance/screener/predefined/saved?formatted=false&scrIds=$scrId&count=$count',
    ];

    for (final url in urls) {
      try {
        final resp = await http.get(
          Uri.parse(url),
          headers: {
            'User-Agent':
                'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0.0.0 Safari/537.36',
            'Accept': 'application/json',
          },
        ).timeout(const Duration(seconds: 5));

        if (resp.statusCode == 200 && resp.body.isNotEmpty) {
          final data = jsonDecode(resp.body);
          final quotesList = data['finance']?['result']?[0]?['quotes'] as List?;
          if (quotesList != null && quotesList.isNotEmpty) {
            final List<UsStockQuote> list = [];
            for (final it in quotesList) {
              // Intercept authentic exchange session status
              final String? mState = it['marketState']?.toString();
              if (mState != null && mState.isNotEmpty) {
                recordExchangeState(mState);
              }

              final sym = it['symbol']?.toString().toUpperCase();
              final double price = (it['regularMarketPrice'] as num?)?.toDouble() ?? 0.0;
              if (sym != null && price > 0) {
                final double prev = (it['regularMarketPreviousClose'] as num?)?.toDouble() ?? price;
                final double chg = (it['regularMarketChange'] as num?)?.toDouble() ?? (price - prev);
                final double chgPct = (it['regularMarketChangePercent'] as num?)?.toDouble() ??
                    (prev > 0 ? (chg / prev) * 100 : 0.0);
                final double dayHigh = (it['regularMarketDayHigh'] as num?)?.toDouble() ?? price;
                final double dayLow = (it['regularMarketDayLow'] as num?)?.toDouble() ?? price;
                final num volume = it['regularMarketVolume'] ?? 0;
                final double high52 = (it['fiftyTwoWeekHigh'] as num?)?.toDouble() ?? (price * 1.15);
                final double low52 = (it['fiftyTwoWeekLow'] as num?)?.toDouble() ?? (price * 0.85);
                final String? name = it['shortName']?.toString() ?? it['longName']?.toString();

                final quote = UsStockQuote(
                  symbol: sym,
                  name: name,
                  price: price,
                  change: chg,
                  changePct: chgPct,
                  dayHigh: dayHigh,
                  dayLow: dayLow,
                  prevClose: prev,
                  volume: volume,
                  fiftyTwoWeekHigh: high52,
                  fiftyTwoWeekLow: low52,
                  updatedAt: DateTime.now(),
                );
                list.add(quote);
                _cache[sym] = quote;
              }
            }
            if (list.isNotEmpty) {
              notifyListeners();
              return list;
            }
          }
        }
      } catch (_) {}
    }
    return [];
  }
}
