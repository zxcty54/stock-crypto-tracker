#!/usr/bin/env python3
"""
UNIT TESTS FOR MAINBOARD IPO TRACKER (ENHANCED)
===============================================
Tests scrapers, parsers, SME filters, DRHP detail extractor, formatters, and lifecycle engine.
"""

import json
import unittest
from unittest.mock import MagicMock
from datetime import datetime, timezone

from ipo_scrapers import (
    clean_company_name,
    sanitize_slug,
    sanitize_gmp,
    parse_indian_date,
    parse_date_range,
    is_sme_ipo,
    is_already_listed,
    get_registrar_url,
    ChittorgarhScraper,
    IpoCentralGmpScraper,
    ChittorgarhGmpScraper,
    IpoWatchGmpScraper,
    NseIpoScraper,
    BseIpoScraper,
    DrhpDetailParser,
    IpoAggregator,
)
from ipo_formatter import (
    format_new_ipo_alert,
    format_opens_today_alert,
    format_closing_today_alert,
    format_allotment_out_alert,
    format_listing_today_alert,
    format_gmp_update_alert,
    format_gmp_dashboard,
    format_ipo_post,
    format_issue_size,
    format_bids_telemetry_lines,
    derive_demat_date,
    get_registrar_link_html,
)
from ipo_tracker import (
    evaluate_ipo_events,
    check_significant_gmp_movement,
    is_posting_window,
    POSTING_START_HOUR_IST,
    POSTING_END_HOUR_IST,
    IST,
)


class TestIpoScraperHelpers(unittest.TestCase):
    def test_clean_company_name(self):
        self.assertEqual(clean_company_name("NTPC Green Energy Ltd IPO"), "NTPC Green Energy Ltd")
        self.assertEqual(clean_company_name("Swiggy Limited (Mainboard)"), "Swiggy Limited")
        self.assertEqual(clean_company_name("ZetwerkIPO[email protected](5.46%)"), "Zetwerk")
        self.assertEqual(clean_company_name("Mahanadi CoalfieldsIPOU"), "Mahanadi Coalfields")
        self.assertEqual(clean_company_name("Crystal Crop ProtectionIPOO"), "Crystal Crop Protection")

    def test_sanitize_slug(self):
        self.assertEqual(sanitize_slug("NTPC Green Energy Limited"), "ntpc-green-energy")
        self.assertEqual(sanitize_slug("Swiggy Ltd IPO"), "swiggy")
        self.assertEqual(sanitize_slug("ZetwerkIPO"), "zetwerk")

    def test_sanitize_gmp(self):
        amt, pct = sanitize_gmp("₹8 (7.41%)")
        self.assertEqual(amt, "₹8")
        self.assertEqual(pct, "+7.41%")

        amt, pct = sanitize_gmp("₹1.2(0.79%)1 ↓ / 30 ↑")
        self.assertEqual(amt, "₹1.2")
        self.assertEqual(pct, "+0.79%")

        amt, pct = sanitize_gmp("+₹45 (15.5%)")
        self.assertEqual(amt, "+₹45")
        self.assertEqual(pct, "+15.5%")

        amt, pct = sanitize_gmp("--")
        self.assertEqual(amt, "")
        self.assertEqual(pct, "")

    def test_parse_indian_date(self):
        self.assertEqual(parse_indian_date("20-Nov-2024"), "2024-11-20")
        self.assertEqual(parse_indian_date("Nov 20, 2024"), "2024-11-20")
        self.assertEqual(parse_indian_date("20/11/2024"), "2024-11-20")
        self.assertEqual(parse_indian_date("2024-11-20"), "2024-11-20")
        self.assertIsNone(parse_indian_date(""))
        self.assertIsNone(parse_indian_date(None))

    def test_sme_filtering(self):
        self.assertFalse(is_sme_ipo("NTPC Green Energy Limited", lot_size=138, min_investment=14904))
        self.assertFalse(is_sme_ipo("Swiggy Limited", lot_size=38, min_investment=14820))
        self.assertTrue(is_sme_ipo("Tech Innovations SME IPO", lot_size=1000, min_investment=120000))
        self.assertTrue(is_sme_ipo("Fintech Ventures (BSE SME)", lot_size=1200, min_investment=140000))
        self.assertTrue(is_sme_ipo("Random Corp", lot_size=2000, min_investment=150000))

    def test_is_already_listed(self):
        # Already listed with price or gain
        self.assertTrue(is_already_listed({"listing_price": "₹412.00"}, today_str="2026-11-19"))
        self.assertTrue(is_already_listed({"listing_gain": "+5.64%"}, today_str="2026-11-19"))
        self.assertTrue(is_already_listed({"listing_date": "2024-11-13"}, today_str="2026-11-19"))
        self.assertTrue(is_already_listed({"status": "LISTED"}, today_str="2026-11-19"))

        # Upcoming / active issue
        self.assertFalse(is_already_listed({"listing_date": "2026-12-15", "listing_price": ""}, today_str="2026-11-19"))
        self.assertFalse(is_already_listed({"listing_date": None, "listing_price": ""}, today_str="2026-11-19"))

    def test_registrar_links(self):
        self.assertIn("linkintime.co.in", get_registrar_url("Link Intime India Private Ltd"))
        self.assertIn("kfintech.com", get_registrar_url("KFin Technologies Limited"))
        self.assertIn("bigshareonline.com", get_registrar_url("Bigshare Services Pvt Ltd"))
        self.assertIn("bseindia.com", get_registrar_url("Unknown Registrar"))


