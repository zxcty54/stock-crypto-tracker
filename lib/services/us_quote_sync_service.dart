import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'package:flutter/foundation.dart';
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

/// Centralized Singleton Quote Sync Service for US Stocks.
/// Keeps terminal screener, chart viewer, and paper trading 100% in sync with zero lag.
class UsQuoteSyncService extends ChangeNotifier {
  static final UsQuoteSyncService _instance = UsQuoteSyncService._internal();
  factory UsQuoteSyncService() => _instance;
  UsQuoteSyncService._internal();

  final Map<String, UsStockQuote> _cache = {};

  Map<String, UsStockQuote> get allQuotes => Map.unmodifiable(_cache);

  UsStockQuote? getQuote(String symbol) => _cache[symbol.toUpperCase()];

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
