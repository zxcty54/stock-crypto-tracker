class UsStockCatalogItem {
  final String symbol;
  final String name;
  final String sector;
  final double defaultPrice;

  const UsStockCatalogItem({
    required this.symbol,
    required this.name,
    required this.sector,
    this.defaultPrice = 150.0,
  });
}

const List<UsStockCatalogItem> kUsStocksMasterCatalog = [
  // Magnificent 7 & Mega Tech
  UsStockCatalogItem(symbol: 'NVDA', name: 'NVIDIA Corporation', sector: 'Semiconductors / AI', defaultPrice: 138.25),
  UsStockCatalogItem(symbol: 'AAPL', name: 'Apple Inc.', sector: 'Consumer Electronics', defaultPrice: 239.58),
  UsStockCatalogItem(symbol: 'MSFT', name: 'Microsoft Corporation', sector: 'Enterprise Software & Cloud', defaultPrice: 428.15),
  UsStockCatalogItem(symbol: 'AMZN', name: 'Amazon.com Inc.', sector: 'E-Commerce & AWS Cloud', defaultPrice: 208.40),
  UsStockCatalogItem(symbol: 'GOOGL', name: 'Alphabet Inc. (Google)', sector: 'Search & Cloud AI', defaultPrice: 180.20),
  UsStockCatalogItem(symbol: 'GOOG', name: 'Alphabet Inc. Class C', sector: 'Search & Cloud AI', defaultPrice: 181.50),
  UsStockCatalogItem(symbol: 'META', name: 'Meta Platforms Inc. (Facebook)', sector: 'Social Media & AI', defaultPrice: 592.80),
  UsStockCatalogItem(symbol: 'TSLA', name: 'Tesla Inc.', sector: 'Electric Vehicles & Clean Energy', defaultPrice: 345.10),

  // AI & Semiconductor Leaders
  UsStockCatalogItem(symbol: 'AMD', name: 'Advanced Micro Devices Inc.', sector: 'Semiconductors & CPU', defaultPrice: 142.30),
  UsStockCatalogItem(symbol: 'AVGO', name: 'Broadcom Inc.', sector: 'Networking & Custom Silicon', defaultPrice: 165.40),
  UsStockCatalogItem(symbol: 'QCOM', name: 'Qualcomm Inc.', sector: 'Mobile Snapdragon Chips', defaultPrice: 160.80),
  UsStockCatalogItem(symbol: 'INTC', name: 'Intel Corporation', sector: 'Semiconductors & Foundry', defaultPrice: 24.15),
  UsStockCatalogItem(symbol: 'ARM', name: 'Arm Holdings plc', sector: 'Semiconductor IP & Architecture', defaultPrice: 132.50),
  UsStockCatalogItem(symbol: 'SMCI', name: 'Super Micro Computer Inc.', sector: 'AI Server Infrastructure', defaultPrice: 32.80),
  UsStockCatalogItem(symbol: 'MU', name: 'Micron Technology Inc.', sector: 'HBM & Memory Semiconductors', defaultPrice: 104.20),
  UsStockCatalogItem(symbol: 'ASML', name: 'ASML Holding NV', sector: 'EUV Lithography Systems', defaultPrice: 720.50),
  UsStockCatalogItem(symbol: 'TSM', name: 'Taiwan Semiconductor Manufacturing (TSMC)', sector: 'Leading Edge Chip Foundry', defaultPrice: 195.40),
  UsStockCatalogItem(symbol: 'AMAT', name: 'Applied Materials Inc.', sector: 'Semiconductor Equipment', defaultPrice: 188.60),
  UsStockCatalogItem(symbol: 'LRCX', name: 'Lam Research Corporation', sector: 'Wafer Fab Equipment', defaultPrice: 76.50),
  UsStockCatalogItem(symbol: 'MRVL', name: 'Marvell Technology Inc.', sector: 'Data Center & Optical Silicon', defaultPrice: 94.30),

  // High Growth Tech, Cloud & SaaS
  UsStockCatalogItem(symbol: 'PLTR', name: 'Palantir Technologies Inc.', sector: 'AI Enterprise & Defense Platform', defaultPrice: 65.40),
  UsStockCatalogItem(symbol: 'CRM', name: 'Salesforce Inc.', sector: 'Enterprise CRM & Cloud', defaultPrice: 330.20),
  UsStockCatalogItem(symbol: 'ORCL', name: 'Oracle Corporation', sector: 'Database & Cloud Infrastructure', defaultPrice: 191.80),
  UsStockCatalogItem(symbol: 'ADBE', name: 'Adobe Inc.', sector: 'Creative Software & Digital Media', defaultPrice: 512.40),
  UsStockCatalogItem(symbol: 'NOW', name: 'ServiceNow Inc.', sector: 'Enterprise Workflow Automation', defaultPrice: 1040.50),
  UsStockCatalogItem(symbol: 'SNOW', name: 'Snowflake Inc.', sector: 'Cloud Data Warehouse', defaultPrice: 172.60),
  UsStockCatalogItem(symbol: 'CRWD', name: 'CrowdStrike Holdings Inc.', sector: 'Cloud Cybersecurity', defaultPrice: 358.90),
  UsStockCatalogItem(symbol: 'PANW', name: 'Palo Alto Networks Inc.', sector: 'Next-Gen Cybersecurity', defaultPrice: 395.20),
  UsStockCatalogItem(symbol: 'DDOG', name: 'Datadog Inc.', sector: 'Cloud Monitoring & Observability', defaultPrice: 148.50),
  UsStockCatalogItem(symbol: 'NET', name: 'Cloudflare Inc.', sector: 'Edge Cloud & Web Security', defaultPrice: 108.40),
  UsStockCatalogItem(symbol: 'MDB', name: 'MongoDB Inc.', sector: 'Modern Document Database', defaultPrice: 310.20),
  UsStockCatalogItem(symbol: 'SHOP', name: 'Shopify Inc.', sector: 'E-Commerce Merchant Infrastructure', defaultPrice: 112.80),

  // Streaming, Gaming & Consumer Internet
  UsStockCatalogItem(symbol: 'NFLX', name: 'Netflix Inc.', sector: 'Streaming Entertainment', defaultPrice: 885.60),
  UsStockCatalogItem(symbol: 'DIS', name: 'The Walt Disney Company', sector: 'Entertainment, Parks & Media', defaultPrice: 116.40),
  UsStockCatalogItem(symbol: 'SPOT', name: 'Spotify Technology SA', sector: 'Audio Streaming & Podcasts', defaultPrice: 472.30),
  UsStockCatalogItem(symbol: 'UBER', name: 'Uber Technologies Inc.', sector: 'Mobility & Delivery Platform', defaultPrice: 74.50),
  UsStockCatalogItem(symbol: 'ABNB', name: 'Airbnb Inc.', sector: 'Travel Accommodation Platform', defaultPrice: 138.20),
  UsStockCatalogItem(symbol: 'DASH', name: 'DoorDash Inc.', sector: 'Local Logistics & Food Delivery', defaultPrice: 174.50),
  UsStockCatalogItem(symbol: 'RBLX', name: 'Roblox Corporation', sector: 'Immersive Gaming Metaverse', defaultPrice: 54.20),
  UsStockCatalogItem(symbol: 'EA', name: 'Electronic Arts Inc.', sector: 'Interactive Video Games', defaultPrice: 165.10),
  UsStockCatalogItem(symbol: 'TTD', name: 'The Trade Desk Inc.', sector: 'Programmatic Digital Advertising', defaultPrice: 128.40),

  // Crypto, Fintech & Digital Assets
  UsStockCatalogItem(symbol: 'COIN', name: 'Coinbase Global Inc.', sector: 'Cryptocurrency Exchange', defaultPrice: 325.80),
  UsStockCatalogItem(symbol: 'MSTR', name: 'MicroStrategy Inc.', sector: 'Bitcoin Treasury Company', defaultPrice: 388.40),
  UsStockCatalogItem(symbol: 'HOOD', name: 'Robinhood Markets Inc.', sector: 'Retail Trading & Crypto App', defaultPrice: 36.50),
  UsStockCatalogItem(symbol: 'MARA', name: 'MARA Holdings (Marathon Digital)', sector: 'Bitcoin Mining Infrastructure', defaultPrice: 26.40),
  UsStockCatalogItem(symbol: 'RIOT', name: 'Riot Platforms Inc.', sector: 'Bitcoin Mining & Data Center', defaultPrice: 12.80),
  UsStockCatalogItem(symbol: 'CLSK', name: 'CleanSpark Inc.', sector: 'Clean Energy Bitcoin Mining', defaultPrice: 14.50),
  UsStockCatalogItem(symbol: 'SQ', name: 'Block Inc. (Square / Cash App)', sector: 'Digital Payments & Fintech', defaultPrice: 91.20),
  UsStockCatalogItem(symbol: 'PYPL', name: 'PayPal Holdings Inc.', sector: 'Global Digital Payments', defaultPrice: 85.60),
  UsStockCatalogItem(symbol: 'SOFI', name: 'SoFi Technologies Inc.', sector: 'Digital Banking & Lending', defaultPrice: 15.20),

  // Wall Street & Financial Giants
  UsStockCatalogItem(symbol: 'JPM', name: 'JPMorgan Chase & Co.', sector: 'Global Investment & Retail Banking', defaultPrice: 245.80),
  UsStockCatalogItem(symbol: 'GS', name: 'The Goldman Sachs Group Inc.', sector: 'Investment Banking & Trading', defaultPrice: 595.40),
  UsStockCatalogItem(symbol: 'MS', name: 'Morgan Stanley', sector: 'Wealth Management & Trading', defaultPrice: 132.50),
  UsStockCatalogItem(symbol: 'BAC', name: 'Bank of America Corporation', sector: 'Commercial & Retail Banking', defaultPrice: 46.20),
  UsStockCatalogItem(symbol: 'V', name: 'Visa Inc.', sector: 'Global Payments Processing Network', defaultPrice: 312.40),
  UsStockCatalogItem(symbol: 'MA', name: 'Mastercard Incorporated', sector: 'Global Payments Technology', defaultPrice: 524.60),
  UsStockCatalogItem(symbol: 'BRK.B', name: 'Berkshire Hathaway Inc.', sector: 'Conglomerate & Value Investing', defaultPrice: 478.90),
  UsStockCatalogItem(symbol: 'BLK', name: 'BlackRock Inc.', sector: 'Asset Management & Aladdin', defaultPrice: 1045.00),

  // Aerospace, Defense & Industrial
  UsStockCatalogItem(symbol: 'BA', name: 'The Boeing Company', sector: 'Commercial Jetliners & Defense', defaultPrice: 158.40),
  UsStockCatalogItem(symbol: 'LMT', name: 'Lockheed Martin Corporation', sector: 'Aerospace, F-35 & Defense', defaultPrice: 535.20),
  UsStockCatalogItem(symbol: 'RTX', name: 'RTX Corporation (Raytheon)', sector: 'Aerospace Engines & Defense', defaultPrice: 124.50),
  UsStockCatalogItem(symbol: 'GE', name: 'GE Aerospace', sector: 'Commercial & Military Jet Engines', defaultPrice: 188.90),
  UsStockCatalogItem(symbol: 'CAT', name: 'Caterpillar Inc.', sector: 'Heavy Construction & Mining Equipment', defaultPrice: 405.60),

  // Retail, Consumer & Food Giants
  UsStockCatalogItem(symbol: 'WMT', name: 'Walmart Inc.', sector: 'Omnichannel Supercenter Retail', defaultPrice: 91.50),
  UsStockCatalogItem(symbol: 'COST', name: 'Costco Wholesale Corporation', sector: 'Membership Warehouse Club', defaultPrice: 980.20),
  UsStockCatalogItem(symbol: 'TGT', name: 'Target Corporation', sector: 'Discount Department Stores', defaultPrice: 134.80),
  UsStockCatalogItem(symbol: 'HD', name: 'The Home Depot Inc.', sector: 'Home Improvement Retail', defaultPrice: 412.50),
  UsStockCatalogItem(symbol: 'MCD', name: "McDonald's Corporation", sector: 'Global Fast Food Restaurants', defaultPrice: 295.40),
  UsStockCatalogItem(symbol: 'SBUX', name: 'Starbucks Corporation', sector: 'Specialty Coffee Chains', defaultPrice: 101.20),
  UsStockCatalogItem(symbol: 'NKE', name: 'NIKE Inc.', sector: 'Athletic Footwear & Apparel', defaultPrice: 78.40),
  UsStockCatalogItem(symbol: 'KO', name: 'The Coca-Cola Company', sector: 'Non-Alcoholic Beverages', defaultPrice: 63.80),
  UsStockCatalogItem(symbol: 'PEP', name: 'PepsiCo Inc.', sector: 'Beverages & Frito-Lay Snacks', defaultPrice: 162.50),
  UsStockCatalogItem(symbol: 'PG', name: 'Procter & Gamble Company', sector: 'Consumer Goods & Personal Care', defaultPrice: 175.20),

  // Healthcare, Pharma & Biotech
  UsStockCatalogItem(symbol: 'LLY', name: 'Eli Lilly and Company', sector: 'GLP-1 Weight Loss & Pharmaceuticals', defaultPrice: 810.50),
  UsStockCatalogItem(symbol: 'NVO', name: 'Novo Nordisk A/S', sector: 'Ozempic & Wegovy Diabetes/Obesity', defaultPrice: 108.40),
  UsStockCatalogItem(symbol: 'JNJ', name: 'Johnson & Johnson', sector: 'MedTech & Innovative Medicine', defaultPrice: 154.20),
  UsStockCatalogItem(symbol: 'PFE', name: 'Pfizer Inc.', sector: 'Biopharmaceuticals & Vaccines', defaultPrice: 26.80),
  UsStockCatalogItem(symbol: 'ABBV', name: 'AbbVie Inc.', sector: 'Immunology & Oncology Medicine', defaultPrice: 182.50),
  UsStockCatalogItem(symbol: 'UNH', name: 'UnitedHealth Group Incorporated', sector: 'Managed Healthcare & Optum', defaultPrice: 605.40),

  // Energy & Utilities
  UsStockCatalogItem(symbol: 'XOM', name: 'Exxon Mobil Corporation', sector: 'Integrated Oil & Natural Gas', defaultPrice: 118.50),
  UsStockCatalogItem(symbol: 'CVX', name: 'Chevron Corporation', sector: 'Petroleum Exploration & Refining', defaultPrice: 158.20),
  UsStockCatalogItem(symbol: 'NEE', name: 'NextEra Energy Inc.', sector: 'Clean Renewable Power & Utility', defaultPrice: 76.80),

  // Key US Market Indices
  UsStockCatalogItem(symbol: '^GSPC', name: 'S&P 500 Index', sector: 'US Large-Cap Equity Benchmark', defaultPrice: 5985.0),
  UsStockCatalogItem(symbol: '^IXIC', name: 'Nasdaq Composite', sector: 'Tech-Heavy Stock Index', defaultPrice: 19120.0),
  UsStockCatalogItem(symbol: '^DJI', name: 'Dow Jones Industrial Average', sector: '30 Bluechip US Conglomerates', defaultPrice: 44850.0),
  UsStockCatalogItem(symbol: '^RUT', name: 'Russell 2000 Index', sector: 'US Small-Cap Benchmark', defaultPrice: 2420.0),
  UsStockCatalogItem(symbol: '^VIX', name: 'CBOE Volatility Index', sector: 'Wall Street Fear Gauge', defaultPrice: 14.2),
];