class TestDrhpParser(unittest.TestCase):
    def test_drhp_detail_parsing(self):
        mock_html = """
        <html>
            <body>
                <div id="ipo-summary">
                    <p>India's leading retail hypermarket chain.</p>
                </div>
                <div>
                    <h3>Objects of the Issue</h3>
                    <ul>
                        <li>Funding capital expenditure towards setting up new stores.</li>
                        <li>Prepayment or repayment of certain borrowings.</li>
                        <li>General corporate purposes.</li>
                    </ul>
                </div>
                <table>
                    <tr><th>Category</th><th>Allocation</th></tr>
                    <tr><td>QIB Shares Offered</td><td>50%</td></tr>
                    <tr><td>NII (HNI) Shares Offered</td><td>15%</td></tr>
                    <tr><td>Retail Shares Offered</td><td>35%</td></tr>
                </table>
                <table>
                    <tr><th>Period</th><th>Revenue</th><th>Profit After Tax</th><th>Net Worth</th></tr>
                    <tr><td>FY24</td><td>8,911.90</td><td>461.94</td><td>2,410.50</td></tr>
                </table>
                <table>
                    <tr><th>KPI</th><th>Values</th></tr>
                    <tr><td>P/E (x)</td><td>38.5</td></tr>
                    <tr><td>RoNW</td><td>19.16%</td></tr>
                    <tr><td>Market Cap (Rs Cr)</td><td>35,000</td></tr>
                </table>
                <table>
                    <tr><th>Promoter</th><th>Holding</th></tr>
                    <tr><td>Pre Issue Share Holding</td><td>96.46%</td></tr>
                    <tr><td>Post Issue Share Holding</td><td>74.50%</td></tr>
                </table>
                <p>Lead Manager(s):</p>
                <ul>
                    <li>Kotak Mahindra Capital</li>
                    <li>ICICI Securities</li>
                </ul>
                <a href="/documents/rhp_filing.pdf">Download RHP</a>
            </body>
        </html>
        """
        parser = DrhpDetailParser()
        details = parser.parse_drhp_details(mock_html) if hasattr(parser, "parse_drhp_details") else {}
        # Or test fetch_drhp_details with mock session
        mock_session = MagicMock()
        mock_resp = MagicMock()
        mock_resp.status_code = 200
        mock_resp.text = mock_html
        mock_session.get.return_value = mock_resp

        parser.session = mock_session
        res = parser.fetch_drhp_details("https://www.chittorgarh.com/ipo/sample/123/")

        self.assertEqual(len(res["objects_of_issue"]), 3)
        self.assertEqual(res["reservation"]["qib_pct"], "50%")
        self.assertEqual(res["reservation"]["retail_pct"], "35%")
        self.assertEqual(res["financials"]["revenue"], "8,911.90")
        self.assertEqual(res["financials"]["pat"], "461.94")
        self.assertEqual(res["kpis"]["pe_ratio"], "38.5")
        self.assertEqual(res["kpis"]["ronw"], "19.16%")
        self.assertEqual(res["promoter_holding"]["pre_issue"], "96.46%")
        self.assertEqual(len(res["lead_managers"]), 2)
        self.assertIn("rhp_filing.pdf", res["drhp_url"])


