import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

class UsPosition {
  final String id;
  final String symbol;
  final String name;
  final String side; // 'BUY' or 'SELL'
  final double entryPrice;
  final double shares;
  final DateTime entryTime;
  double currentPrice;

  UsPosition({
    required this.id,
    required this.symbol,
    required this.name,
    required this.side,
    required this.entryPrice,
    required this.shares,
    required this.entryTime,
    required this.currentPrice,
  });

  double get investedAmount => entryPrice * shares;

  double get currentValue => currentPrice * shares;

  double get unrealizedPnl {
    if (side == 'BUY') {
      return (currentPrice - entryPrice) * shares;
    } else {
      // Short position
      return (entryPrice - currentPrice) * shares;
    }
  }

  double get unrealizedPnlPct {
    if (investedAmount == 0) return 0.0;
    return (unrealizedPnl / investedAmount) * 100;
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'symbol': symbol,
        'name': name,
        'side': side,
        'entryPrice': entryPrice,
        'shares': shares,
        'entryTime': entryTime.toIso8601String(),
        'currentPrice': currentPrice,
      };

  factory UsPosition.fromJson(Map<String, dynamic> json) => UsPosition(
        id: json['id'] ?? '',
        symbol: json['symbol'] ?? '',
        name: json['name'] ?? '',
        side: json['side'] ?? 'BUY',
        entryPrice: (json['entryPrice'] as num?)?.toDouble() ?? 0.0,
        shares: (json['shares'] as num?)?.toDouble() ?? 1.0,
        entryTime: DateTime.tryParse(json['entryTime'] ?? '') ?? DateTime.now(),
        currentPrice: (json['currentPrice'] as num?)?.toDouble() ??
            (json['entryPrice'] as num?)?.toDouble() ??
            0.0,
      );
}

class UsClosedTrade {
  final String id;
  final String symbol;
  final String name;
  final String side;
  final double entryPrice;
  final double exitPrice;
  final double shares;
  final DateTime entryTime;
  final DateTime exitTime;
  final double realizedPnl;

  UsClosedTrade({
    required this.id,
    required this.symbol,
    required this.name,
    required this.side,
    required this.entryPrice,
    required this.exitPrice,
    required this.shares,
    required this.entryTime,
    required this.exitTime,
    required this.realizedPnl,
  });

  double get investedAmount => entryPrice * shares;
  double get realizedPnlPct => investedAmount > 0 ? (realizedPnl / investedAmount) * 100 : 0.0;

  Map<String, dynamic> toJson() => {
        'id': id,
        'symbol': symbol,
        'name': name,
        'side': side,
        'entryPrice': entryPrice,
        'exitPrice': exitPrice,
        'shares': shares,
        'entryTime': entryTime.toIso8601String(),
        'exitTime': exitTime.toIso8601String(),
        'realizedPnl': realizedPnl,
      };

  factory UsClosedTrade.fromJson(Map<String, dynamic> json) => UsClosedTrade(
        id: json['id'] ?? '',
        symbol: json['symbol'] ?? '',
        name: json['name'] ?? '',
        side: json['side'] ?? 'BUY',
        entryPrice: (json['entryPrice'] as num?)?.toDouble() ?? 0.0,
        exitPrice: (json['exitPrice'] as num?)?.toDouble() ?? 0.0,
        shares: (json['shares'] as num?)?.toDouble() ?? 1.0,
        entryTime: DateTime.tryParse(json['entryTime'] ?? '') ?? DateTime.now(),
        exitTime: DateTime.tryParse(json['exitTime'] ?? '') ?? DateTime.now(),
        realizedPnl: (json['realizedPnl'] as num?)?.toDouble() ?? 0.0,
      );
}

class UsPaperTradingService extends ChangeNotifier {
  static final UsPaperTradingService _instance = UsPaperTradingService._internal();
  factory UsPaperTradingService() => _instance;
  UsPaperTradingService._internal() {
    _loadState();
  }

  static const double kDefaultStartingCash = 100000.0; // $100,000 USD
  double _availableCash = kDefaultStartingCash;
  double _realizedPnl = 0.0;
  List<UsPosition> _positions = [];
  List<UsClosedTrade> _history = [];
  bool _isLoaded = false;

  double get availableCash => _availableCash;
  double get realizedPnl => _realizedPnl;
  List<UsPosition> get positions => List.unmodifiable(_positions);
  List<UsClosedTrade> get history => List.unmodifiable(_history);
  bool get isLoaded => _isLoaded;

  double get totalInvested =>
      _positions.fold(0.0, (sum, p) => sum + p.investedAmount);

  double get totalCurrentStockValue =>
      _positions.fold(0.0, (sum, p) => sum + p.currentValue);

  double get totalUnrealizedPnl =>
      _positions.fold(0.0, (sum, p) => sum + p.unrealizedPnl);

  double get totalPortfolioValue => _availableCash + totalCurrentStockValue;

  double get totalReturnPct {
    const start = kDefaultStartingCash;
    if (start == 0) return 0.0;
    return ((totalPortfolioValue - start) / start) * 100;
  }

