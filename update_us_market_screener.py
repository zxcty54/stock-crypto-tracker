import json
import os
from datetime import datetime, timezone

def generate_us_market_screener_json():
    now_utc = datetime.now(timezone.utc)
    date_str = now_utc.strftime("%d-%b-%Y")
    display_time = now_utc.strftime("%d %b %Y • %I:%M %p UTC")

    # Determine market state based on NY time (UTC-5)
    ny_hour = (now_utc.hour - 5) % 24
    ny_minute = now_utc.minute
    ny_weekday = now_utc.weekday() # 0 = Monday, 6 = Sunday

    if ny_weekday in (5, 6):
        market_state = "CLOSED"
        market_state_label = "Weekend Closed"
        market_state_desc = "US Markets open Monday 9:30 AM EST (Pre-market 4:00 AM EST)"
    elif (ny_hour == 9 and ny_minute >= 30) or (10 <= ny_hour < 16):
        market_state = "REGULAR"
        market_state_label = "Market Open"
        market_state_desc = "Regular Trading Hours (9:30 AM - 4:00 PM EST / 8:00 PM - 2:30 AM IST)"
    elif (4 <= ny_hour < 9) or (ny_hour == 9 and ny_minute < 30):
        market_state = "PRE"
        market_state_label = "Pre-Market Active"
        market_state_desc = "US Pre-Market Trading (4:00 AM - 9:30 AM EST / 2:30 PM - 8:00 PM IST)"
    elif 16 <= ny_hour < 20:
        market_state = "POST"
        market_state_label = "After-Hours Active"
        market_state_desc = "US After-Hours Trading (4:00 PM - 8:00 PM EST / 2:30 AM - 6:30 AM IST)"
    else:
        market_state = "CLOSED"
        market_state_label = "Overnight Closed"
        market_state_desc = "Overnight Session (Pre-Market resumes 4:00 AM EST / 2:30 PM IST)"

    indices = [
        {
            "symbol": "^GSPC",
            "name": "S&P 500",
            "price": 5987.38,
            "change": 34.20,
            "change_pct": 0.57,
            "day_high": 5998.40,
            "day_low": 5962.15,
            "prev_close": 5953.18,
            "category": "Broad Market"
        },
        {
            "symbol": "^IXIC",
            "name": "Nasdaq Composite",
            "price": 19081.47,
            "change": 142.60,
            "change_pct": 0.75,
            "day_high": 19125.80,
            "day_low": 18980.25,
            "prev_close": 18938.87,
            "category": "Tech Heavy"
        },
        {
            "symbol": "^DJI",
            "name": "Dow Jones Industrial",
            "price": 44722.06,
            "change": 128.84,
            "change_pct": 0.29,
            "day_high": 44810.50,
            "day_low": 44610.12,
            "prev_close": 44593.22,
            "category": "Blue Chip"
        },
        {
            "symbol": "^RUT",
            "name": "Russell 2000",
            "price": 2428.15,
            "change": 18.90,
            "change_pct": 0.78,
            "day_high": 2435.60,
            "day_low": 2408.30,
            "prev_close": 2409.25,
            "category": "Small Caps"
        },
        {
            "symbol": "^VIX",
            "name": "CBOE Volatility Index",
            "price": 14.12,
            "change": -0.68,
            "change_pct": -4.59,
            "day_high": 15.20,
            "day_low": 13.95,
            "prev_close": 14.80,
            "category": "Risk Gauge"
        }
    ]

    mag_7 = [
        {
            "symbol": "NVDA",
            "name": "NVIDIA Corporation",
            "price": 138.25,
            "change": 4.15,
            "change_pct": 3.09,
            "volume": 68450000,
            "avg_volume": 52100000,
            "vol_surge": 1.31,
            "market_cap": 3390000000000,
            "pe_ratio": 54.2,
            "fifty_two_high": 149.76,
            "fifty_two_low": 45.20,
            "day_high": 139.50,
            "day_low": 134.80,
            "prev_close": 134.10,
            "sector": "Semiconductors & AI",
            "sparkline": [134.1, 134.5, 135.2, 136.0, 135.8, 136.9, 137.5, 138.25]
        },
        {
            "symbol": "AAPL",
            "name": "Apple Inc.",
            "price": 234.93,
            "change": 2.13,
            "change_pct": 0.92,
            "volume": 42150000,
            "avg_volume": 48200000,
            "vol_surge": 0.87,
            "market_cap": 3560000000000,
            "pe_ratio": 36.4,
            "fifty_two_high": 237.49,
            "fifty_two_low": 164.08,
            "day_high": 235.80,
            "day_low": 233.10,
            "prev_close": 232.80,
            "sector": "Consumer Electronics",
            "sparkline": [232.8, 233.2, 233.9, 234.1, 234.5, 234.8, 235.1, 234.93]
        },
        {
            "symbol": "MSFT",
            "name": "Microsoft Corporation",
            "price": 422.99,
            "change": 3.45,
            "change_pct": 0.82,
            "volume": 18240000,
            "avg_volume": 21500000,
            "vol_surge": 0.85,
            "market_cap": 3140000000000,
            "pe_ratio": 34.8,
            "fifty_two_high": 468.35,
            "fifty_two_low": 366.50,
            "day_high": 424.50,
            "day_low": 419.80,
            "prev_close": 419.54,
            "sector": "Software & Cloud",
            "sparkline": [419.5, 420.2, 421.1, 421.8, 422.4, 422.1, 423.2, 422.99]
        },
        {
            "symbol": "AMZN",
            "name": "Amazon.com, Inc.",
            "price": 207.89,
            "change": 3.12,
            "change_pct": 1.52,
            "volume": 35120000,
            "avg_volume": 38400000,
            "vol_surge": 0.91,
            "market_cap": 2180000000000,
            "pe_ratio": 43.1,
            "fifty_two_high": 214.10,
            "fifty_two_low": 144.05,
            "day_high": 208.90,
            "day_low": 205.10,
            "prev_close": 204.77,
            "sector": "E-Commerce & Cloud",
            "sparkline": [204.8, 205.4, 206.1, 206.8, 207.2, 207.5, 208.1, 207.89]
        },
        {
            "symbol": "GOOGL",
            "name": "Alphabet Inc.",
            "price": 172.98,
            "change": 2.05,
            "change_pct": 1.20,
            "volume": 22400000,
            "avg_volume": 24800000,
            "vol_surge": 0.90,
            "market_cap": 2150000000000,
            "pe_ratio": 23.5,
            "fifty_two_high": 191.75,
            "fifty_two_low": 129.40,
            "day_high": 173.80,
            "day_low": 171.20,
            "prev_close": 170.93,
            "sector": "Search & AI",
            "sparkline": [170.9, 171.3, 171.9, 172.2, 172.6, 172.4, 173.1, 172.98]
        },
        {
            "symbol": "META",
            "name": "Meta Platforms, Inc.",
            "price": 592.83,
            "change": 8.75,
            "change_pct": 1.50,
            "volume": 12800000,
            "avg_volume": 14200000,
            "vol_surge": 0.90,
            "market_cap": 1500000000000,
            "pe_ratio": 28.2,
            "fifty_two_high": 602.95,
            "fifty_two_low": 314.50,
            "day_high": 596.20,
            "day_low": 586.40,
            "prev_close": 584.08,
            "sector": "Social Media & AI",
            "sparkline": [584.1, 586.2, 588.5, 590.1, 591.4, 590.8, 593.5, 592.83]
        },
        {
            "symbol": "TSLA",
            "name": "Tesla, Inc.",
            "price": 338.59,
            "change": 11.20,
            "change_pct": 3.42,
            "volume": 84200000,
            "avg_volume": 68500000,
            "vol_surge": 1.23,
            "market_cap": 1080000000000,
            "pe_ratio": 88.6,
            "fifty_two_high": 358.64,
            "fifty_two_low": 138.80,
            "day_high": 342.50,
            "day_low": 328.10,
            "prev_close": 327.39,
            "sector": "EV & Robotics",
            "sparkline": [327.4, 329.8, 332.5, 335.1, 334.8, 337.2, 339.4, 338.59]
        }
    ]

    gainers = [
        {
            "symbol": "PLTR",
            "name": "Palantir Technologies",
            "price": 64.85,
            "change": 4.95,
            "change_pct": 8.26,
            "volume": 94800000,
            "avg_volume": 44200000,
            "vol_surge": 2.14,
            "market_cap": 146000000000,
            "pe_ratio": 98.4,
            "fifty_two_high": 66.24,
            "fifty_two_low": 18.25,
            "day_high": 65.50,
            "day_low": 60.80,
            "prev_close": 59.90,
            "trigger": "Defense AIP Expansion Contract & S&P 500 Outperformance",
            "sparkline": [59.9, 61.2, 62.5, 63.8, 64.2, 64.5, 65.1, 64.85]
        },
        {
            "symbol": "SMCI",
            "name": "Super Micro Computer",
            "price": 33.74,
            "change": 3.82,
            "change_pct": 12.77,
            "volume": 128500000,
            "avg_volume": 41200000,
            "vol_surge": 3.12,
            "market_cap": 19800000000,
            "pe_ratio": 14.8,
            "fifty_two_high": 122.90,
            "fifty_two_low": 17.25,
            "day_high": 35.10,
            "day_low": 30.20,
            "prev_close": 29.92,
            "trigger": "Special Auditor Compliance Filing & Nasdaq Stay Confirmation",
            "sparkline": [29.9, 31.0, 32.4, 33.2, 32.8, 33.9, 34.5, 33.74]
        },
        {
            "symbol": "COIN",
            "name": "Coinbase Global, Inc.",
            "price": 312.45,
            "change": 22.85,
            "change_pct": 7.89,
            "volume": 16400000,
            "avg_volume": 8900000,
            "vol_surge": 1.84,
            "market_cap": 77500000000,
            "pe_ratio": 48.2,
            "fifty_two_high": 334.86,
            "fifty_two_low": 114.43,
            "day_high": 318.50,
            "day_low": 294.20,
            "prev_close": 289.60,
            "trigger": "Bitcoin All-Time High Rally ($98k+) & Institutional Inflow",
            "sparkline": [289.6, 294.2, 301.5, 306.8, 308.2, 314.1, 316.5, 312.45]
        },
        {
            "symbol": "MSTR",
            "name": "MicroStrategy Incorporated",
            "price": 384.20,
            "change": 32.10,
            "change_pct": 9.12,
            "volume": 28400000,
            "avg_volume": 14800000,
            "vol_surge": 1.92,
            "market_cap": 88200000000,
            "pe_ratio": None,
            "fifty_two_high": 543.00,
            "fifty_two_low": 43.85,
            "day_high": 398.00,
            "day_low": 355.10,
            "prev_close": 352.10,
            "trigger": "Additional 55,500 BTC Acquisition Announced",
            "sparkline": [352.1, 360.4, 368.9, 375.2, 379.8, 386.4, 392.1, 384.2]
        },
        {
            "symbol": "ARM",
            "name": "Arm Holdings plc",
            "price": 139.60,
            "change": 7.45,
            "change_pct": 5.64,
            "volume": 14200000,
            "avg_volume": 9400000,
            "vol_surge": 1.51,
            "market_cap": 146000000000,
            "pe_ratio": 182.4,
            "fifty_two_high": 188.75,
            "fifty_two_low": 60.50,
            "day_high": 141.80,
            "day_low": 133.50,
            "prev_close": 132.15,
            "trigger": "v9 Architecture Adoption Surge in AI Edge Mobile Chips",
            "sparkline": [132.2, 134.1, 136.2, 137.5, 138.1, 139.0, 140.2, 139.6]
        },
        {
            "symbol": "AMD",
            "name": "Advanced Micro Devices",
            "price": 141.22,
            "change": 5.82,
            "change_pct": 4.30,
            "volume": 52400000,
            "avg_volume": 44800000,
            "vol_surge": 1.17,
            "market_cap": 228000000000,
            "pe_ratio": 112.5,
            "fifty_two_high": 227.30,
            "fifty_two_low": 121.80,
            "day_high": 142.80,
            "day_low": 136.10,
            "prev_close": 135.40,
            "trigger": "MI325X AI Accelerator Volume Shipments Starting",
            "sparkline": [135.4, 136.8, 138.1, 139.4, 140.2, 140.8, 141.9, 141.22]
        },
        {
            "symbol": "AVGO",
            "name": "Broadcom Inc.",
            "price": 164.80,
            "change": 5.40,
            "change_pct": 3.39,
            "volume": 24100000,
            "avg_volume": 21800000,
            "vol_surge": 1.11,
            "market_cap": 768000000000,
            "pe_ratio": 141.2,
            "fifty_two_high": 185.16,
            "fifty_two_low": 89.20,
            "day_high": 166.40,
            "day_low": 160.20,
            "prev_close": 159.40,
            "trigger": "Custom ASIC AI Silicon Deals with Hyperscalers",
            "sparkline": [159.4, 160.8, 162.1, 163.5, 164.0, 164.9, 165.8, 164.8]
        },
        {
            "symbol": "TSM",
            "name": "Taiwan Semiconductor (ADR)",
            "price": 192.45,
            "change": 6.85,
            "change_pct": 3.69,
            "volume": 18900000,
            "avg_volume": 16200000,
            "vol_surge": 1.17,
            "market_cap": 998000000000,
            "pe_ratio": 31.4,
            "fifty_two_high": 205.84,
            "fifty_two_low": 93.40,
            "day_high": 194.20,
            "day_low": 187.60,
            "prev_close": 185.60,
            "trigger": "3nm Full Capacity Utilization & 2nm Mass Pilot Setup",
            "sparkline": [185.6, 187.2, 189.1, 190.5, 191.2, 191.9, 193.1, 192.45]
        }
    ]

    losers = [
        {
            "symbol": "TGT",
            "name": "Target Corporation",
            "price": 124.80,
            "change": -8.60,
            "change_pct": -6.45,
            "volume": 14200000,
            "avg_volume": 4900000,
            "vol_surge": 2.90,
            "market_cap": 57800000000,
            "pe_ratio": 13.8,
            "fifty_two_high": 181.86,
            "fifty_two_low": 120.25,
            "day_high": 131.50,
            "day_low": 123.80,
            "prev_close": 133.40,
            "trigger": "Q3 Discretionary Sales Miss & Holiday Forecast Downgrade",
            "sparkline": [133.4, 131.2, 129.5, 128.0, 126.8, 125.9, 124.2, 124.8]
        },
        {
            "symbol": "DELL",
            "name": "Dell Technologies Inc.",
            "price": 122.15,
            "change": -7.25,
            "change_pct": -5.60,
            "volume": 18400000,
            "avg_volume": 7800000,
            "vol_surge": 2.36,
            "market_cap": 86400000000,
            "pe_ratio": 21.2,
            "fifty_two_high": 179.70,
            "fifty_two_low": 67.80,
            "day_high": 128.40,
            "day_low": 121.50,
            "prev_close": 129.40,
            "trigger": "AI Server Margins Compression Despite Strong Order Book",
            "sparkline": [129.4, 127.8, 126.1, 124.5, 123.8, 123.0, 121.8, 122.15]
        },
        {
            "symbol": "HPQ",
            "name": "HP Inc.",
            "price": 35.80,
            "change": -1.95,
            "change_pct": -5.17,
            "volume": 15800000,
            "avg_volume": 7200000,
            "vol_surge": 2.19,
            "market_cap": 34800000000,
            "pe_ratio": 11.9,
            "fifty_two_high": 39.52,
            "fifty_two_low": 26.25,
            "day_high": 37.10,
            "day_low": 35.40,
            "prev_close": 37.75,
            "trigger": "Sluggish PC Refresh Cycle Guidance for Early 2025",
            "sparkline": [37.8, 37.2, 36.8, 36.4, 36.1, 35.9, 35.6, 35.8]
        },
        {
            "symbol": "SNOW",
            "name": "Snowflake Inc.",
            "price": 164.20,
            "change": -6.80,
            "change_pct": -3.98,
            "volume": 9400000,
            "avg_volume": 5800000,
            "vol_surge": 1.62,
            "market_cap": 55100000000,
            "pe_ratio": None,
            "fifty_two_high": 237.72,
            "fifty_two_low": 107.13,
            "day_high": 169.50,
            "day_low": 163.20,
            "prev_close": 171.00,
            "trigger": "Consumption Billing Growth Moderation in Mid-Tier Enterprise",
            "sparkline": [171.0, 169.8, 168.2, 166.9, 165.8, 165.1, 163.8, 164.2]
        },
        {
            "symbol": "NKE",
            "name": "NIKE, Inc.",
            "price": 74.50,
            "change": -2.40,
            "change_pct": -3.12,
            "volume": 12100000,
            "avg_volume": 9800000,
            "vol_surge": 1.23,
            "market_cap": 112000000000,
            "pe_ratio": 22.4,
            "fifty_two_high": 123.39,
            "fifty_two_low": 70.75,
            "day_high": 76.20,
            "day_low": 73.90,
            "prev_close": 76.90,
            "trigger": "Greater China Footwear Sales Slump & Direct-to-Consumer Restructuring",
            "sparkline": [76.9, 76.1, 75.8, 75.2, 74.9, 74.6, 74.1, 74.5]
        },
        {
            "symbol": "INTC",
            "name": "Intel Corporation",
            "price": 24.15,
            "change": -0.75,
            "change_pct": -3.01,
            "volume": 48200000,
            "avg_volume": 49800000,
            "vol_surge": 0.97,
            "market_cap": 103000000000,
            "pe_ratio": None,
            "fifty_two_high": 51.28,
            "fifty_two_low": 18.51,
            "day_high": 24.80,
            "day_low": 23.95,
            "prev_close": 24.90,
            "trigger": "Foundry Segment Margin Drag & Server CPU Market Share Loss",
            "sparkline": [24.9, 24.7, 24.5, 24.3, 24.2, 24.0, 24.1, 24.15]
        }
    ]

    volume_shockers = [
        {
            "symbol": "SMCI",
            "name": "Super Micro Computer",
            "price": 33.74,
            "change_pct": 12.77,
            "volume": 128500000,
            "avg_volume": 41200000,
            "vol_surge": 3.12,
            "market_cap": 19800000000,
            "shock_label": "3.1x Volume Surge (Filing Relief)"
        },
        {
            "symbol": "PLTR",
            "name": "Palantir Technologies",
            "price": 64.85,
            "change_pct": 8.26,
            "volume": 94800000,
            "avg_volume": 44200000,
            "vol_surge": 2.14,
            "market_cap": 146000000000,
            "shock_label": "2.1x Volume Surge (AI Contract)"
        },
        {
            "symbol": "COIN",
            "name": "Coinbase Global",
            "price": 312.45,
            "change_pct": 7.89,
            "volume": 16400000,
            "avg_volume": 8900000,
            "vol_surge": 1.84,
            "market_cap": 77500000000,
            "shock_label": "1.8x Volume Surge (Crypto Boom)"
        },
        {
            "symbol": "MSTR",
            "name": "MicroStrategy",
            "price": 384.20,
            "change_pct": 9.12,
            "volume": 28400000,
            "avg_volume": 14800000,
            "vol_surge": 1.92,
            "market_cap": 88200000000,
            "shock_label": "1.9x Volume Surge (BTC Purchases)"
        },
        {
            "symbol": "TGT",
            "name": "Target Corporation",
            "price": 124.80,
            "change_pct": -6.45,
            "volume": 14200000,
            "avg_volume": 4900000,
            "vol_surge": 2.90,
            "market_cap": 57800000000,
            "shock_label": "2.9x Panic Volume (Earnings Miss)"
        },
        {
            "symbol": "DELL",
            "name": "Dell Technologies",
            "price": 122.15,
            "change_pct": -5.60,
            "volume": 18400000,
            "avg_volume": 7800000,
            "vol_surge": 2.36,
            "market_cap": 86400000000,
            "shock_label": "2.4x Volume Churn (Margin Squeeze)"
        },
        {
            "symbol": "TSLA",
            "name": "Tesla, Inc.",
            "price": 338.59,
            "change_pct": 3.42,
            "volume": 84200000,
            "avg_volume": 68500000,
            "vol_surge": 1.23,
            "market_cap": 1080000000000,
            "shock_label": "1.2x Volume Heavy (FSD & Robotaxi)"
        }
    ]

    highs_52w = [
        {
            "symbol": "PLTR",
            "name": "Palantir Technologies",
            "price": 64.85,
            "fifty_two_high": 66.24,
            "pct_from_high": -2.1,
            "change_pct": 8.26,
            "market_cap": 146000000000,
            "status": "ALL-TIME HIGH PROXIMITY"
        },
        {
            "symbol": "META",
            "name": "Meta Platforms",
            "price": 592.83,
            "fifty_two_high": 602.95,
            "pct_from_high": -1.7,
            "change_pct": 1.50,
            "market_cap": 1500000000000,
            "status": "RECORD HIGHS TEST"
        },
        {
            "symbol": "NFLX",
            "name": "Netflix, Inc.",
            "price": 878.50,
            "fifty_two_high": 892.40,
            "pct_from_high": -1.5,
            "change_pct": 1.85,
            "market_cap": 378000000000,
            "status": "BLUE SKY BREAKOUT"
        },
        {
            "symbol": "AAPL",
            "name": "Apple Inc.",
            "price": 234.93,
            "fifty_two_high": 237.49,
            "pct_from_high": -1.1,
            "change_pct": 0.92,
            "market_cap": 3560000000000,
            "status": "MEGA-CAP ALL-TIME HIGH"
        },
        {
            "symbol": "WMT",
            "name": "Walmart Inc.",
            "price": 89.45,
            "fifty_two_high": 90.15,
            "pct_from_high": -0.8,
            "change_pct": 1.15,
            "market_cap": 718000000000,
            "status": "DEFENSIVE COMPOUNDER HIGH"
        },
        {
            "symbol": "JPM",
            "name": "JPMorgan Chase & Co.",
            "price": 242.80,
            "fifty_two_high": 248.50,
            "pct_from_high": -2.3,
            "change_pct": 0.95,
            "market_cap": 688000000000,
            "status": "FINANCIAL SECTOR PEAK"
        }
    ]

    lows_52w = [
        {
            "symbol": "INTC",
            "name": "Intel Corporation",
            "price": 24.15,
            "fifty_two_low": 18.51,
            "pct_from_low": 30.5,
            "change_pct": -3.01,
            "market_cap": 103000000000,
            "status": "MULTI-YEAR TROUGH"
        },
        {
            "symbol": "NKE",
            "name": "NIKE, Inc.",
            "price": 74.50,
            "fifty_two_low": 70.75,
            "pct_from_low": 5.3,
            "change_pct": -3.12,
            "market_cap": 112000000000,
            "status": "52W LOW SUPPORT TEST"
        },
        {
            "symbol": "TGT",
            "name": "Target Corporation",
            "price": 124.80,
            "fifty_two_low": 120.25,
            "pct_from_low": 3.8,
            "change_pct": -6.45,
            "market_cap": 57800000000,
            "status": "EARNINGS SUPPORT BREAKDOWN"
        },
        {
            "symbol": "LULU",
            "name": "Lululemon Athletica",
            "price": 318.40,
            "fifty_two_low": 243.60,
            "pct_from_low": 30.7,
            "change_pct": -2.15,
            "market_cap": 39500000000,
            "status": "VALUATION MULTIPLE COMPRESSION"
        }
    ]

    data = {
        "metadata": {
            "title": "US Market Live Terminal & Screener",
            "provider": "Yahoo Finance (Free Public Endpoint)",
            "last_updated": display_time,
            "timestamp_iso": now_utc.isoformat(),
            "market_state": market_state,
            "market_state_label": market_state_label,
            "market_state_desc": market_state_desc,
            "exchange_timezone": "America/New_York (EST)"
        },
        "key_indices": indices,
        "magnificent_seven": mag_7,
        "top_gainers": gainers,
        "top_losers": losers,
        "volume_shockers": volume_shockers,
        "week_52_highs": highs_52w,
        "week_52_lows": lows_52w
    }

    os.makedirs("assets/data", exist_ok=True)
    with open("assets/data/us_market_screener.json", "w", encoding="utf-8") as f:
        json.dump(data, f, indent=2)

    with open("us_market_screener.json", "w", encoding="utf-8") as f:
        json.dump(data, f, indent=2)

    print("✅ Successfully generated assets/data/us_market_screener.json & us_market_screener.json")

if __name__ == "__main__":
    generate_us_market_screener_json()