class TestOfficialExchangeScrapers(unittest.TestCase):
    def test_bse_scraper_filters_sme_and_debt(self):
        scraper = BseIpoScraper()
        mock_session = MagicMock()
        mock_resp = MagicMock()
        mock_resp.status_code = 200
        mock_resp.json.return_value = [
            {
                "Issue_Name": "Crystal Crop Protection Limited",
                "Security_Type": "Equity",
                "Issue_Start_Date": "18-Nov-2026",
                "Issue_End_Date": "20-Nov-2026",
                "Offer_Price": "259.00 - 272.00",
                "Face_Value": "10.00",
            },
            {
                "Issue_Name": "Some SME Company Limited",
                "Security_Type": "Equity (SME)",
                "Issue_Start_Date": "18-Nov-2026",
                "Issue_End_Date": "20-Nov-2026",
                "Offer_Price": "50.00",
                "Face_Value": "10.00",
            },
            {
                "Issue_Name": "Corporate Bond Series I",
                "Security_Type": "Debt",
                "Issue_Start_Date": "18-Nov-2026",
                "Issue_End_Date": "20-Nov-2026",
                "Offer_Price": "1000.00",
                "Face_Value": "1000.00",
            },
        ]
        mock_session.get.return_value = mock_resp
        scraper.session = mock_session

        items = scraper.fetch_bse_ipos()
        self.assertEqual(len(items), 1)
        self.assertEqual(items[0]["company_name"], "Crystal Crop Protection Limited")
        self.assertEqual(items[0]["open_date"], "2026-11-18")
        self.assertEqual(items[0]["close_date"], "2026-11-20")

    def test_nse_scraper_filters_emerge(self):
        scraper = NseIpoScraper()
        mock_session = MagicMock()
        mock_resp = MagicMock()
        mock_resp.status_code = 200
        mock_resp.json.return_value = {
            "data": [
                {
                    "symbol": "MCL",
                    "companyName": "Mahanadi Coalfields Limited",
                    "series": "EQ",
                    "issueStartDate": "19-Nov-2026",
                    "issueEndDate": "23-Nov-2026",
                    "priceBand": "129-136",
                    "issueSize": "4200",
                },
                {
                    "symbol": "WATRANA",
                    "companyName": "Watrana Rentals Limited",
                    "series": "SM",
                    "issueStartDate": "19-Nov-2026",
                    "issueEndDate": "23-Nov-2026",
                    "priceBand": "232-245",
                    "issueSize": "45",
                },
            ]
        }
        mock_session.get.return_value = mock_resp
        scraper.session = mock_session

        items = scraper.fetch_nse_ipos()
        self.assertEqual(len(items), 1)
        self.assertEqual(items[0]["symbol"], "MCL")
        self.assertEqual(items[0]["company_name"], "Mahanadi Coalfields Limited")
        self.assertEqual(items[0]["open_date"], "2026-11-19")
        self.assertEqual(items[0]["close_date"], "2026-11-23")

    def test_nse_deep_issue_and_bid_details(self):
        scraper = NseIpoScraper()
        mock_session = MagicMock()

        # Mock detail response
        mock_resp_detail = MagicMock()
        mock_resp_detail.status_code = 200
        mock_resp_detail.json.return_value = {
            "issueInfo": {
                "symbol": "MCL",
                "minBidQuantity": 110,
                "faceValue": "10",
                "tickSize": "1",
                "registrar": "KFin Technologies Limited",
                "leadManager": "SBI Capital Markets, ICICI Securities",
            }
        }

        # Mock bids response
        mock_resp_bids = MagicMock()
        mock_resp_bids.status_code = 200
        mock_resp_bids.json.return_value = {
            "noOfTimes": "2.45",
            "totalBids": "59780000",
            "sharesOffered": "24400000",
            "categories": [
                {"category": "QIB", "noOfTimes": "1.25x"},
                {"category": "NII", "noOfTimes": "3.10x"},
                {"category": "Retail", "noOfTimes": "4.80x"},
            ],
        }

        def mock_get(url, **kwargs):
            if "ipo-detail" in url:
                return mock_resp_detail
            elif "ipo-bid-details" in url:
                return mock_resp_bids
            resp = MagicMock()
            resp.status_code = 200
            resp.json.return_value = {}
            return resp

        mock_session.get.side_effect = mock_get
        scraper.session = mock_session

        deep = scraper.fetch_nse_issue_details("MCL")
        self.assertEqual(deep["lot_size"], 110)
        self.assertEqual(deep["face_value"], "10")
        self.assertEqual(deep["tick_size"], "1")
        self.assertEqual(deep["registrar"], "KFin Technologies Limited")
        self.assertEqual(len(deep["lead_managers"]), 2)
        self.assertEqual(deep["subscription"]["total"], "2.45x")
        self.assertEqual(deep["subscription"]["qib"], "1.25x")
        self.assertEqual(deep["subscription"]["nii"], "3.10x")
        self.assertEqual(deep["subscription"]["retail"], "4.80x")

    def test_nse_current_issue_with_subscription_multiples(self):
        """Test parsing real NSE current issue payload with noOfTime, noOfsharesBid, noOfSharesOffered."""
        scraper = NseIpoScraper()
        mock_session = MagicMock()
        mock_resp = MagicMock()
        mock_resp.status_code = 200
        mock_resp.json.return_value = [
            {
                "companyName": "Mahanadi Coalfields Limited",
                "symbol": "MAHACOAL",
                "series": "EQ",
                "issueStartDate": "19-Nov-2026",
                "issueEndDate": "23-Nov-2026",
                "priceBand": "Rs.129 to Rs.136",
                "issueSize": "493068045",
                "status": "Active",
                "noOfSharesOffered": "4.93068045E8",
                "noOfsharesBid": "5.640624E7",
                "noOfTime": "0.11439849037469058",
            }
        ]
        mock_session.get.return_value = mock_resp
        scraper.session = mock_session

        items = scraper.fetch_nse_ipos()
        self.assertEqual(len(items), 1)
        self.assertEqual(items[0]["symbol"], "MAHACOAL")
        self.assertEqual(items[0]["subscription"]["total"], "0.11x")
        self.assertEqual(items[0]["subscription"]["total_bids"], "56406240")
        self.assertEqual(items[0]["subscription"]["shares_offered"], "493068045")
        self.assertEqual(items[0]["subscription"]["source"], "NSE India Official Bidding Feed")

    def test_nse_active_category_datalist(self):
        """Test parsing official NSE dataList structure with noOfTotalMeant (times) per category."""
        scraper = NseIpoScraper()
        mock_session = MagicMock()

        mock_resp = MagicMock()
        mock_resp.status_code = 200
        mock_resp.json.return_value = {
            "symbol": "MAHACOAL",
            "updateTime": "23-Nov-2026 17:00:00",
            "dataList": [
                {
                    "category": "Category",
                    "noOfShareOffered": "No.of shares offered/reserved",
                    "noOfSharesBid": "No. of shares bid for",
                    "noOfTotalMeant": "No. of times of total meant for the category",
                },
                {
                    "category": "Qualified Institutional Buyers(QIBs)",
                    "noOfShareOffered": "246534022",
                    "noOfSharesBid": "19722720",
                    "noOfTotalMeant": "0.08",
                },
                {
                    "category": "Non Institutional Investors",
                    "noOfShareOffered": "73960207",
                    "noOfSharesBid": "10354428",
                    "noOfTotalMeant": "0.14",
                },
                {
                    "category": "Individual Investors",
                    "noOfShareOffered": "172573816",
                    "noOfSharesBid": "26329092",
                    "noOfTotalMeant": "0.15",
                },
                {
                    "category": "Total",
                    "noOfShareOffered": "493068045",
                    "noOfSharesBid": "56406240",
                    "noOfTotalMeant": "0.11",
                },
            ],
        }

        mock_session.get.return_value = mock_resp
        scraper.session = mock_session

        deep = scraper.fetch_nse_issue_details("MAHACOAL")
        sub = deep["subscription"]
        self.assertEqual(sub["total"], "0.11x")
        self.assertEqual(sub["qib"], "0.08x")
        self.assertEqual(sub["qib_bids"], "19722720")
        self.assertEqual(sub["qib_offered"], "246534022")
        self.assertEqual(sub["nii"], "0.14x")
        self.assertEqual(sub["nii_bids"], "10354428")
        self.assertEqual(sub["retail"], "0.15x")
        self.assertEqual(sub["retail_bids"], "26329092")
        self.assertEqual(sub["total_bids"], "56406240")
        self.assertEqual(sub["shares_offered"], "493068045")
        self.assertEqual(sub["updated_at"], "23-Nov-2026 17:00:00")


