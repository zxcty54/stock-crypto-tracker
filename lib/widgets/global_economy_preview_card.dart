import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import '../screens/global_economy_radar_screen.dart';

class GlobalEconomyPreviewCard extends StatefulWidget {
  const GlobalEconomyPreviewCard({super.key});

  @override
  State<GlobalEconomyPreviewCard> createState() =>
      _GlobalEconomyPreviewCardState();
}

class _GlobalEconomyPreviewCardState extends State<GlobalEconomyPreviewCard> {
  String _usText = "US: 54.9 PMI";
  String _euText = "EU: 46.0 Slump";
  String _emText = "Asia: 58.6 Peak";
  String _lastUpdated = "Live Sync";

  static const List<String> remoteUrls = [
    'https://raw.githubusercontent.com/zxcty54/stock-crypto-tracker/arena/7c56217e-stock-crypto-tracker/assets/data/global_economy_radar.json',
    'https://raw.githubusercontent.com/zxcty54/stock-crypto-tracker/arena/7c56217e-stock-crypto-tracker/global_economy_radar.json',
    'https://raw.githubusercontent.com/zxcty54/stock-crypto-tracker/main/assets/data/global_economy_radar.json',
    'https://raw.githubusercontent.com/zxcty54/stock-crypto-tracker/main/global_economy_radar.json',
  ];

  @override
  void initState() {
    super.initState();
    _loadPreviewStats();
  }

  Future<void> _loadPreviewStats() async {
    // 1. Instant cold-boot from bundled local asset
    try {
      final jsonStr = await rootBundle
          .loadString('assets/data/global_economy_radar.json');
      final data = jsonDecode(jsonStr);
      if (data is Map<String, dynamic>) {
        _applyData(data);
      }
    } catch (_) {}

    // 2. Background live telemetry fetch from CDN
    for (final url in remoteUrls) {
      try {
        final uri = Uri.parse("$url?t=${DateTime.now().millisecondsSinceEpoch}");
        final resp = await http.get(
          uri,
          headers: {
            'Cache-Control': 'no-cache, no-store, must-revalidate',
            'Pragma': 'no-cache',
            'Accept': 'application/json',
          },
        ).timeout(const Duration(seconds: 4));

        if (resp.statusCode == 200 && resp.body.isNotEmpty) {
          final data = jsonDecode(utf8.decode(resp.bodyBytes));
          if (data is Map<String, dynamic> && data['executive_hud'] != null) {
            _applyData(data);
            break;
          }
        }
      } catch (_) {}
    }
  }

  void _applyData(Map<String, dynamic> data) {
    if (!mounted) return;
    final hud = data['executive_hud'] as Map<String, dynamic>?;
    final meta = data['metadata'] as Map<String, dynamic>?;

    if (hud != null) {
      final pillars = (hud['core_pillars'] as List<dynamic>? ?? []);
      String us = _usText;
      String eu = _euText;
      String em = _emText;

      for (var p in pillars) {
        final id = p['region_id']?.toString().toLowerCase() ?? '';
        final pmi = p['growth_pmi'];
        if (id == 'us' && pmi != null) {
          final status = p['status_type'] == 'EXPANSION' ? 'PMI' : 'Drag';
          us = "US: $pmi $status";
        } else if ((id == 'europe' || id == 'eu') && pmi != null) {
          final status = p['status_type'] == 'EXPANSION' ? 'Exp' : 'Slump';
          eu = "EU: $pmi $status";
        } else if ((id == 'em_india' || id == 'india') && pmi != null) {
          em = "Asia: $pmi Peak";
        }
      }

      setState(() {
        _usText = us;
        _euText = eu;
        _emText = em;
        final updatedStr = meta?['last_updated']?.toString();
        if (updatedStr != null && updatedStr.isNotEmpty) {
          _lastUpdated = updatedStr;
        }
      });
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
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => const GlobalEconomyRadarScreen(),
              ),
            );
          },
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF131B2A), Color(0xFF0F1726)],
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
                // Top Header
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
                            Icons.public_rounded,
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
                                  "GLOBAL ECONOMY RADAR",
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
                                      horizontal: 5, vertical: 1.5),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF00FF88)
                                        .withOpacity(0.15),
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                  child: const Text(
                                    "WORLD MACRO",
                                    style: TextStyle(
                                      color: Color(0xFF00FF88),
                                      fontSize: 8.5,
                                      fontWeight: FontWeight.w900,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            Text(
                              "Where Pressure Builds vs Growth Expands • $_lastUpdated",
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.white54,
                                fontSize: 9.0,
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

                // 3 Highlights Chips Row (Dynamic)
                Row(
                  children: [
                    Expanded(
                      child: _buildMiniStatChip(
                        "US EXPANSION",
                        _usText,
                        const Color(0xFF00E5FF),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: _buildMiniStatChip(
                        "EUROPE SLUMP",
                        _euText,
                        const Color(0xFFFF2A6D),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: _buildMiniStatChip(
                        "ASIA CHINA+1",
                        _emText,
                        const Color(0xFF00FF88),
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

  Widget _buildMiniStatChip(String tag, String value, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      decoration: BoxDecoration(
        color: const Color(0xFF090D16),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xFF1E2B3E)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            tag,
            style: TextStyle(
              color: color,
              fontSize: 8,
              fontWeight: FontWeight.w900,
              letterSpacing: 0.3,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.robotoMono(
              color: Colors.white,
              fontSize: 10,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}