  UsPosition? getPositionForSymbol(String symbol) {
    try {
      return _positions.firstWhere((p) => p.symbol.toUpperCase() == symbol.toUpperCase());
    } catch (_) {
      return null;
    }
  }

  Future<void> _loadState() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _availableCash = prefs.getDouble('us_paper_cash') ?? kDefaultStartingCash;
      _realizedPnl = prefs.getDouble('us_paper_realized_pnl') ?? 0.0;

      final posStr = prefs.getString('us_paper_positions');
      if (posStr != null && posStr.isNotEmpty) {
        final List list = jsonDecode(posStr);
        _positions = list.map((e) => UsPosition.fromJson(e)).toList();
      }

      final histStr = prefs.getString('us_paper_history');
      if (histStr != null && histStr.isNotEmpty) {
        final List list = jsonDecode(histStr);
        _history = list.map((e) => UsClosedTrade.fromJson(e)).toList();
      }
    } catch (_) {}

    _isLoaded = true;
    notifyListeners();
  }

  Future<void> _saveState() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setDouble('us_paper_cash', _availableCash);
      await prefs.setDouble('us_paper_realized_pnl', _realizedPnl);
      await prefs.setString(
          'us_paper_positions', jsonEncode(_positions.map((e) => e.toJson()).toList()));
      await prefs.setString(
          'us_paper_history', jsonEncode(_history.map((e) => e.toJson()).toList()));
    } catch (_) {}
  }

  // 🎯 Execute Buy or Short Sell
  bool executeOrder({
    required String symbol,
    required String name,
    required String side, // 'BUY' or 'SELL'
    required double price,
    required double shares,
  }) {
    if (price <= 0 || shares <= 0) return false;
    final totalCost = price * shares;

    if (side == 'BUY') {
      if (totalCost > _availableCash) return false;
      _availableCash -= totalCost;
    } else {
      // For short selling, require 100% margin
      if (totalCost > _availableCash) return false;
      _availableCash -= totalCost;
    }

    final newPos = UsPosition(
      id: "US_${DateTime.now().millisecondsSinceEpoch}",
      symbol: symbol.toUpperCase(),
      name: name,
      side: side,
      entryPrice: price,
      shares: shares,
      entryTime: DateTime.now(),
      currentPrice: price,
    );

    // If already holding position in same side, average down/up
    final existingIdx = _positions.indexWhere((p) => p.symbol == symbol.toUpperCase());
    if (existingIdx >= 0 && _positions[existingIdx].side == side) {
      final existing = _positions[existingIdx];
      final totalShares = existing.shares + shares;
      final avgPrice =
          ((existing.entryPrice * existing.shares) + (price * shares)) / totalShares;
      _positions[existingIdx] = UsPosition(
        id: existing.id,
        symbol: existing.symbol,
        name: existing.name,
        side: existing.side,
        entryPrice: avgPrice,
        shares: totalShares,
        entryTime: existing.entryTime,
        currentPrice: price,
      );
    } else {
      _positions.insert(0, newPos);
    }

    _saveState();
    notifyListeners();
    return true;
  }

  // 🏁 Close / Square Off Position
  bool closePosition(String positionId, double currentExitPrice) {
    final idx = _positions.indexWhere((p) => p.id == positionId);
    if (idx < 0) return false;

    final pos = _positions[idx];
    double pnl = 0.0;
    if (pos.side == 'BUY') {
      pnl = (currentExitPrice - pos.entryPrice) * pos.shares;
      _availableCash += (pos.entryPrice * pos.shares) + pnl;
    } else {
      pnl = (pos.entryPrice - currentExitPrice) * pos.shares;
      _availableCash += (pos.entryPrice * pos.shares) + pnl;
    }

    _realizedPnl += pnl;

    _history.insert(
      0,
      UsClosedTrade(
        id: "CLOSED_${DateTime.now().millisecondsSinceEpoch}",
        symbol: pos.symbol,
        name: pos.name,
        side: pos.side,
        entryPrice: pos.entryPrice,
        exitPrice: currentExitPrice,
        shares: pos.shares,
        entryTime: pos.entryTime,
        exitTime: DateTime.now(),
        realizedPnl: pnl,
      ),
    );

    _positions.removeAt(idx);
    _saveState();
    notifyListeners();
    return true;
  }

  // 🔄 Update prices from live polling
  void updatePrices(Map<String, double> livePrices) {
    bool changed = false;
    for (final pos in _positions) {
      if (livePrices.containsKey(pos.symbol)) {
        final newP = livePrices[pos.symbol]!;
        if ((newP - pos.currentPrice).abs() > 0.001) {
          pos.currentPrice = newP;
          changed = true;
        }
      }
    }
    if (changed) {
      notifyListeners();
    }
  }

  // 💰 Top-Up / Reload Funds
  void reloadFunds(double amount) {
    if (amount <= 0) return;
    _availableCash += amount;
    _saveState();
    notifyListeners();
  }

  // ⚠️ Reset Ledger & Reset Virtual Balance to $100k
  void resetWallet({double initialCash = kDefaultStartingCash}) {
    _availableCash = initialCash;
    _realizedPnl = 0.0;
    _positions.clear();
    _history.clear();
    _saveState();
    notifyListeners();
  }
}