class TestIpoFormatters(unittest.TestCase):
    def setUp(self):
        self.sample_ipo = {
            "id": "vishal-mega-mart",
            "company_name": "Vishal Mega Mart Limited",
            "symbol": "VISHAL",
            "open_date": "2026-12-11",
            "close_date": "2026-12-13",
            "allotment_date": "2026-12-16",
            "listing_date": "2026-12-18",
            "price_band": "₹74 to ₹78",
            "cut_off_price": 78,
            "lot_size": 190,
            "min_investment": 14820,
            "issue_size_cr": "8,000",
            "fresh_issue_cr": "0",
            "ofs_cr": "8,000",
            "gmp": "+₹18.00",
            "gmp_percent": "+23.08%",
            "est_listing_price": "₹96.00",
            "kostak": "₹400",
            "sub2sauda": "₹2,500",
            "reservation": {
                "qib_pct": "50%",
                "nii_pct": "15%",
                "retail_pct": "35%",
            },
            "financials": {
                "revenue": "8,911.90",
                "pat": "461.94",
            },
            "kpis": {
                "pe_ratio": "38.5",
                "ronw": "19.16%",
                "market_cap": "35,000",
            },
            "drhp_objects": [
                "Achieve listing benefits on stock exchanges",
                "Offer for Sale by Samayat Services LLP",
            ],
            "promoter_holding": {
                "pre_issue": "96.46%",
                "post_issue": "74.50%",
            },
            "lead_managers": ["Kotak Mahindra Capital", "ICICI Securities"],
            "registrar": {
                "name": "KFin Technologies Limited",
                "url": "https://kosmic.kfintech.com/ipostatus/",
            },
            "about": "One of India's leading hypermarket operators.",
        }

    def test_new_ipo_alert(self):
        msg = format_new_ipo_alert(self.sample_ipo)
        self.assertIn("NEW MAINBOARD IPO ALERT", msg)
        self.assertIn("Vishal Mega Mart Limited", msg)
        self.assertIn("@ipocentral", msg)
        self.assertIn("SEBI DRHP ISSUE ALLOCATION", msg)
        self.assertIn("QIB Quota", msg)
        self.assertIn("50%", msg)
        self.assertIn("RESTATED CONSOLIDATED FINANCIALS", msg)
        self.assertIn("OBJECTS OF THE ISSUE", msg)
        self.assertIn("Kostak:</b> <code>₹400</code>", msg)
        self.assertIn("KFin Technologies Limited", msg)
        self.assertLess(len(msg), 4000)

    def test_opens_today_alert(self):
        msg = format_opens_today_alert(self.sample_ipo)
        self.assertIn("IPO OPENS TODAY", msg)
        self.assertIn("Kostak:</b> <code>₹400</code>", msg)
        self.assertLess(len(msg), 4000)

    def test_closing_today_alert(self):
        msg = format_closing_today_alert(self.sample_ipo)
        self.assertIn("IPO CLOSING TODAY", msg)
        self.assertLess(len(msg), 4000)

    def test_allotment_out_alert(self):
        msg = format_allotment_out_alert(self.sample_ipo)
        self.assertIn("IPO ALLOTMENT OUT", msg)
        self.assertIn("https://kosmic.kfintech.com/ipostatus/", msg)
        self.assertLess(len(msg), 4000)

    def test_listing_today_alert(self):
        self.sample_ipo["listing_price"] = "₹98.00"
        self.sample_ipo["listing_gain"] = "+25.64%"
        msg = format_listing_today_alert(self.sample_ipo)
        self.assertIn("IPO LISTING TODAY", msg)
        self.assertIn("₹98.00", msg)
        self.assertLess(len(msg), 4000)

    def test_gmp_dashboard(self):
        msg = format_gmp_dashboard([self.sample_ipo], as_of_date="19-Nov-2024")
        self.assertIn("MAINBOARD IPO: LIVE GMP DASHBOARD", msg)
        self.assertIn("Vishal Mega Mart Limited", msg)
        self.assertIn("+₹18.00", msg)
        self.assertIn("+23.08%", msg)
        self.assertIn("Kostak: <code>₹400</code>", msg)
        self.assertIn("18 Dec 2026", msg)
        self.assertIn("https://kosmic.kfintech.com/ipostatus/", msg)
        self.assertIn("₹8,000 Cr", msg)
        self.assertLess(len(msg), 4000)

    def test_format_issue_size(self):
        self.assertEqual(format_issue_size("4,200"), "₹4,200 Cr")
        self.assertEqual(format_issue_size("1,500 Cr"), "₹1,500 Cr")
        self.assertEqual(format_issue_size("₹4,200 Cr"), "₹4,200 Cr")
        self.assertEqual(format_issue_size(42000000000), "₹4,200 Cr")
        self.assertEqual(format_issue_size(""), "TBA")
        self.assertEqual(format_issue_size(None), "TBA")

    def test_derive_demat_date(self):
        # 1 day before listing
        self.assertEqual(derive_demat_date("2026-11-24", "2026-11-26", "2026-11-23"), "2026-11-25")
        # 1 day after allotment
        self.assertEqual(derive_demat_date("2026-11-23", "2026-11-25", "2026-11-20"), "2026-11-24")
        # Fallback when None
        self.assertEqual(derive_demat_date(None, None, None), "Prior to Listing")

    def test_get_registrar_link_html(self):
        link_intime = get_registrar_link_html("Link Intime India Private Ltd")
        self.assertIn("linkintime.co.in", link_intime)
        self.assertIn("Link Intime", link_intime)

        kfin = get_registrar_link_html({"name": "KFin Technologies", "url": "https://kosmic.kfintech.com/ipostatus/"})
        self.assertIn("kosmic.kfintech.com", kfin)

        none_link = get_registrar_link_html(None)
        self.assertEqual(none_link, "")

    def test_curated_post_critical_fields(self):
        # Verify Opens Today alert has listing date, registrar link, demat credit date, ipo size
        opens_msg = format_opens_today_alert(self.sample_ipo)
        self.assertIn("18 Dec 2026", opens_msg)
        self.assertIn("17 Dec 2026", opens_msg)
        self.assertIn("https://kosmic.kfintech.com/ipostatus/", opens_msg)
        self.assertIn("₹8,000 Cr", opens_msg)

        # Verify Closing Today alert has listing date, registrar link, demat credit date, ipo size
        closing_msg = format_closing_today_alert(self.sample_ipo)
        self.assertIn("18 Dec 2026", closing_msg)
        self.assertIn("17 Dec 2026", closing_msg)
        self.assertIn("https://kosmic.kfintech.com/ipostatus/", closing_msg)
        self.assertIn("₹8,000 Cr", closing_msg)

        # Verify Live GMP Movement alert has listing date, registrar link, demat credit date, ipo size
        gmp_msg = format_gmp_update_alert(self.sample_ipo, old_gmp="+₹10.00", surge_text="Surge")
        self.assertIn("IPO Listing Date:</b> <b>18 Dec 2026</b>", gmp_msg)
        self.assertIn("Demat Credit:</b> 17 Dec 2026", gmp_msg)
        self.assertIn("Registrar:</b> <a href=\"https://kosmic.kfintech.com/ipostatus/\">KFin Technologies</a>", gmp_msg)
        self.assertIn("IPO Issue Size:</b> ₹8,000 Cr", gmp_msg)

    def test_bids_telemetry_lines_and_odds(self):
        sub_high_qib = {
            "total": "5.29x",
            "qib": "15.74x",
            "nii": "2.73x",
            "retail": "2.07x",
        }
        lines = format_bids_telemetry_lines(sub_high_qib)
        self.assertEqual(len(lines), 4)
        self.assertIn("Total Bids:</b> <code>5.29x</code>", lines[0])
        self.assertIn("QIB (FII):</b> <code>15.74x</code> 🔥", lines[1])
        self.assertIn("NII (HNI):</b> <code>2.73x</code>", lines[2])
        self.assertIn("Retail:</b> <code>2.07x</code> (~48.3% Odds)", lines[3])

        # Test low QIB warning and undersubscribed retail odds
        sub_low_qib = {
            "total": "0.85x",
            "qib": "0.45x",
            "nii": "0.60x",
            "retail": "0.95x",
        }
        lines_low = format_bids_telemetry_lines(sub_low_qib)
        self.assertIn("QIB (FII):</b> <code>0.45x</code> ⚠️", lines_low[1])
        self.assertIn("Retail:</b> <code>0.95x</code> (~100% Odds)", lines_low[3])

    def test_dashboard_smart_attention_badges(self):
        ipo_fresh = {
            "company_name": "Fresh Co Ltd",
            "price_band": "₹100 - ₹105",
            "lot_size": 100,
            "issue_size_cr": "500",
            "fresh_issue_cr": "500",
            "ofs_cr": "0",
            "open_date": "2026-12-01",
            "close_date": "2026-12-03",
            "listing_date": "2026-12-08",
            "gmp": "+₹25.00",
            "gmp_percent": "+23.81%",
            "subscription": {
                "total": "12.5x",
                "qib": "25.0x",
                "nii": "8.0x",
                "retail": "4.0x",
            },
        }
        dash_fresh = format_gmp_dashboard([ipo_fresh], as_of_date="2026-12-02")
        self.assertIn("100% Fresh 🟢", dash_fresh)
        self.assertIn("+23.81%</code>) 🟢", dash_fresh)
        self.assertIn("QIB (FII):</b> <code>25.0x</code> 🔥", dash_fresh)
        self.assertIn("Retail:</b> <code>4.0x</code> (~25.0% Odds)", dash_fresh)

        ipo_ofs = {
            "company_name": "OFS Exit Co Ltd",
            "price_band": "₹200 - ₹210",
            "lot_size": 50,
            "issue_size_cr": "1000",
            "fresh_issue_cr": "0",
            "ofs_cr": "1000",
            "open_date": "2026-12-01",
            "close_date": "2026-12-03",
            "listing_date": "2026-12-08",
            "gmp": "-₹10.00",
            "gmp_percent": "-4.76%",
        }
        dash_ofs = format_gmp_dashboard([ipo_ofs], as_of_date="2026-12-02")
        self.assertIn("100% OFS ⚠️", dash_ofs)
        self.assertIn("-4.76%</code>) 🔻", dash_ofs)

    def test_closing_today_telemetry_box(self):
        ipo = dict(self.sample_ipo)
        ipo["fresh_issue_cr"] = "6000"
        ipo["ofs_cr"] = "2000"
        ipo["subscription"] = {
            "total": "4.50x",
            "qib": "12.00x",
            "nii": "3.10x",
            "retail": "2.50x",
        }
        msg = format_closing_today_alert(ipo)
        self.assertIn("FINAL DAY SUBSCRIPTION TELEMETRY", msg)
        self.assertIn("QIB (Inst):</b> <code>12.00x</code> 🔥", msg)
        self.assertIn("Retail RII:</b> <code>2.50x</code> (~40.0% Odds)", msg)
        self.assertIn("75% Fresh 🟢", msg)


