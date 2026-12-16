class UsStockCatalogItem {
  final String symbol;
  final String name;
  final String sector;
  final double defaultPrice;
  final String marketCapTier; // 'Mega Cap', 'Large Cap', 'Mid Cap'

  const UsStockCatalogItem({
    required this.symbol,
    required this.name,
    required this.sector,
    this.defaultPrice = 150.0,
    this.marketCapTier = 'Large Cap',
  });
}

const List<UsStockCatalogItem> kUsStocksMasterCatalog = [
  // ---------------- MAGNIFICENT 7 & MEGA-CAP TECH BLUE CHIPS ----------------
  UsStockCatalogItem(symbol: 'NVDA', name: 'NVIDIA Corporation', sector: 'Semiconductors / AI', defaultPrice: 138.25, marketCapTier: 'Mega Cap'),
  UsStockCatalogItem(symbol: 'AAPL', name: 'Apple Inc.', sector: 'Consumer Electronics', defaultPrice: 239.58, marketCapTier: 'Mega Cap'),
  UsStockCatalogItem(symbol: 'MSFT', name: 'Microsoft Corporation', sector: 'Enterprise Software & Cloud', defaultPrice: 428.15, marketCapTier: 'Mega Cap'),
  UsStockCatalogItem(symbol: 'AMZN', name: 'Amazon.com Inc.', sector: 'E-Commerce & AWS Cloud', defaultPrice: 208.40, marketCapTier: 'Mega Cap'),
  UsStockCatalogItem(symbol: 'GOOGL', name: 'Alphabet Inc. Class A', sector: 'Search & Cloud AI', defaultPrice: 180.20, marketCapTier: 'Mega Cap'),
  UsStockCatalogItem(symbol: 'GOOG', name: 'Alphabet Inc. Class C', sector: 'Search & Cloud AI', defaultPrice: 181.50, marketCapTier: 'Mega Cap'),
  UsStockCatalogItem(symbol: 'META', name: 'Meta Platforms Inc.', sector: 'Social Media & AI', defaultPrice: 592.80, marketCapTier: 'Mega Cap'),
  UsStockCatalogItem(symbol: 'TSLA', name: 'Tesla Inc.', sector: 'Electric Vehicles & Clean Energy', defaultPrice: 345.10, marketCapTier: 'Mega Cap'),
  UsStockCatalogItem(symbol: 'BRK.B', name: 'Berkshire Hathaway Inc.', sector: 'Insurance & Conglomerate', defaultPrice: 465.00, marketCapTier: 'Mega Cap'),
  UsStockCatalogItem(symbol: 'AVGO', name: 'Broadcom Inc.', sector: 'Networking & Custom Silicon', defaultPrice: 165.40, marketCapTier: 'Mega Cap'),
  UsStockCatalogItem(symbol: 'LLY', name: 'Eli Lilly and Company', sector: 'GLP-1 Weight Loss & Pharma', defaultPrice: 810.50, marketCapTier: 'Mega Cap'),
  UsStockCatalogItem(symbol: 'TSM', name: 'Taiwan Semiconductor (TSMC)', sector: 'Leading Edge Chip Foundry', defaultPrice: 195.40, marketCapTier: 'Mega Cap'),
  UsStockCatalogItem(symbol: 'JPM', name: 'JPMorgan Chase & Co.', sector: 'Diversified Banking & Wealth', defaultPrice: 242.60, marketCapTier: 'Mega Cap'),
  UsStockCatalogItem(symbol: 'V', name: 'Visa Inc.', sector: 'Digital Payments Network', defaultPrice: 312.40, marketCapTier: 'Mega Cap'),
  UsStockCatalogItem(symbol: 'WMT', name: 'Walmart Inc.', sector: 'Omnichannel Supercenter Retail', defaultPrice: 91.50, marketCapTier: 'Mega Cap'),
  UsStockCatalogItem(symbol: 'UNH', name: 'UnitedHealth Group', sector: 'Managed Healthcare & Optum', defaultPrice: 605.40, marketCapTier: 'Mega Cap'),
  UsStockCatalogItem(symbol: 'MA', name: 'Mastercard Incorporated', sector: 'Global Payment Solutions', defaultPrice: 520.10, marketCapTier: 'Mega Cap'),
  UsStockCatalogItem(symbol: 'ORCL', name: 'Oracle Corporation', sector: 'Database & Cloud Infrastructure', defaultPrice: 191.80, marketCapTier: 'Mega Cap'),
  UsStockCatalogItem(symbol: 'COST', name: 'Costco Wholesale', sector: 'Membership Warehouse Club', defaultPrice: 980.20, marketCapTier: 'Mega Cap'),
  UsStockCatalogItem(symbol: 'XOM', name: 'Exxon Mobil Corporation', sector: 'Integrated Oil & Natural Gas', defaultPrice: 118.50, marketCapTier: 'Mega Cap'),
  UsStockCatalogItem(symbol: 'HD', name: 'The Home Depot', sector: 'Home Improvement Retail', defaultPrice: 412.50, marketCapTier: 'Mega Cap'),
  UsStockCatalogItem(symbol: 'PG', name: 'Procter & Gamble', sector: 'Consumer Goods & Personal Care', defaultPrice: 175.20, marketCapTier: 'Mega Cap'),
  UsStockCatalogItem(symbol: 'JNJ', name: 'Johnson & Johnson', sector: 'MedTech & Innovative Medicine', defaultPrice: 154.20, marketCapTier: 'Mega Cap'),
  UsStockCatalogItem(symbol: 'NFLX', name: 'Netflix Inc.', sector: 'Streaming Entertainment', defaultPrice: 890.50, marketCapTier: 'Mega Cap'),
  UsStockCatalogItem(symbol: 'ABBV', name: 'AbbVie Inc.', sector: 'Immunology & Oncology Medicine', defaultPrice: 182.50, marketCapTier: 'Mega Cap'),
  UsStockCatalogItem(symbol: 'CRM', name: 'Salesforce Inc.', sector: 'Enterprise CRM & Cloud', defaultPrice: 330.20, marketCapTier: 'Mega Cap'),
  UsStockCatalogItem(symbol: 'BAC', name: 'Bank of America', sector: 'Retail & Commercial Banking', defaultPrice: 46.80, marketCapTier: 'Mega Cap'),
  UsStockCatalogItem(symbol: 'CVX', name: 'Chevron Corporation', sector: 'Petroleum Exploration & Refining', defaultPrice: 158.20, marketCapTier: 'Mega Cap'),

  // ---------------- SEMICONDUCTORS, AI HARDWARE & EQUIPMENT ----------------
  UsStockCatalogItem(symbol: 'AMD', name: 'Advanced Micro Devices', sector: 'Semiconductors & CPU', defaultPrice: 142.30, marketCapTier: 'Large Cap'),
  UsStockCatalogItem(symbol: 'QCOM', name: 'Qualcomm Inc.', sector: 'Mobile Snapdragon Chips', defaultPrice: 160.80, marketCapTier: 'Large Cap'),
  UsStockCatalogItem(symbol: 'INTC', name: 'Intel Corporation', sector: 'Semiconductors & Foundry', defaultPrice: 24.15, marketCapTier: 'Large Cap'),
  UsStockCatalogItem(symbol: 'ARM', name: 'Arm Holdings plc', sector: 'Semiconductor IP & Architecture', defaultPrice: 132.50, marketCapTier: 'Large Cap'),
  UsStockCatalogItem(symbol: 'SMCI', name: 'Super Micro Computer', sector: 'AI Server Infrastructure', defaultPrice: 33.74, marketCapTier: 'Mid Cap'),
  UsStockCatalogItem(symbol: 'MU', name: 'Micron Technology', sector: 'HBM & Memory Chips', defaultPrice: 104.20, marketCapTier: 'Large Cap'),
  UsStockCatalogItem(symbol: 'ASML', name: 'ASML Holding NV', sector: 'EUV Lithography Systems', defaultPrice: 720.50, marketCapTier: 'Large Cap'),
  UsStockCatalogItem(symbol: 'AMAT', name: 'Applied Materials', sector: 'Semiconductor Equipment', defaultPrice: 188.60, marketCapTier: 'Large Cap'),
  UsStockCatalogItem(symbol: 'LRCX', name: 'Lam Research', sector: 'Wafer Fab Equipment', defaultPrice: 76.50, marketCapTier: 'Large Cap'),
  UsStockCatalogItem(symbol: 'MRVL', name: 'Marvell Technology', sector: 'Data Center & Optical Silicon', defaultPrice: 94.30, marketCapTier: 'Large Cap'),
  UsStockCatalogItem(symbol: 'TXN', name: 'Texas Instruments', sector: 'Analog & Embedded Processing', defaultPrice: 208.50, marketCapTier: 'Large Cap'),
  UsStockCatalogItem(symbol: 'ADI', name: 'Analog Devices', sector: 'High-Performance Analog Chips', defaultPrice: 225.40, marketCapTier: 'Large Cap'),
  UsStockCatalogItem(symbol: 'KLAC', name: 'KLA Corporation', sector: 'Process Control & Metrology', defaultPrice: 680.00, marketCapTier: 'Large Cap'),
  UsStockCatalogItem(symbol: 'ON', name: 'ON Semiconductor', sector: 'Automotive & Power Silicon', defaultPrice: 72.50, marketCapTier: 'Large Cap'),
  UsStockCatalogItem(symbol: 'MPWR', name: 'Monolithic Power Systems', sector: 'Power Management ICs', defaultPrice: 610.20, marketCapTier: 'Large Cap'),
  UsStockCatalogItem(symbol: 'NXPI', name: 'NXP Semiconductors', sector: 'Automotive & Industrial Silicon', defaultPrice: 235.60, marketCapTier: 'Large Cap'),
  UsStockCatalogItem(symbol: 'MCHP', name: 'Microchip Technology', sector: 'Microcontrollers & Mixed-Signal', defaultPrice: 75.40, marketCapTier: 'Large Cap'),
  UsStockCatalogItem(symbol: 'WDC', name: 'Western Digital', sector: 'NAND Flash & Storage Devices', defaultPrice: 68.20, marketCapTier: 'Large Cap'),
  UsStockCatalogItem(symbol: 'STX', name: 'Seagate Technology', sector: 'Hard Disk Drives & Cloud Storage', defaultPrice: 102.50, marketCapTier: 'Large Cap'),
  UsStockCatalogItem(symbol: 'CRUS', name: 'Cirrus Logic', sector: 'Audio ICs & Mixed-Signal', defaultPrice: 112.40, marketCapTier: 'Mid Cap'),

  // ---------------- CLOUD SOFTWARE, SAAS & CYBERSECURITY ----------------
  UsStockCatalogItem(symbol: 'PLTR', name: 'Palantir Technologies', sector: 'AI Enterprise & Defense Platform', defaultPrice: 65.40, marketCapTier: 'Large Cap'),
  UsStockCatalogItem(symbol: 'ADBE', name: 'Adobe Inc.', sector: 'Creative Software & Digital Media', defaultPrice: 512.40, marketCapTier: 'Large Cap'),
  UsStockCatalogItem(symbol: 'NOW', name: 'ServiceNow Inc.', sector: 'Enterprise Workflow Automation', defaultPrice: 1040.50, marketCapTier: 'Large Cap'),
  UsStockCatalogItem(symbol: 'SNOW', name: 'Snowflake Inc.', sector: 'Cloud Data Warehouse', defaultPrice: 172.60, marketCapTier: 'Large Cap'),
  UsStockCatalogItem(symbol: 'CRWD', name: 'CrowdStrike Holdings', sector: 'Cloud Cybersecurity & EDR', defaultPrice: 358.90, marketCapTier: 'Large Cap'),
  UsStockCatalogItem(symbol: 'PANW', name: 'Palo Alto Networks', sector: 'Next-Gen Cybersecurity', defaultPrice: 395.20, marketCapTier: 'Large Cap'),
  UsStockCatalogItem(symbol: 'DDOG', name: 'Datadog Inc.', sector: 'Cloud Monitoring & Observability', defaultPrice: 148.50, marketCapTier: 'Large Cap'),
  UsStockCatalogItem(symbol: 'NET', name: 'Cloudflare Inc.', sector: 'Edge Cloud & Web Security', defaultPrice: 108.40, marketCapTier: 'Large Cap'),
  UsStockCatalogItem(symbol: 'ZS', name: 'Zscaler Inc.', sector: 'Zero Trust Cloud Security', defaultPrice: 212.50, marketCapTier: 'Large Cap'),
  UsStockCatalogItem(symbol: 'FTNT', name: 'Fortinet Inc.', sector: 'Unified SASE & Firewall', defaultPrice: 98.40, marketCapTier: 'Large Cap'),
  UsStockCatalogItem(symbol: 'MDB', name: 'MongoDB Inc.', sector: 'Developer Data Platform', defaultPrice: 315.60, marketCapTier: 'Large Cap'),
  UsStockCatalogItem(symbol: 'SHOP', name: 'Shopify Inc.', sector: 'E-Commerce Operating System', defaultPrice: 110.20, marketCapTier: 'Large Cap'),
  UsStockCatalogItem(symbol: 'WDAY', name: 'Workday Inc.', sector: 'Enterprise Cloud HR & Finance', defaultPrice: 275.50, marketCapTier: 'Large Cap'),
  UsStockCatalogItem(symbol: 'TEAM', name: 'Atlassian Corporation', sector: 'Collaboration & Jira Software', defaultPrice: 245.00, marketCapTier: 'Large Cap'),
  UsStockCatalogItem(symbol: 'HUBS', name: 'HubSpot Inc.', sector: 'Inbound Marketing & CRM', defaultPrice: 680.50, marketCapTier: 'Large Cap'),
  UsStockCatalogItem(symbol: 'INTU', name: 'Intuit Inc.', sector: 'TurboTax & QuickBooks Fintech', defaultPrice: 665.40, marketCapTier: 'Large Cap'),
  UsStockCatalogItem(symbol: 'CDNS', name: 'Cadence Design Systems', sector: 'Electronic Design Automation', defaultPrice: 305.20, marketCapTier: 'Large Cap'),
  UsStockCatalogItem(symbol: 'SNPS', name: 'Synopsys Inc.', sector: 'Silicon Design Software & IP', defaultPrice: 540.00, marketCapTier: 'Large Cap'),
  UsStockCatalogItem(symbol: 'APP', name: 'AppLovin Corporation', sector: 'AI Mobile AdTech & Mediation', defaultPrice: 328.50, marketCapTier: 'Large Cap'),
  UsStockCatalogItem(symbol: 'ZM', name: 'Zoom Video Communications', sector: 'Unified Video Communications', defaultPrice: 82.50, marketCapTier: 'Large Cap'),
  UsStockCatalogItem(symbol: 'ESTC', name: 'Elastic N.V.', sector: 'Search AI & Elasticsearch', defaultPrice: 104.20, marketCapTier: 'Mid Cap'),
  UsStockCatalogItem(symbol: 'GTLB', name: 'GitLab Inc.', sector: 'DevSecOps Software Platform', defaultPrice: 64.50, marketCapTier: 'Mid Cap'),
  UsStockCatalogItem(symbol: 'DOCU', name: 'DocuSign Inc.', sector: 'Intelligent Agreement Management', defaultPrice: 85.20, marketCapTier: 'Mid Cap'),
  UsStockCatalogItem(symbol: 'TWLO', name: 'Twilio Inc.', sector: 'Cloud Customer Engagement APIs', defaultPrice: 98.40, marketCapTier: 'Mid Cap'),
  UsStockCatalogItem(symbol: 'PATH', name: 'UiPath Inc.', sector: 'Enterprise Robotic Automation', defaultPrice: 14.80, marketCapTier: 'Mid Cap'),
  UsStockCatalogItem(symbol: 'AI', name: 'C3.ai Inc.', sector: 'Enterprise AI Applications', defaultPrice: 32.50, marketCapTier: 'Mid Cap'),

  // ---------------- FINTECH, PAYMENTS & CRYPTO PROXIES ----------------
  UsStockCatalogItem(symbol: 'COIN', name: 'Coinbase Global', sector: 'Crypto Exchange & Custody', defaultPrice: 312.45, marketCapTier: 'Large Cap'),
  UsStockCatalogItem(symbol: 'MSTR', name: 'MicroStrategy Inc.', sector: 'Bitcoin Treasury & Software', defaultPrice: 384.20, marketCapTier: 'Large Cap'),
  UsStockCatalogItem(symbol: 'HOOD', name: 'Robinhood Markets', sector: 'Retail Trading & Crypto Broker', defaultPrice: 36.80, marketCapTier: 'Mid Cap'),
  UsStockCatalogItem(symbol: 'SQ', name: 'Block Inc.', sector: 'Cash App & Square Ecosystem', defaultPrice: 88.50, marketCapTier: 'Large Cap'),
  UsStockCatalogItem(symbol: 'PYPL', name: 'PayPal Holdings', sector: 'Digital Wallets & Venmo', defaultPrice: 84.20, marketCapTier: 'Large Cap'),
  UsStockCatalogItem(symbol: 'AFRM', name: 'Affirm Holdings', sector: 'Buy Now Pay Later Fintech', defaultPrice: 58.40, marketCapTier: 'Mid Cap'),
  UsStockCatalogItem(symbol: 'SOFI', name: 'SoFi Technologies', sector: 'Digital Banking & Personal Loans', defaultPrice: 15.20, marketCapTier: 'Mid Cap'),
  UsStockCatalogItem(symbol: 'MARA', name: 'MARA Holdings', sector: 'Bitcoin Mining & Digital Infrastructure', defaultPrice: 24.80, marketCapTier: 'Mid Cap'),
  UsStockCatalogItem(symbol: 'CLSK', name: 'CleanSpark Inc.', sector: 'Sustainable Bitcoin Mining', defaultPrice: 14.60, marketCapTier: 'Mid Cap'),
  UsStockCatalogItem(symbol: 'RIOT', name: 'Riot Platforms', sector: 'Digital Currency Mining', defaultPrice: 12.50, marketCapTier: 'Mid Cap'),
  UsStockCatalogItem(symbol: 'UPST', name: 'Upstart Holdings', sector: 'AI Lending Marketplace', defaultPrice: 76.40, marketCapTier: 'Mid Cap'),
  UsStockCatalogItem(symbol: 'NU', name: 'Nu Holdings (Nubank)', sector: 'Latin American Digital Bank', defaultPrice: 15.80, marketCapTier: 'Large Cap'),
  UsStockCatalogItem(symbol: 'TOST', name: 'Toast Inc.', sector: 'Cloud POS & Restaurant SaaS', defaultPrice: 38.50, marketCapTier: 'Mid Cap'),
  UsStockCatalogItem(symbol: 'BILL', name: 'BILL Holdings', sector: 'Financial Automation Software', defaultPrice: 82.40, marketCapTier: 'Mid Cap'),

  // ---------------- WALL STREET BANKING & FINANCIAL SERVICES ----------------
  UsStockCatalogItem(symbol: 'WFC', name: 'Wells Fargo & Company', sector: 'Commercial & Retail Banking', defaultPrice: 72.50, marketCapTier: 'Large Cap'),
  UsStockCatalogItem(symbol: 'MS', name: 'Morgan Stanley', sector: 'Investment Banking & Wealth Management', defaultPrice: 130.40, marketCapTier: 'Large Cap'),
  UsStockCatalogItem(symbol: 'GS', name: 'The Goldman Sachs Group', sector: 'Investment Banking & Markets', defaultPrice: 595.00, marketCapTier: 'Large Cap'),
  UsStockCatalogItem(symbol: 'C', name: 'Citigroup Inc.', sector: 'Global Corporate & Consumer Banking', defaultPrice: 69.80, marketCapTier: 'Large Cap'),
  UsStockCatalogItem(symbol: 'BLK', name: 'BlackRock Inc.', sector: 'Global Asset Management & iShares', defaultPrice: 1045.00, marketCapTier: 'Large Cap'),
  UsStockCatalogItem(symbol: 'SCHW', name: 'The Charles Schwab Corp.', sector: 'Brokerage & Custodial Banking', defaultPrice: 78.50, marketCapTier: 'Large Cap'),
  UsStockCatalogItem(symbol: 'AXP', name: 'American Express', sector: 'Premium Credit Card Network', defaultPrice: 288.60, marketCapTier: 'Large Cap'),
  UsStockCatalogItem(symbol: 'BX', name: 'Blackstone Inc.', sector: 'Alternative Asset Management', defaultPrice: 182.40, marketCapTier: 'Large Cap'),
  UsStockCatalogItem(symbol: 'KKR', name: 'KKR & Co. Inc.', sector: 'Global Private Equity & Credit', defaultPrice: 152.80, marketCapTier: 'Large Cap'),
  UsStockCatalogItem(symbol: 'COF', name: 'Capital One Financial', sector: 'Consumer Lending & Credit Cards', defaultPrice: 180.20, marketCapTier: 'Large Cap'),
  UsStockCatalogItem(symbol: 'USB', name: 'U.S. Bancorp', sector: 'Regional Diversified Banking', defaultPrice: 51.40, marketCapTier: 'Large Cap'),
  UsStockCatalogItem(symbol: 'PNC', name: 'PNC Financial Services', sector: 'Regional Banking & Treasury', defaultPrice: 198.50, marketCapTier: 'Large Cap'),

  // ---------------- CONSUMER, RETAIL, TRAVEL & RESTAURANTS ----------------
  UsStockCatalogItem(symbol: 'TGT', name: 'Target Corporation', sector: 'Discount Department Stores', defaultPrice: 134.80, marketCapTier: 'Large Cap'),
  UsStockCatalogItem(symbol: 'LOW', name: "Lowe's Companies", sector: 'Home Improvement Products', defaultPrice: 265.40, marketCapTier: 'Large Cap'),
  UsStockCatalogItem(symbol: 'NKE', name: 'NIKE Inc.', sector: 'Athletic Footwear & Apparel', defaultPrice: 78.40, marketCapTier: 'Large Cap'),
  UsStockCatalogItem(symbol: 'LULU', name: 'Lululemon Athletica', sector: 'Athletic Apparel & Yogawear', defaultPrice: 342.50, marketCapTier: 'Large Cap'),
  UsStockCatalogItem(symbol: 'SBUX', name: 'Starbucks Corporation', sector: 'Specialty Coffee Chains', defaultPrice: 101.20, marketCapTier: 'Large Cap'),
  UsStockCatalogItem(symbol: 'MCD', name: "McDonald's Corporation", sector: 'Global Fast Food Restaurants', defaultPrice: 295.40, marketCapTier: 'Large Cap'),
  UsStockCatalogItem(symbol: 'CMG', name: 'Chipotle Mexican Grill', sector: 'Fast-Casual Mexican Dining', defaultPrice: 61.80, marketCapTier: 'Large Cap'),
  UsStockCatalogItem(symbol: 'BKNG', name: 'Booking Holdings', sector: 'Online Travel & Reservations', defaultPrice: 4980.00, marketCapTier: 'Large Cap'),
  UsStockCatalogItem(symbol: 'ABNB', name: 'Airbnb Inc.', sector: 'Alternative Travel Lodging', defaultPrice: 140.20, marketCapTier: 'Large Cap'),
  UsStockCatalogItem(symbol: 'UBER', name: 'Uber Technologies', sector: 'Mobility, Delivery & Freight', defaultPrice: 74.50, marketCapTier: 'Large Cap'),
  UsStockCatalogItem(symbol: 'DASH', name: 'DoorDash Inc.', sector: 'Local Commerce & Food Delivery', defaultPrice: 178.40, marketCapTier: 'Large Cap'),
  UsStockCatalogItem(symbol: 'TJX', name: 'The TJX Companies', sector: 'Off-Price Apparel & Home Fashion', defaultPrice: 120.50, marketCapTier: 'Large Cap'),
  UsStockCatalogItem(symbol: 'ROST', name: 'Ross Stores', sector: 'Off-Price Retail Stores', defaultPrice: 148.20, marketCapTier: 'Large Cap'),
  UsStockCatalogItem(symbol: 'KO', name: 'The Coca-Cola Company', sector: 'Non-Alcoholic Beverages', defaultPrice: 63.80, marketCapTier: 'Large Cap'),
  UsStockCatalogItem(symbol: 'PEP', name: 'PepsiCo Inc.', sector: 'Beverages & Frito-Lay Snacks', defaultPrice: 162.50, marketCapTier: 'Large Cap'),
  UsStockCatalogItem(symbol: 'MDLZ', name: 'Mondelez International', sector: 'Snacks & Confectionery', defaultPrice: 68.40, marketCapTier: 'Large Cap'),
  UsStockCatalogItem(symbol: 'CL', name: 'Colgate-Palmolive', sector: 'Oral & Personal Care Products', defaultPrice: 98.50, marketCapTier: 'Large Cap'),
  UsStockCatalogItem(symbol: 'EL', name: 'The Estee Lauder Companies', sector: 'Prestige Cosmetics & Fragrance', defaultPrice: 68.20, marketCapTier: 'Large Cap'),
  UsStockCatalogItem(symbol: 'CAVA', name: 'CAVA Group', sector: 'Mediterranean Fast-Casual Dining', defaultPrice: 148.50, marketCapTier: 'Mid Cap'),
  UsStockCatalogItem(symbol: 'CELH', name: 'Celsius Holdings', sector: 'Functional Fitness Energy Drinks', defaultPrice: 31.40, marketCapTier: 'Mid Cap'),
  UsStockCatalogItem(symbol: 'BROS', name: 'Dutch Bros Inc.', sector: 'Drive-Thru Specialty Beverages', defaultPrice: 45.80, marketCapTier: 'Mid Cap'),

  // ---------------- AUTOMOTIVE, EV & CLEAN ENERGY ----------------
  UsStockCatalogItem(symbol: 'F', name: 'Ford Motor Company', sector: 'Trucks & Commercial Vehicles', defaultPrice: 10.80, marketCapTier: 'Large Cap'),
  UsStockCatalogItem(symbol: 'GM', name: 'General Motors', sector: 'Trucks, SUVs & Autonomous', defaultPrice: 54.20, marketCapTier: 'Large Cap'),
  UsStockCatalogItem(symbol: 'RIVN', name: 'Rivian Automotive', sector: 'Electric Trucks & Delivery Vans', defaultPrice: 11.40, marketCapTier: 'Mid Cap'),
  UsStockCatalogItem(symbol: 'LCID', name: 'Lucid Group', sector: 'Luxury Electric Vehicles', defaultPrice: 2.15, marketCapTier: 'Mid Cap'),
  UsStockCatalogItem(symbol: 'NIO', name: 'NIO Inc.', sector: 'Smart Electric Vehicles', defaultPrice: 4.60, marketCapTier: 'Mid Cap'),
  UsStockCatalogItem(symbol: 'XPEV', name: 'XPeng Inc.', sector: 'Smart EV & Autonomous Driving', defaultPrice: 13.20, marketCapTier: 'Mid Cap'),
  UsStockCatalogItem(symbol: 'LI', name: 'Li Auto Inc.', sector: 'Extended-Range Electric Vehicles', defaultPrice: 22.40, marketCapTier: 'Large Cap'),
  UsStockCatalogItem(symbol: 'ENPH', name: 'Enphase Energy', sector: 'Solar Microinverters & Batteries', defaultPrice: 68.40, marketCapTier: 'Mid Cap'),
  UsStockCatalogItem(symbol: 'FSLR', name: 'First Solar', sector: 'Thin-Film Utility Solar Panels', defaultPrice: 198.50, marketCapTier: 'Large Cap'),
  UsStockCatalogItem(symbol: 'SEDG', name: 'SolarEdge Technologies', sector: 'Smart Inverters & Solar Hardware', defaultPrice: 14.80, marketCapTier: 'Mid Cap'),
  UsStockCatalogItem(symbol: 'PLUG', name: 'Plug Power', sector: 'Green Hydrogen Fuel Cells', defaultPrice: 2.10, marketCapTier: 'Mid Cap'),
  UsStockCatalogItem(symbol: 'QS', name: 'QuantumScape Corporation', sector: 'Solid-State EV Battery Cells', defaultPrice: 5.80, marketCapTier: 'Mid Cap'),
  UsStockCatalogItem(symbol: 'CHPT', name: 'ChargePoint Holdings', sector: 'EV Charging Network Hardware', defaultPrice: 1.35, marketCapTier: 'Mid Cap'),

  // ---------------- AEROSPACE, DEFENSE & INDUSTRIALS ----------------
  UsStockCatalogItem(symbol: 'BA', name: 'The Boeing Company', sector: 'Commercial Jetliners & Defense', defaultPrice: 158.40, marketCapTier: 'Large Cap'),
  UsStockCatalogItem(symbol: 'LMT', name: 'Lockheed Martin', sector: 'Aerospace, F-35 & Defense', defaultPrice: 535.20, marketCapTier: 'Large Cap'),
  UsStockCatalogItem(symbol: 'RTX', name: 'RTX Corporation', sector: 'Aerospace Engines & Defense', defaultPrice: 124.50, marketCapTier: 'Large Cap'),
  UsStockCatalogItem(symbol: 'GE', name: 'GE Aerospace', sector: 'Commercial & Military Jet Engines', defaultPrice: 188.90, marketCapTier: 'Large Cap'),
  UsStockCatalogItem(symbol: 'NOC', name: 'Northrop Grumman', sector: 'Stealth Aircraft & Space Systems', defaultPrice: 498.00, marketCapTier: 'Large Cap'),
  UsStockCatalogItem(symbol: 'GD', name: 'General Dynamics', sector: 'Combat Systems & Gulfstream Jets', defaultPrice: 298.50, marketCapTier: 'Large Cap'),
  UsStockCatalogItem(symbol: 'CAT', name: 'Caterpillar Inc.', sector: 'Heavy Construction & Mining Equipment', defaultPrice: 405.60, marketCapTier: 'Large Cap'),
  UsStockCatalogItem(symbol: 'DE', name: 'Deere & Company', sector: 'Agricultural & Precision Machinery', defaultPrice: 415.20, marketCapTier: 'Large Cap'),
  UsStockCatalogItem(symbol: 'HON', name: 'Honeywell International', sector: 'Industrial Conglomerate & Avionics', defaultPrice: 228.40, marketCapTier: 'Large Cap'),
  UsStockCatalogItem(symbol: 'UPS', name: 'United Parcel Service', sector: 'Global Package Delivery & Logistics', defaultPrice: 132.80, marketCapTier: 'Large Cap'),
  UsStockCatalogItem(symbol: 'FDX', name: 'FedEx Corporation', sector: 'Express Courier & Air Freight', defaultPrice: 284.50, marketCapTier: 'Large Cap'),
  UsStockCatalogItem(symbol: 'UNP', name: 'Union Pacific Corporation', sector: 'Transcontinental Railroad Network', defaultPrice: 242.00, marketCapTier: 'Large Cap'),
  UsStockCatalogItem(symbol: 'ETN', name: 'Eaton Corporation', sector: 'Intelligent Power Management', defaultPrice: 372.50, marketCapTier: 'Large Cap'),

  // ---------------- HEALTHCARE, PHARMA, MEDTECH & BIOTECH ----------------
  UsStockCatalogItem(symbol: 'NVO', name: 'Novo Nordisk', sector: 'Ozempic & Wegovy Diabetes/Obesity', defaultPrice: 108.40, marketCapTier: 'Mega Cap'),
  UsStockCatalogItem(symbol: 'PFE', name: 'Pfizer Inc.', sector: 'Biopharmaceuticals & Vaccines', defaultPrice: 26.80, marketCapTier: 'Large Cap'),
  UsStockCatalogItem(symbol: 'MRK', name: 'Merck & Co.', sector: 'Keytruda Oncology & Animal Health', defaultPrice: 101.50, marketCapTier: 'Large Cap'),
  UsStockCatalogItem(symbol: 'TMO', name: 'Thermo Fisher Scientific', sector: 'Analytical Instruments & Life Sciences', defaultPrice: 540.20, marketCapTier: 'Large Cap'),
  UsStockCatalogItem(symbol: 'DHR', name: 'Danaher Corporation', sector: 'Biotechnology & Diagnostic Tools', defaultPrice: 245.80, marketCapTier: 'Large Cap'),
  UsStockCatalogItem(symbol: 'AMGN', name: 'Amgen Inc.', sector: 'Oncology & Cardiovascular Biologics', defaultPrice: 290.40, marketCapTier: 'Large Cap'),
  UsStockCatalogItem(symbol: 'ISRG', name: 'Intuitive Surgical', sector: 'da Vinci Robotic Surgical Systems', defaultPrice: 520.00, marketCapTier: 'Large Cap'),
  UsStockCatalogItem(symbol: 'VRTX', name: 'Vertex Pharmaceuticals', sector: 'Cystic Fibrosis & Gene Therapies', defaultPrice: 462.50, marketCapTier: 'Large Cap'),
  UsStockCatalogItem(symbol: 'REGN', name: 'Regeneron Pharmaceuticals', sector: 'Monoclonal Antibody Treatments', defaultPrice: 780.00, marketCapTier: 'Large Cap'),
  UsStockCatalogItem(symbol: 'MRNA', name: 'Moderna Inc.', sector: 'mRNA Therapeutics & Vaccines', defaultPrice: 42.50, marketCapTier: 'Mid Cap'),
  UsStockCatalogItem(symbol: 'BNTX', name: 'BioNTech SE', sector: 'Immunotherapies & mRNA Oncology', defaultPrice: 112.40, marketCapTier: 'Mid Cap'),
  UsStockCatalogItem(symbol: 'CRSP', name: 'CRISPR Therapeutics', sector: 'Gene Editing Therapies', defaultPrice: 54.80, marketCapTier: 'Mid Cap'),
  UsStockCatalogItem(symbol: 'BMY', name: 'Bristol-Myers Squibb', sector: 'Cardiovascular & Immuno-Oncology', defaultPrice: 54.20, marketCapTier: 'Large Cap'),
  UsStockCatalogItem(symbol: 'GILD', name: 'Gilead Sciences', sector: 'Antiviral Therapies & CAR-T Oncology', defaultPrice: 92.40, marketCapTier: 'Large Cap'),
  UsStockCatalogItem(symbol: 'CVS', name: 'CVS Health Corporation', sector: 'Pharmacy Retail & Aetna Insurance', defaultPrice: 61.20, marketCapTier: 'Large Cap'),
  UsStockCatalogItem(symbol: 'CI', name: 'The Cigna Group', sector: 'Global Health Services & Pharmacy Benefits', defaultPrice: 332.50, marketCapTier: 'Large Cap'),
  UsStockCatalogItem(symbol: 'MDT', name: 'Medtronic plc', sector: 'Medical Devices & Cardiac Rhythms', defaultPrice: 86.40, marketCapTier: 'Large Cap'),
  UsStockCatalogItem(symbol: 'BSX', name: 'Boston Scientific', sector: 'Interventional Medical Specialties', defaultPrice: 88.50, marketCapTier: 'Large Cap'),
  UsStockCatalogItem(symbol: 'DXCM', name: 'DexCom Inc.', sector: 'Continuous Glucose Monitoring Systems', defaultPrice: 74.80, marketCapTier: 'Large Cap'),

  // ---------------- ENERGY, UTILITIES & MATERIALS ----------------
  UsStockCatalogItem(symbol: 'COP', name: 'ConocoPhillips', sector: 'Independent Oil & Gas Exploration', defaultPrice: 108.50, marketCapTier: 'Large Cap'),
  UsStockCatalogItem(symbol: 'SLB', name: 'SLB (Schlumberger)', sector: 'Oilfield Services & Technology', defaultPrice: 42.80, marketCapTier: 'Large Cap'),
  UsStockCatalogItem(symbol: 'EOG', name: 'EOG Resources', sector: 'Shale Basin Oil & Natural Gas', defaultPrice: 132.40, marketCapTier: 'Large Cap'),
  UsStockCatalogItem(symbol: 'MPC', name: 'Marathon Petroleum', sector: 'Petroleum Refining & Logistics', defaultPrice: 148.50, marketCapTier: 'Large Cap'),
  UsStockCatalogItem(symbol: 'OXY', name: 'Occidental Petroleum', sector: 'Permian Basin Carbon Management', defaultPrice: 52.40, marketCapTier: 'Large Cap'),
  UsStockCatalogItem(symbol: 'VLO', name: 'Valero Energy', sector: 'Independent Petroleum Refining', defaultPrice: 135.80, marketCapTier: 'Large Cap'),
  UsStockCatalogItem(symbol: 'PSX', name: 'Phillips 66', sector: 'Midstream Processing & Refining', defaultPrice: 132.50, marketCapTier: 'Large Cap'),
  UsStockCatalogItem(symbol: 'HAL', name: 'Halliburton Company', sector: 'Drilling & Hydraulic Fracturing', defaultPrice: 30.40, marketCapTier: 'Large Cap'),
  UsStockCatalogItem(symbol: 'BKR', name: 'Baker Hughes', sector: 'Turbomachinery & Energy Tech', defaultPrice: 43.50, marketCapTier: 'Large Cap'),
  UsStockCatalogItem(symbol: 'NEE', name: 'NextEra Energy', sector: 'Clean Renewable Power & FPL Utility', defaultPrice: 76.80, marketCapTier: 'Large Cap'),
  UsStockCatalogItem(symbol: 'SO', name: 'The Southern Company', sector: 'Regulated Electric Utility', defaultPrice: 90.20, marketCapTier: 'Large Cap'),
  UsStockCatalogItem(symbol: 'DUK', name: 'Duke Energy', sector: 'Power Generation & Grid Distribution', defaultPrice: 114.50, marketCapTier: 'Large Cap'),
  UsStockCatalogItem(symbol: 'FCX', name: 'Freeport-McMoRan', sector: 'Global Copper & Gold Mining', defaultPrice: 44.80, marketCapTier: 'Large Cap'),
  UsStockCatalogItem(symbol: 'NEM', name: 'Newmont Corporation', sector: "World's Largest Gold Mining Producer", defaultPrice: 43.20, marketCapTier: 'Large Cap'),
  UsStockCatalogItem(symbol: 'ALB', name: 'Albemarle Corporation', sector: 'EV Battery Grade Lithium', defaultPrice: 102.50, marketCapTier: 'Mid Cap'),
  UsStockCatalogItem(symbol: 'SQM', name: 'Sociedad Quimica y Minera', sector: 'Chilean Lithium & Plant Nutrition', defaultPrice: 40.80, marketCapTier: 'Mid Cap'),

  // ---------------- TELECOM, ENTERTAINMENT & MEDIA ----------------
  UsStockCatalogItem(symbol: 'DIS', name: 'The Walt Disney Company', sector: 'Parks, Studios & Disney+ Streaming', defaultPrice: 114.20, marketCapTier: 'Large Cap'),
  UsStockCatalogItem(symbol: 'CMCSA', name: 'Comcast Corporation', sector: 'Broadband & NBCUniversal', defaultPrice: 43.80, marketCapTier: 'Large Cap'),
  UsStockCatalogItem(symbol: 'T', name: 'AT&T Inc.', sector: '5G Wireless & Fiber Broadband', defaultPrice: 22.80, marketCapTier: 'Large Cap'),
  UsStockCatalogItem(symbol: 'VZ', name: 'Verizon Communications', sector: 'Nationwide 5G Telecommunications', defaultPrice: 43.50, marketCapTier: 'Large Cap'),
  UsStockCatalogItem(symbol: 'TMUS', name: 'T-Mobile US', sector: 'Fast-Growing 5G Un-Carrier', defaultPrice: 238.50, marketCapTier: 'Large Cap'),
  UsStockCatalogItem(symbol: 'SPOT', name: 'Spotify Technology', sector: 'Audio Streaming & Podcast Leader', defaultPrice: 480.20, marketCapTier: 'Large Cap'),
  UsStockCatalogItem(symbol: 'RBLX', name: 'Roblox Corporation', sector: 'Metaverse Gaming & Creator Platform', defaultPrice: 54.80, marketCapTier: 'Mid Cap'),
  UsStockCatalogItem(symbol: 'EA', name: 'Electronic Arts', sector: 'Sports & Interactive Video Games', defaultPrice: 164.20, marketCapTier: 'Large Cap'),
  UsStockCatalogItem(symbol: 'TTWO', name: 'Take-Two Interactive', sector: 'Grand Theft Auto & 2K Games', defaultPrice: 182.50, marketCapTier: 'Large Cap'),
  UsStockCatalogItem(symbol: 'WBD', name: 'Warner Bros. Discovery', sector: 'HBO Max, Warner Studios & Cable', defaultPrice: 10.40, marketCapTier: 'Mid Cap'),
  UsStockCatalogItem(symbol: 'PARA', name: 'Paramount Global', sector: 'Paramount+ & CBS Broadcast', defaultPrice: 11.20, marketCapTier: 'Mid Cap'),

  // ---------------- HIGH-MOMENTUM LIQUID MID-CAPS & AI/SPACE ----------------
  UsStockCatalogItem(symbol: 'RDDT', name: 'Reddit Inc.', sector: 'Social Community & AI Training Data', defaultPrice: 152.40, marketCapTier: 'Mid Cap'),
  UsStockCatalogItem(symbol: 'HIMS', name: 'Hims & Hers Health', sector: 'Direct-to-Consumer Telehealth & GLP-1', defaultPrice: 28.50, marketCapTier: 'Mid Cap'),
  UsStockCatalogItem(symbol: 'ASTS', name: 'AST SpaceMobile', sector: 'Space-Based Cellular Broadband Network', defaultPrice: 24.60, marketCapTier: 'Mid Cap'),
  UsStockCatalogItem(symbol: 'RKLB', name: 'Rocket Lab USA', sector: 'Orbital Launch & Space Systems', defaultPrice: 21.40, marketCapTier: 'Mid Cap'),
  UsStockCatalogItem(symbol: 'IONQ', name: 'IonQ Inc.', sector: 'Trapped-Ion Quantum Computing', defaultPrice: 28.50, marketCapTier: 'Mid Cap'),
  UsStockCatalogItem(symbol: 'RGTI', name: 'Rigetti Computing', sector: 'Superconducting Quantum Processors', defaultPrice: 1.85, marketCapTier: 'Mid Cap'),
  UsStockCatalogItem(symbol: 'SOUN', name: 'SoundHound AI', sector: 'Voice AI & Automotive Speech', defaultPrice: 7.80, marketCapTier: 'Mid Cap'),
  UsStockCatalogItem(symbol: 'BBAI', name: 'BigBear.ai Holdings', sector: 'Defense & Intelligence AI Solutions', defaultPrice: 2.40, marketCapTier: 'Mid Cap'),
  UsStockCatalogItem(symbol: 'CVNA', name: 'Carvana Co.', sector: 'Online Used Vehicle E-Commerce', defaultPrice: 235.00, marketCapTier: 'Large Cap'),
  UsStockCatalogItem(symbol: 'DUOL', name: 'Duolingo Inc.', sector: 'AI-Powered Language Learning', defaultPrice: 345.00, marketCapTier: 'Mid Cap'),
  UsStockCatalogItem(symbol: 'SYM', name: 'Symbotic Inc.', sector: 'AI Robotics Supply Chain Automation', defaultPrice: 34.20, marketCapTier: 'Mid Cap'),
  UsStockCatalogItem(symbol: 'KVYO', name: 'Klaviyo Inc.', sector: 'Intelligent Marketing Automation SaaS', defaultPrice: 38.20, marketCapTier: 'Mid Cap'),
  UsStockCatalogItem(symbol: 'TEM', name: 'Tempus AI', sector: 'Precision Medicine & Clinical AI', defaultPrice: 62.40, marketCapTier: 'Mid Cap'),
  UsStockCatalogItem(symbol: 'JOBY', name: 'Joby Aviation', sector: 'Electric Air Taxis (eVTOL)', defaultPrice: 6.10, marketCapTier: 'Mid Cap'),
  UsStockCatalogItem(symbol: 'ACHR', name: 'Archer Aviation', sector: 'Urban Air Mobility eVTOL Aircraft', defaultPrice: 5.40, marketCapTier: 'Mid Cap'),

  // ---------------- KEY US MARKET BENCHMARK INDICES ----------------
  UsStockCatalogItem(symbol: '^GSPC', name: 'S&P 500 Index', sector: 'US Large-Cap Equity Benchmark', defaultPrice: 5985.0, marketCapTier: 'Mega Cap'),
  UsStockCatalogItem(symbol: '^IXIC', name: 'Nasdaq Composite', sector: 'Tech-Heavy Stock Index', defaultPrice: 19120.0, marketCapTier: 'Mega Cap'),
  UsStockCatalogItem(symbol: '^DJI', name: 'Dow Jones Industrial Average', sector: '30 Bluechip US Conglomerates', defaultPrice: 44850.0, marketCapTier: 'Mega Cap'),
  UsStockCatalogItem(symbol: '^RUT', name: 'Russell 2000 Index', sector: 'US Small-Cap Benchmark', defaultPrice: 2420.0, marketCapTier: 'Large Cap'),
  UsStockCatalogItem(symbol: '^VIX', name: 'CBOE Volatility Index', sector: 'Wall Street Fear Gauge', defaultPrice: 14.2, marketCapTier: 'Large Cap'),
];