class TestLifecycleEngine(unittest.TestCase):
    def test_already_listed_ipos_not_announced(self):
        # A past listed IPO must NEVER trigger NEW_IPO_ANNOUNCED
        listed_ipo = {
            "id": "swiggy",
            "company_name": "Swiggy Limited",
            "listing_price": "₹412.00",
            "listing_gain": "+5.64%",
            "listing_date": "2024-11-13",
            "status": "LISTED",
            "is_already_listed": True,
        }
        events = evaluate_ipo_events(listed_ipo, today_str="2026-11-19", posted_events_set=set())
        self.assertEqual(len(events), 0)

    def test_active_upcoming_ipo_announcement(self):
        upcoming_ipo = {
            "id": "future-ipo",
            "company_name": "Future Tech Limited",
            "open_date": "2026-12-01",
            "close_date": "2026-12-03",
            "listing_date": "2026-12-08",
            "price_band": "₹200 to ₹210",
            "issue_size_cr": "1,000",
            "is_already_listed": False,
        }
        events = evaluate_ipo_events(upcoming_ipo, today_str="2026-11-19", posted_events_set=set())
        event_types = [e[0] for e in events]
        self.assertIn("NEW_IPO_ANNOUNCED", event_types)

    def test_date_range_parsing(self):
        d1, d2 = parse_date_range("18 Nov - 20 Nov")
        self.assertEqual(d1, "2026-11-18")
        self.assertEqual(d2, "2026-11-20")

        d1, d2 = parse_date_range("19 Nov - 23 Nov")
        self.assertEqual(d1, "2026-11-19")
        self.assertEqual(d2, "2026-11-23")

    def test_live_ipo_event_scheduling(self):
        # Mahanadi Coalfields opens today (19-Nov-2026)
        mcl = {
            "id": "mahanadi-coalfields",
            "company_name": "Mahanadi Coalfields Limited",
            "open_date": "2026-11-19",
            "close_date": "2026-11-23",
            "price_band": "₹129 to ₹136",
            "is_already_listed": False,
        }
        events = evaluate_ipo_events(mcl, today_str="2026-11-19", posted_events_set=set())
        event_types = [e[0] for e in events]
        self.assertIn("IPO_OPENS_TODAY", event_types)
        # Verify no duplicate NEW_IPO_ANNOUNCED on opening day
        self.assertNotIn("NEW_IPO_ANNOUNCED", event_types)

        # Crystal Crop Protection is currently active (Day 2: 18-Nov to 20-Nov)
        crystal = {
            "id": "crystal-crop-protection",
            "company_name": "Crystal Crop Protection Limited",
            "open_date": "2026-11-18",
            "close_date": "2026-11-20",
            "price_band": "₹259 to ₹272",
            "is_already_listed": False,
        }
        events = evaluate_ipo_events(crystal, today_str="2026-11-19", posted_events_set=set())
        event_types = [e[0] for e in events]
        self.assertIn("NEW_IPO_ANNOUNCED", event_types)

    def test_significant_gmp_movement_thresholds(self):
        # Routine ₹1 fluctuation -> should NOT trigger
        is_sig, _ = check_significant_gmp_movement("+₹18.00", "+₹19.00")
        self.assertFalse(is_sig)

        # Large surge (+₹18 to +₹28) -> SHOULD trigger (+55.6% Surge)
        is_sig, text = check_significant_gmp_movement("+₹18.00", "+₹28.00")
        self.assertTrue(is_sig)
        self.assertIn("Surge", text)

        # Large drop (+₹18 to +₹10) -> SHOULD trigger (-44.4% Drop)
        is_sig, text = check_significant_gmp_movement("+₹18.00", "+₹10.00")
        self.assertTrue(is_sig)
        self.assertIn("Drop", text)

        # Doubling (+₹3 to +₹6) -> SHOULD trigger (+100% Surge)
        is_sig, text = check_significant_gmp_movement("+₹3.00", "+₹6.00")
        self.assertTrue(is_sig)

    def test_gmp_update_alert_format(self):
        ipo = {
            "company_name": "Crystal Crop Protection Limited",
            "symbol": "CRYSTAL",
            "price_band": "₹259 to ₹272",
            "open_date": "2026-11-18",
            "close_date": "2026-11-20",
            "gmp": "+₹28.00",
            "gmp_percent": "+10.29%",
            "est_listing_price": "₹300.00",
            "kostak": "₹350",
            "subscription": {
                "qib": "1.80x",
                "retail": "4.50x",
                "total": "3.20x",
            },
        }
        msg = format_gmp_update_alert(ipo, old_gmp="+₹18.00", surge_text="(+55.6% Surge 📈)")
        self.assertIn("LIVE GMP MOVEMENT ALERT", msg)
        self.assertIn("Previous GMP:</b> +₹18.00", msg)
        self.assertIn("+₹28.00", msg)
        self.assertIn("Surge", msg)
        self.assertIn("NSE Demand", msg)

    def test_telegraph_node_structure_and_cta(self):
        from telegraph_publisher import TelegraphPublisher
        publisher = TelegraphPublisher(token_file="/tmp/.test_telegraph_token")
        sample_ipo = {
            "company_name": "Mahanadi Coalfields Limited",
            "symbol": "MAHACOAL",
            "price_band": "₹129 - ₹136",
            "open_date": "2026-11-19",
            "close_date": "2026-11-23",
            "allotment_date": "2026-11-24",
            "listing_date": "2026-11-26",
            "issue_size_cr": "4,200",
            "gmp": "+₹3.00",
            "gmp_percent": 2.21,
            "est_listing_price": "₹139 (+2.21%)",
            "about": "Coal India subsidiary.",
            "financials": {"revenue": "28,450.00", "pat": "8,120.00"},
            "kpis": {"pe_ratio": "10.4", "ronw": "40.90%"},
            "registrar": {"name": "KFin Technologies Limited", "url": "https://kosmic.kfintech.com/ipostatus/"},
        }
        nodes = publisher.build_ipo_article_nodes(sample_ipo)
        self.assertGreater(len(nodes), 10)

        # Check for presence of H3 headings
        h3_tags = [n.get("children", [""])[0] for n in nodes if n.get("tag") == "h3"]
        self.assertTrue(any("Issue Details & Complete Timetable" in h for h in h3_tags))
        self.assertTrue(any("Live Grey Market Premium" in h for h in h3_tags))
        self.assertTrue(any("Financial Highlights" in h for h in h3_tags))

        # Check for Telegram CTA link
        raw_json = json.dumps(nodes)
        self.assertIn("https://t.me/ipocentral", raw_json)
        self.assertIn("Join @ipocentral on Telegram", raw_json)

    def test_telegraph_publish_mock(self):
        from telegraph_publisher import TelegraphPublisher
        publisher = TelegraphPublisher(token_file="/tmp/.test_telegraph_token")
        publisher.access_token = "mock_token_abc"

        with unittest.mock.patch("requests.post") as mock_post:
            mock_post.return_value.status_code = 200
            mock_post.return_value.json.return_value = {
                "ok": True,
                "result": {"url": "https://telegra.ph/Mahanadi-Coalfields-DRHP-Review-11-19"},
            }
            url = publisher.publish_ipo_review({"company_name": "Mahanadi Coalfields Limited"})
            self.assertEqual(url, "https://graph.org/Mahanadi-Coalfields-DRHP-Review-11-19")

    def test_instant_view_links_in_telegram_alerts(self):
        ipo_with_tg = {
            "company_name": "Mahanadi Coalfields Limited",
            "symbol": "MAHACOAL",
            "price_band": "₹129 - ₹136",
            "open_date": "2026-11-19",
            "close_date": "2026-11-23",
            "allotment_date": "2026-11-24",
            "listing_date": "2026-11-26",
            "issue_size_cr": "4,200",
            "gmp": "+₹3.00",
            "gmp_percent": "+2.21%",
            "est_listing_price": "₹139 (+2.21%)",
            "telegraph_url": "https://telegra.ph/Mahanadi-Coalfields-DRHP-Review-11-19",
            "registrar": {"name": "KFin Technologies", "url": "https://kosmic.kfintech.com/ipostatus/"},
        }

        # 1. Opening Today Alert
        opens_msg = format_opens_today_alert(ipo_with_tg)
        self.assertIn("https://graph.org/Mahanadi-Coalfields-DRHP-Review-11-19", opens_msg)
        self.assertIn("Instant View", opens_msg)

        # 2. New IPO Alert
        new_msg = format_new_ipo_alert(ipo_with_tg)
        self.assertIn("https://graph.org/Mahanadi-Coalfields-DRHP-Review-11-19", new_msg)
        self.assertIn("Instant View", new_msg)

        # 3. GMP Dashboard
        dash_msg = format_gmp_dashboard([ipo_with_tg], as_of_date="19-Nov-2026")
        self.assertIn("https://graph.org/Mahanadi-Coalfields-DRHP-Review-11-19", dash_msg)
        self.assertIn("Instant View", dash_msg)

    def test_nse_issue_information_html_scraping(self):
        """
        Verify that NseIpoScraper parses the official 5-column HTML table from
        https://www.nseindia.in/market-data/issue-information?symbol=MAHACOAL&series=EQ&type=Active
        """
        from ipo_scrapers import NseIpoScraper

        html_sample = """
        <!DOCTYPE html>
        <html>
        <body>
        <table id="ipo-bid-details-table" class="table">
          <thead>
            <tr>
              <th>SR. NO.</th>
              <th>CATEGORY</th>
              <th>NO OF SHARES OFFERED/ RESERVED</th>
              <th>NO OF SHARES BID FOR</th>
              <th>NO OF TIMES OF TOTAL MEANT FOR THE CATEGORY</th>
            </tr>
          </thead>
          <tbody>
            <tr>
              <td>1</td>
              <td>Qualified Institutional Buyers(QIBs)</td>
              <td>11,25,12,171</td>
              <td>18,13,18,390</td>
              <td>1.61</td>
            </tr>
            <tr>
              <td>2</td>
              <td>Non-Institutional Investors</td>
              <td>8,43,84,129</td>
              <td>3,88,16,700</td>
              <td>0.46</td>
            </tr>
            <tr>
              <td>3</td>
              <td>Individual Investors</td>
              <td>19,68,96,300</td>
              <td>7,87,58,520</td>
              <td>0.40</td>
            </tr>
            <tr>
              <td>4</td>
              <td>Total</td>
              <td>49,30,68,045</td>
              <td>74,86,87,060</td>
              <td>1.52</td>
            </tr>
          </tbody>
        </table>
        </body>
        </html>
        """
        scraper = NseIpoScraper()
        with unittest.mock.patch.object(scraper.session, "get") as mock_get:
            mock_resp = unittest.mock.MagicMock()
            mock_resp.status_code = 200
            mock_resp.text = html_sample
            mock_resp.json.side_effect = Exception("Not a JSON endpoint")
            mock_get.return_value = mock_resp

            details = scraper.fetch_nse_issue_details("MAHACOAL")
            sub = details.get("subscription", {})
            self.assertEqual(sub.get("qib"), "1.61x")
            self.assertEqual(sub.get("qib_bids"), "181318390")
            self.assertEqual(sub.get("qib_offered"), "112512171")
            self.assertEqual(sub.get("nii"), "0.46x")
            self.assertEqual(sub.get("nii_bids"), "38816700")
            self.assertEqual(sub.get("nii_offered"), "84384129")
            self.assertEqual(sub.get("retail"), "0.40x")
            self.assertEqual(sub.get("retail_bids"), "78758520")
            self.assertEqual(sub.get("retail_offered"), "196896300")
            self.assertEqual(sub.get("total"), "1.52x")
            self.assertEqual(sub.get("total_bids"), "748687060")
            self.assertEqual(sub.get("shares_offered"), "493068045")
            self.assertIn("issue-information", sub.get("source", ""))

    def test_mahacoal_master_data_matches_nse_issue_information(self):
        """
        Verify that both master JSON files contain the exact Day 3 closing numbers
        matching https://www.nseindia.in/market-data/issue-information?symbol=MAHACOAL&series=EQ&type=Active
        """
        for path in ["ipo_master.json", "assets/data/ipo_master.json"]:
            with open(path, "r") as f:
                data = json.load(f)
            mahacoal = next((item for item in data if item.get("symbol") == "MAHACOAL" or item.get("id") == "mahanadi-coalfields"), None)
            self.assertIsNotNone(mahacoal, f"MAHACOAL not found in {path}")
            sub = mahacoal.get("subscription", {})

            # QIB row: 11,25,12,171 offered, 18,13,18,390 bids, 1.61x
            self.assertEqual(sub.get("qib"), "1.61x")
            self.assertEqual(sub.get("qib_offered"), "112512171")
            self.assertEqual(sub.get("qib_bids"), "181318390")

            # NII row: 8,43,84,129 offered, 3,88,16,700 bids, 0.46x
            self.assertEqual(sub.get("nii"), "0.46x")
            self.assertEqual(sub.get("nii_offered"), "84384129")
            self.assertEqual(sub.get("nii_bids"), "38816700")

            # Retail row: 19,68,96,300 offered, 7,87,58,520 bids, 0.40x
            self.assertEqual(sub.get("retail"), "0.40x")
            self.assertEqual(sub.get("retail_offered"), "196896300")
            self.assertEqual(sub.get("retail_bids"), "78758520")

            # Total row: 49,30,68,045 offered, 74,86,87,060 bids, 1.52x
            self.assertEqual(sub.get("total"), "1.52x")
            self.assertEqual(sub.get("shares_offered"), "493068045")
            self.assertEqual(sub.get("total_bids"), "748687060")

    def test_nse_demand_graph_html_scraping(self):
        """
        Verify that NseIpoScraper parses the official Demand Graph tab from
        https://www.nseindia.in/market-data/issue-information?symbol=MAHACOAL&series=EQ&type=Active
        including summary cards and cumulative price bidding ladder.
        """
        from ipo_scrapers import NseIpoScraper

        html_sample = """
        <!DOCTYPE html>
        <html>
        <body>
        <div class="demand-graph-tab">
          <div>Total Issue Size 49,30,68,045</div>
          <div>Total Bids Received 31,18,50,220</div>
          <div>Total Bids Received at Cut-off price 7,49,99,870</div>
          <div>No. of times issue is subscribed 0.63</div>
          <table>
            <thead>
              <tr>
                <th>Price</th>
                <th>&gt;=129</th>
                <th>130</th>
                <th>131</th>
                <th>132</th>
                <th>133</th>
                <th>134</th>
                <th>135</th>
                <th>136</th>
                <th>Cut-Off</th>
              </tr>
            </thead>
            <tbody>
              <tr>
                <td>No of Share(in Lakh)</td>
                <td>31,18,50,220</td>
                <td>30,96,04,900</td>
                <td>30,91,34,980</td>
                <td>30,90,58,420</td>
                <td>30,89,78,890</td>
                <td>30,89,38,520</td>
                <td>30,89,08,160</td>
                <td>30,88,53,930</td>
                <td>7,49,99,870</td>
              </tr>
            </tbody>
          </table>
        </div>
        </body>
        </html>
        """
        scraper = NseIpoScraper()
        with unittest.mock.patch.object(scraper.session, "get") as mock_get:
            mock_resp = unittest.mock.MagicMock()
            mock_resp.status_code = 200
            mock_resp.text = html_sample
            mock_resp.json.side_effect = Exception("Not a JSON endpoint")
            mock_get.return_value = mock_resp

            details = scraper.fetch_nse_issue_details("MAHACOAL")
            dg = details.get("demand_graph", {})
            self.assertEqual(dg.get("total_issue_size"), "493068045")
            self.assertEqual(dg.get("total_bids"), "311850220")
            self.assertEqual(dg.get("cut_off_bids"), "74999870")
            self.assertEqual(dg.get("no_of_times"), "0.63x")
            self.assertEqual(len(dg.get("price_levels", [])), 9)

            # Cap price check: >= 136 with 30,88,53,930 shares
            cap_entry = next((item for item in dg["price_levels"] if "136" in item["price"]), None)
            self.assertIsNotNone(cap_entry)
            self.assertEqual(cap_entry["shares"], "308853930")

            # Cut-off check: 7,49,99,870 shares
            cutoff_entry = next((item for item in dg["price_levels"] if "cut" in item["price"].lower()), None)
            self.assertIsNotNone(cutoff_entry)
            self.assertEqual(cutoff_entry["shares"], "74999870")

    def test_mahacoal_master_data_demand_graph(self):
        """
        Verify that both master JSON files contain the exact Demand Graph data
        matching https://www.nseindia.in/market-data/issue-information?symbol=MAHACOAL&series=EQ&type=Active
        """
        for path in ["ipo_master.json", "assets/data/ipo_master.json"]:
            with open(path, "r") as f:
                data = json.load(f)
            mahacoal = next((item for item in data if item.get("symbol") == "MAHACOAL" or item.get("id") == "mahanadi-coalfields"), None)
            self.assertIsNotNone(mahacoal, f"MAHACOAL not found in {path}")
            dg = mahacoal.get("demand_graph", {})

            self.assertEqual(dg.get("total_issue_size"), "493068045")
            self.assertEqual(dg.get("total_bids"), "311850220")
            self.assertEqual(dg.get("cut_off_bids"), "74999870")
            self.assertEqual(dg.get("no_of_times"), "0.63x")
            self.assertEqual(len(dg.get("price_levels", [])), 9)


class TestPostingWindow(unittest.TestCase):
    def test_posting_hours_configuration(self):
        """Verify strict posting window is configured between 09:00 AM IST and 08:00 PM IST."""
        self.assertEqual(POSTING_START_HOUR_IST, 9)
        self.assertEqual(POSTING_END_HOUR_IST, 20)

    def test_quiet_hours_at_night_suppressed(self):
        """Verify dispatches are strictly paused after 08:00 PM IST (20:00) until 09:00 AM IST."""
        # 8:00 PM IST (20:00) - Quiet hours start
        t_2000 = datetime(2026, 12, 30, 20, 0, tzinfo=IST)
        self.assertFalse(is_posting_window(t_2000))

        # 8:30 PM IST (20:30)
        t_2030 = datetime(2026, 12, 30, 20, 30, tzinfo=IST)
        self.assertFalse(is_posting_window(t_2030))

        # 10:00 PM IST (22:00)
        t_2200 = datetime(2026, 12, 30, 22, 0, tzinfo=IST)
        self.assertFalse(is_posting_window(t_2200))

        # 11:59 PM IST (23:59)
        t_2359 = datetime(2026, 12, 30, 23, 59, tzinfo=IST)
        self.assertFalse(is_posting_window(t_2359))

        # 02:00 AM IST (02:00)
        t_0200 = datetime(2026, 12, 30, 2, 0, tzinfo=IST)
        self.assertFalse(is_posting_window(t_0200))

        # 08:59 AM IST (08:59) - Morning before 9:00 AM
        t_0859 = datetime(2026, 12, 30, 8, 59, tzinfo=IST)
        self.assertFalse(is_posting_window(t_0859))

    def test_active_daytime_window_allowed(self):
        """Verify dispatches are allowed from 09:00 AM IST to 07:59 PM IST."""
        # 09:00 AM IST - Morning posting window opens
        t_0900 = datetime(2026, 12, 30, 9, 0, tzinfo=IST)
        self.assertTrue(is_posting_window(t_0900))

        # 12:30 PM IST
        t_1230 = datetime(2026, 12, 30, 12, 30, tzinfo=IST)
        self.assertTrue(is_posting_window(t_1230))

        # 04:30 PM IST
        t_1630 = datetime(2026, 12, 30, 16, 30, tzinfo=IST)
        self.assertTrue(is_posting_window(t_1630))

        # 07:59 PM IST (19:59) - Last minute before 8:00 PM cut-off
        t_1959 = datetime(2026, 12, 30, 19, 59, tzinfo=IST)
        self.assertTrue(is_posting_window(t_1959))

    def test_utc_conversion_to_ist(self):
        """Verify that UTC datetimes are properly converted to IST before checking."""
        # 14:30 UTC = 20:00 IST (8:00 PM) -> Should be False
        utc_2000_ist = datetime(2026, 12, 30, 14, 30, tzinfo=timezone.utc)
        self.assertFalse(is_posting_window(utc_2000_ist))

        # 03:30 UTC = 09:00 IST (9:00 AM) -> Should be True
        utc_0900_ist = datetime(2026, 12, 30, 3, 30, tzinfo=timezone.utc)
        self.assertTrue(is_posting_window(utc_0900_ist))


if __name__ == "__main__":
    unittest.main()