// Helper filtered subsets for screener tabs & fast lookup
List<UsStockCatalogItem> get kLargeCapStocks => kUsStocksMasterCatalog
    .where((s) => !s.symbol.startsWith('^') && (s.marketCapTier == 'Mega Cap' || s.marketCapTier == 'Large Cap'))
    .toList();

List<UsStockCatalogItem> get kMidCapStocks => kUsStocksMasterCatalog
    .where((s) => !s.symbol.startsWith('^') && s.marketCapTier == 'Mid Cap')
    .toList();

List<UsStockCatalogItem> get kAllEquities => kUsStocksMasterCatalog
    .where((s) => !s.symbol.startsWith('^'))
    .toList();

List<UsStockCatalogItem> get kIndexBenchmarks => kUsStocksMasterCatalog
    .where((s) => s.symbol.startsWith('^'))
    .toList();

const List<String> kMag7Symbols = ['NVDA', 'AAPL', 'MSFT', 'AMZN', 'GOOGL', 'META', 'TSLA'];

List<UsStockCatalogItem> get kMag7Stocks => kUsStocksMasterCatalog
    .where((s) => kMag7Symbols.contains(s.symbol))
    .toList();

final Map<String, UsStockCatalogItem> kCatalogBySymbol = {
  for (final item in kUsStocksMasterCatalog) item.symbol.toUpperCase(): item,
};


