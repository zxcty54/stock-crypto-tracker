#!/usr/bin/env python3
"""
IPO TELEGRAM POST FORMATTER (INSTITUTIONAL DRHP EDITION)
=========================================================
Generates comprehensive, institutional-grade HTML messages for Telegram (@ipocentral).

Includes every critical detail required by retail, HNI & institutional investors:
1. TEST_VERIFICATION - System test and verification broadcast
2. NEW_IPO_ANNOUNCED - Full DRHP Analysis: Timetable, Ticket Sizes (Retail, sNII, bNII),
                       Fresh vs OFS, Live GMP + Kostak + Sub2Sauda, Quota Allocation,
                       Multi-year Restated Financials, Valuation KPIs (P/E, RoNW, RoCE, MCap),
                       Objects of the Issue, Promoters Pre/Post holding, Lead Managers & Registrar.
3. IPO_OPENS_TODAY   - Opening Day bidding alert with GMP, Kostak, lot details & cutoff times.
4. IPO_CLOSING_TODAY - Final Day bidding reminder with live subscription numbers & GMP.
5. ALLOTMENT_OUT     - Basis of Allotment finalized with 1-click direct registrar & exchange links.
6. LISTING_TODAY     - Market debut alert with issue vs listing price and listing gains.
7. GMP_DASHBOARD     - Daily snapshot of active Mainboard IPOs with GMP, Gain % & Kostak rates.
"""

from __future__ import annotations

import html
import re
from datetime import datetime, timezone, timedelta

IST = timezone(timedelta(hours=5, minutes=30))
CHANNEL_HANDLE = "@ipocentral"
CHANNEL_URL = "https://t.me/ipocentral"
DISCLAIMER = (
    "<blockquote expandable>"
    "⚠️ <b>SEBI Regulatory &amp; Educational Notice:</b>\n"
    "<i>Educational market analytics only. Not financial advice or investment recommendation. "
    "Not SEBI registered. Consult a qualified financial advisor and verify with the official Red Herring Prospectus (RHP) before applying.</i>"
    "</blockquote>"
)

REGISTRAR_PORTALS: dict[str, str] = {
    "link intime": "https://linkintime.co.in/initial_offer/public-issues.html",
    "kfin": "https://kosmic.kfintech.com/ipostatus/",
    "kfintech": "https://kosmic.kfintech.com/ipostatus/",
    "bigshare": "https://www.bigshareonline.com/ipo_Allotment.html",
    "cameo": "https://ipo.cameoindia.com/",
    "skyline": "https://www.skylinerta.com/ipo.php",
    "integrated": "https://www.integratedindia.in/",
    "purva": "https://www.purvashare.com/queries/",
    "mas services": "https://www.masserv.com/opt.asp",
    "bse": "https://www.bseindia.com/investors/appli_check.aspx",
    "nse": "https://www.nseindia.com/products/dynaContent/equities/ipos/ipo_login.jsp",
}


def safe_text(val: str | None, default: str = "TBA") -> str:
    """Escape HTML entities and provide fallback for missing data."""
    if val is None or not str(val).strip():
        return default
    return html.escape(str(val).strip())


def format_inr(val: int | float | str | None) -> str:
    """Format numeric amount into Indian numbering system (e.g. 10,44,480 instead of 1,044,480)."""
    if val is None or val == "" or val == "TBA":
        return "TBA"
    try:
        num = int(round(float(str(val).replace(",", "").replace("₹", "").strip())))
        s = str(abs(num))
        if len(s) <= 3:
            res = s
        else:
            last3 = s[-3:]
            rem = s[:-3]
            parts = []
            while len(rem) > 2:
                parts.append(rem[-2:])
                rem = rem[:-2]
            if rem:
                parts.append(rem)
            parts.reverse()
            res = ",".join(parts) + "," + last3
        return f"-{res}" if num < 0 else res
    except (ValueError, TypeError):
        return str(val)


def format_currency(val: int | float | str | None) -> str:
    """Format numeric amount into clean Indian currency string."""
    return format_inr(val)


def normalize_price_band(val: str | None) -> str:
    """Convert 'Rs.252 to Rs.265' or '1850 to 1920' into clean '₹252 – ₹265'."""
    if not val or str(val).strip() in ("TBA", "--", ""):
        return "TBA"
    s = str(val).strip()
    nums = re.findall(r"\d+(?:,\d+)*(?:\.\d+)?", s)
    if len(nums) >= 2:
        return f"₹{nums[0]} – ₹{nums[1]}"
    if len(nums) == 1:
        return f"₹{nums[0]}"
    return safe_text(s)


def format_issue_size(val: str | int | float | None) -> str:
    """Format issue size into clean '₹X,XXX Cr' string."""
    if not val or val == "TBA":
        return "TBA"
    s = str(val).strip()
    if s.endswith("Cr"):
        return s if s.startswith("₹") else f"₹{s}"
    if "crore" in s.lower() or "cr" in s.lower():
        nums = re.findall(r"\d+(?:,\d+)*(?:\.\d+)?", s)
        if nums:
            return f"₹{nums[0]} Cr"
    nums = re.findall(r"\d+(?:\.\d+)?", s.replace(",", ""))
    if nums:
        num = float(nums[0])
        # If in raw rupees (> 100 Crore in rupees = 1,000,000,000)
        if num > 1000000000:
            num = num / 10000000
        return f"₹{num:,.0f} Cr" if num.is_integer() else f"₹{num:,.2f} Cr"
    return f"₹{safe_text(s)} Cr"


def derive_demat_date(allotment_d: str | None, listing_d: str | None, close_d: str | None) -> str:
    """Derive Demat credit date via SEBI T+3 market rules."""
    for d_str, offset in [(listing_d, -1), (allotment_d, 1), (close_d, 2)]:
        if d_str and d_str != "TBA" and re.match(r"^\d{4}-\d{2}-\d{2}$", d_str):
            try:
                dt = datetime.strptime(d_str, "%Y-%m-%d")
                target = dt + timedelta(days=offset)
                if target.weekday() == 6:  # Sunday
                    target += timedelta(days=1 if offset > 0 else -1)
                elif target.weekday() == 5:  # Saturday
                    target += timedelta(days=2 if offset > 0 else -1)
                return target.strftime("%Y-%m-%d")
            except ValueError:
                pass
    return "Prior to Listing"


def clean_registrar_name(name: str) -> str:
    """Shorten registrar name and catch leaked Mumbai / Hyderabad scraper addresses."""
    if not name:
        return ""
    raw = str(name).strip().strip('"').strip()
    low = raw.lower()
    # Fix scraper pulling Link Intime / MUFG Intime address instead of name
    if "247 park" in low or "vikhroli" in low or "link intime" in low or "mufg" in low:
        return "Link Intime"
    if "selenium" in low or "kfin" in low or "gachibowli" in low:
        return "KFin Technologies"
    if "bigshare" in low:
        return "Bigshare"
    if "cameo" in low:
        return "Cameo"
    clean = re.sub(r"(?i)\s*(?:india\s*)?(?:private|pvt\.?|limited|ltd\.?)\b", "", raw).strip()
    return re.sub(r"\s+", " ", clean).strip() or raw


def format_short_date(val: str | None, include_year: bool = True) -> str:
    """Format YYYY-MM-DD into clean '19 Nov 2026' or '19 Nov'."""
    if not val or val in ("TBA", "Tentative", "Announcing Soon", "Prior to Listing"):
        return safe_text(val, default="TBA")
    s = str(val).strip()
    match = re.match(r"^(\d{4})-(\d{2})-(\d{2})$", s)
    if match:
        try:
            dt = datetime.strptime(s, "%Y-%m-%d")
            return dt.strftime("%d %b %Y") if include_year else dt.strftime("%d %b")
        except ValueError:
            pass
    return s


def format_date_range_display(open_d: str | None, close_d: str | None) -> str:
    """Format open and close dates into clean '19 – 23 Nov 2026'."""
    if not open_d or open_d in ("TBA", "Announcing Soon"):
        return format_short_date(close_d)
    if not close_d or close_d in ("TBA", "Announcing Soon"):
        return format_short_date(open_d)
    m1 = re.match(r"^(\d{4})-(\d{2})-(\d{2})$", str(open_d).strip())
    m2 = re.match(r"^(\d{4})-(\d{2})-(\d{2})$", str(close_d).strip())
    if m1 and m2:
        try:
            dt1 = datetime.strptime(str(open_d).strip(), "%Y-%m-%d")
            dt2 = datetime.strptime(str(close_d).strip(), "%Y-%m-%d")
            if dt1.year == dt2.year and dt1.month == dt2.month:
                d1 = dt1.strftime("%d")
                d2 = dt2.strftime("%d %b %Y")
                return f"{d1} – {d2}"
            elif dt1.year == dt2.year:
                d1 = dt1.strftime("%d %b")
                d2 = dt2.strftime("%d %b %Y")
                return f"{d1} – {d2}"
            d1 = dt1.strftime("%d %b %Y")
            d2 = dt2.strftime("%d %b %Y")
            return f"{d1} – {d2}"
        except ValueError:
            pass
    return f"{open_d} to {close_d}"


def format_gmp_percent(val: int | float | str | None) -> str:
    """Format GMP percentage with sign and percent symbol, e.g. '+2.21%'."""
    if val is None or val == "" or val == "TBA":
        return ""
    s = str(val).strip()
    if s.endswith("%"):
        return s if s.startswith(("+", "-")) else f"+{s}"
    try:
        num = float(s)
        return f"+{num:.2f}%" if num > 0 else f"{num:.2f}%"
    except (ValueError, TypeError):
        return f"+{s}%"


def format_subscription_summary(sub: dict | None) -> str:
    """Format subscription into crisp single-line mobile string."""
    if not isinstance(sub, dict) or not sub:
        return ""
    total = str(sub.get("total") or "").strip()
    if not total or total in ("Upcoming", "--", "N/A"):
        return ""
    if re.search(r"\d+\.?\d*", total) and ("x" in total.lower() or "times" in total.lower()):
        parts = [f"<b>Total: {safe_text(total)}</b>"]
        retail = str(sub.get("retail") or "").strip()
        if retail and re.search(r"\d", retail) and retail != "Upcoming":
            parts.append(f"Retail: {safe_text(retail)}")
        qib = str(sub.get("qib") or "").strip()
        if qib and re.search(r"\d", qib) and qib != "Upcoming":
            parts.append(f"QIB: {safe_text(qib)}")
        return " | ".join(parts)
    r_val = sub.get("retail", "")
    q_val = sub.get("qib", "")
    full_text = f"{total} {r_val} {q_val}"
    day_match = re.search(r"Day\s*\d+", full_text, re.IGNORECASE)
    day_info = f" ({safe_text(day_match.group(0))})" if day_match else ""
    return f"Bidding Live{day_info}"


def get_registrar_link_html(reg: dict | str | None, default_url: str = "") -> str:
    """Generate clean HTML anchor for registrar allotment portal."""
    if not reg:
        return ""
    if isinstance(reg, dict):
        raw_name = safe_text(reg.get("name"), default="")
        url = reg.get("url") or default_url
    else:
        raw_name = safe_text(str(reg), default="")
        url = default_url

    if not raw_name or raw_name == "TBA":
        return ""

    if not url:
        lower_name = raw_name.lower()
        for key, p_url in REGISTRAR_PORTALS.items():
            if key in lower_name:
                url = p_url
                break
        if not url:
            url = REGISTRAR_PORTALS["bse"]

    display_name = clean_registrar_name(raw_name)
    return f'<a href="{html.escape(url, quote=True)}">{display_name}</a>'


def format_test_verification_post() -> str:
    """Template for live bot test and system verification."""
    now_str = datetime.now(IST).strftime("%d-%b-%Y %H:%M IST")
    return (
        f"🧪 <b>MAINBOARD IPO TRACKER — SYSTEM TEST &amp; VERIFICATION</b>\n"
        f"━━━━━━━━━━━━━━━━━━━━━━━━━━━━\n"
        f"🏢 <b>BOT STATUS: CONNECTED &amp; OPERATIONAL</b>\n"
        f"🏷️ <i>Target Channel: {CHANNEL_HANDLE}</i>\n"
        f"📅 <i>Timestamp: {now_str}</i>\n\n"
        f"📡 <b>LIVE DATA SOURCES CONFIGURED:</b>\n"
        f"• <b>NSE Live Issue API:</b> Current &amp; upcoming Mainboard equities\n"
        f"• <b>BSE Live Master API:</b> Official BSE equity IPO master\n"
        f"• <b>IPO Central Live GMP:</b> Live GMP, Kostak &amp; Sub2Sauda rates\n"
        f"• <b>Chittorgarh Dashboard:</b> Active bidding &amp; upcoming issues\n\n"
        f"🛡️ <b>STRICT INTEGRITY FILTERS ENFORCED:</b>\n"
        f"• ✅ <b>Mainboard Only:</b> Only NSE &amp; BSE mainboard tracked\n"
        f"• 🚫 <b>SME Blocked:</b> BSE SME &amp; NSE Emerge automatically filtered\n"
        f"• 🚫 <b>Historical Purged:</b> Zero already-listed IPOs posted\n\n"
        f"📊 <b>COMPLETE DRHP DETAILS INCLUDED IN EVERY ALERT:</b>\n"
        f"• Full 6-step timetable (Open, Close, Allotment, Refund, Demat, Listing)\n"
        f"• Ticket sizes: Retail (1 Lot), Retail Max, sNII (14 Lots), bNII (68 Lots)\n"
        f"• Fresh Issue vs Offer for Sale (OFS) capital breakdown\n"
        f"• Verified Live GMP, Expected Listing Price, Kostak &amp; Sub2Sauda\n"
        f"• SEBI DRHP Quota (QIB 50-75%, NII 15%, Retail 35%)\n"
        f"• Restated Financials (Revenue, PAT, Net Worth, Borrowings)\n"
        f"• Valuation KPIs (P/E Ratio, RoNW / ROE %, Post-Issue Market Cap, EPS)\n"
        f"• Objects of the Issue (DRHP Use of Net Proceeds)\n"
        f"• Promoters &amp; Pre/Post Shareholding percentages\n"
        f"• Registrar Allotment Portal link &amp; Lead Managers (BRLMs)\n"
        f"• Official SEBI DRHP / RHP PDF download link\n\n"
        f"━━━━━━━━━━━━━━━━━━━━━━━━━━━━\n"
        f"📢 <b>Channel:</b> {CHANNEL_HANDLE}\n"
        f"🤖 <i>Automated IPO dispatch pipeline is ready and monitoring 24x7!</i>"
    )


# ============================================================
# EVENT FORMATTERS (INSTITUTIONAL GRADE)
# ============================================================

def format_new_ipo_alert(ipo: dict) -> str:
    """Comprehensive DRHP overview card containing all essential investor metrics."""
    comp_name = safe_text(ipo.get("company_name"))
    sym = safe_text(ipo.get("symbol"), default="")
    sym_tag = f" ({sym})" if sym and sym != "TBA" else ""

    sector = safe_text(ipo.get("sector"), default="Mainboard Equity")

    open_d = format_short_date(ipo.get("open_date"))
    close_d = format_short_date(ipo.get("close_date"))
    allot_d = format_short_date(ipo.get("allotment_date"))
    refund_d = safe_text(ipo.get("refund_date"), default="Next Business Day")
    demat_d = format_short_date(
        ipo.get("demat_credit_date")
        or ipo.get("demat_date")
        or derive_demat_date(ipo.get("allotment_date"), ipo.get("listing_date"), ipo.get("close_date"))
    )
    list_d = format_short_date(ipo.get("listing_date"))

    price_band = safe_text(ipo.get("price_band"))
    if not price_band.startswith("₹") and price_band != "TBA":
        price_band = f"₹{price_band}"

    face_val = safe_text(ipo.get("face_value"), default="10")
    lot_size = safe_text(ipo.get("lot_size"))

    # Lot & Investment Calculations (Dynamic SEBI Allocation Limits)
    min_inv = ipo.get("min_investment")
    lot_int = None
    try:
        lot_int = int(str(ipo.get("lot_size", "")).strip())
    except (ValueError, TypeError):
        pass

    cut_off_num = None
    try:
        price_src = str(ipo.get("cut_off_price") or ipo.get("price_band") or "")
        p_nums = re.findall(r"\d+(?:\.\d+)?", price_src.replace(",", ""))
        if p_nums:
            cut_off_num = float(p_nums[-1])
    except (ValueError, TypeError):
        pass

    min_inv_str = f"₹{format_inr(min_inv)}" if min_inv else ("₹" + format_inr(lot_int * cut_off_num) if (lot_int and cut_off_num) else "TBA")

    snii_str = "TBA (> ₹2 Lakhs)"
    bnii_str = "TBA (> ₹10 Lakhs)"
    retail_max_str = "TBA (Max ₹2 Lakhs)"

    ret_max_lots, snii_lots, bnii_lots = 13, 14, 68
    ret_max_amt, snii_amt, bnii_amt = 0, 0, 0

    if lot_int and cut_off_num and lot_int > 0 and cut_off_num > 0:
        lot_val = lot_int * cut_off_num
        ret_max_lots = max(1, int(200_000 // lot_val))
        snii_lots = ret_max_lots + 1
        bnii_lots = max(snii_lots + 1, int(1_000_000 // lot_val) + 1)

        ret_max_amt = ret_max_lots * lot_val
        snii_amt = snii_lots * lot_val
        bnii_amt = bnii_lots * lot_val

        retail_max_str = f"₹{format_inr(ret_max_amt)} ({ret_max_lots * lot_int} Sh)"
        snii_str = f"₹{format_inr(snii_amt)} ({snii_lots * lot_int} Sh)"
        bnii_str = f"₹{format_inr(bnii_amt)} ({bnii_lots * lot_int} Sh)"

    # Issue Size Breakdown
    issue_size = format_issue_size(ipo.get("issue_size_cr"))

    fresh_issue = safe_text(ipo.get("fresh_issue_cr"), default="")
    ofs = safe_text(ipo.get("ofs_cr"), default="")

    # Verified GMP & Kostak / Sub2Sauda
    gmp = ipo.get("gmp")
    gmp_pct_str = format_gmp_percent(ipo.get("gmp_percent"))
    if gmp and str(gmp).strip() not in ("--", "0", ""):
        gmp_text = f"<b>{safe_text(gmp)}</b> ({gmp_pct_str})" if gmp_pct_str else f"<b>{safe_text(gmp)}</b>"
    else:
        gmp_text = "Trading yet to start"

    est_list = safe_text(ipo.get("est_listing_price"), default="")
    est_list_line = f"\n• <b>Est. Listing Price:</b> {est_list}" if est_list and est_list != "TBA" else ""

    kostak = safe_text(ipo.get("kostak"), default="")
    sub2 = safe_text(ipo.get("sub2sauda"), default="")
    rate_parts = []
    if kostak and kostak != "TBA":
        rate_parts.append(f"<b>Kostak:</b> <code>{kostak}</code>")
    if sub2 and sub2 != "TBA":
        rate_parts.append(f"<b>Sub2Sauda:</b> <code>{sub2}</code>")
    rate_line = ("\n• " + " | ".join(rate_parts)) if rate_parts else ""

    # DRHP Quota Allocation
    res = ipo.get("reservation", {})
    qib_q = safe_text(res.get("qib_pct"), default="50%")
    nii_q = safe_text(res.get("nii_pct"), default="15%")
    ret_q = safe_text(res.get("retail_pct"), default="35%")

    # Restated Consolidated Financials
    fin = ipo.get("financials", {})
    kpis = ipo.get("kpis", {})
    fin_lines = []
    if fin.get("revenue"):
        fin_lines.append(f"• <b>Revenue from Operations:</b> ₹{safe_text(fin['revenue'])} Cr")
    if fin.get("pat"):
        fin_lines.append(f"• <b>Profit After Tax (PAT):</b> ₹{safe_text(fin['pat'])} Cr")
    if fin.get("net_worth"):
        fin_lines.append(f"• <b>Total Net Worth:</b> ₹{safe_text(fin['net_worth'])} Cr")
    if fin.get("debt"):
        fin_lines.append(f"• <b>Total Borrowings / Debt:</b> ₹{safe_text(fin['debt'])} Cr")

    fin_section = ""
    if fin_lines:
        fin_section = "\n\n📈 <b>RESTATED CONSOLIDATED FINANCIALS (DRHP)</b>\n" + "\n".join(fin_lines)

    # Valuation & Key Performance Indicators (KPIs)
    kpi_lines = []
    if kpis.get("pe_ratio"):
        kpi_lines.append(f"• <b>P/E Ratio (Upper Band):</b> {safe_text(kpis['pe_ratio'])}x")
    if kpis.get("ronw"):
        kpi_lines.append(f"• <b>RoNW / ROE:</b> {safe_text(kpis['ronw'])}")
    if kpis.get("market_cap"):
        mcap_val = safe_text(kpis['market_cap'])
        kpi_lines.append(f"• <b>Post-Issue Market Cap:</b> ₹{mcap_val} Cr")
    if kpis.get("eps"):
        kpi_lines.append(f"• <b>EPS (Pre-Issue):</b> ₹{safe_text(kpis['eps'])}")
    if kpis.get("debt_to_equity"):
        kpi_lines.append(f"• <b>Debt-to-Equity:</b> {safe_text(kpis['debt_to_equity'])}")

    kpi_section = ""
    if kpi_lines:
        kpi_section = "\n\n⚙️ <b>VALUATION &amp; KEY PERFORMANCE INDICATORS</b>\n" + "\n".join(kpi_lines)

    # Objects of the Issue (Collapsible)
    objects = ipo.get("drhp_objects", []) or ipo.get("objects_of_issue", [])
    obj_section = ""
    if objects:
        bullets = [f"• {safe_text(o)}" for o in objects[:4]]
        obj_content = "\n".join(bullets)
        obj_section = f"\n\n<blockquote expandable>🎯 <b>OBJECTS OF THE ISSUE</b>\n{obj_content}</blockquote>"

    # Promoters & Shareholding
    promo = ipo.get("promoter_holding", {})
    promo_lines = []
    if promo.get("promoters"):
        promo_lines.append(f"• <b>Promoters:</b> {safe_text(promo.get('promoters'))}")
    if promo.get("pre_issue") or promo.get("post_issue"):
        promo_lines.append(f"• <b>Promoter Holding:</b> Pre: {safe_text(promo.get('pre_issue'))} ➔ Post: {safe_text(promo.get('post_issue'))}")

    promo_section = ""
    if promo_lines:
        promo_section = "\n\n👥 <b>PROMOTERS &amp; SHAREHOLDING</b>\n" + "\n".join(promo_lines)

    # Lead Managers & Registrar
    lms = ipo.get("lead_managers", [])
    lm_line = f"\n• <b>Lead Managers:</b> {safe_text(', '.join(lms[:4]))}" if lms else ""

    reg = ipo.get("registrar", {})
    reg_name = safe_text(reg.get("name") if isinstance(reg, dict) else reg, default="")
    reg_url = (reg.get("url") if isinstance(reg, dict) else "") or REGISTRAR_PORTALS.get(clean_registrar_name(reg_name).lower(), "")

    reg_section = ""
    if reg_name and reg_name != "TBA":
        allot_url = reg_url or "https://www.bseindia.com/investors/appli_check.aspx"
        reg_section = (
            f"\n\n🏛️ <b>INTERMEDIARIES &amp; REGISTRAR</b>\n"
            f"• <b>Registrar:</b> {reg_name}\n"
            f"  👉 <a href=\"{html.escape(allot_url, quote=True)}\"><b>1-Click Allotment Status Link ({reg_name})</b></a>"
            f"{lm_line}"
        )
    elif lm_line:
        reg_section = f"\n\n🏛️ <b>INTERMEDIARIES</b>{lm_line}"

    about = safe_text(ipo.get("about"), default="")
    if len(about) > 350:
        about = about[:347].rstrip() + "..."
    about_section = f"\n\n<blockquote expandable>ℹ️ <b>Business Overview:</b>\n{about}</blockquote>" if about and about != "TBA" else ""

    drhp_link = ipo.get("drhp_url")
    drhp_line = f'\n\n📄 <b>Official Prospectus:</b> <a href="{html.escape(drhp_link, quote=True)}">Download Official SEBI DRHP / RHP PDF</a>' if drhp_link else ""

    telegraph_raw = ipo.get("telegraph_url")
    telegraph_url = telegraph_raw.replace("https://telegra.ph/", "https://graph.org/") if telegraph_raw else ""
    telegraph_banner = f"📖 <b>Full In-Depth Analysis:</b> <a href=\"{html.escape(telegraph_url, quote=True)}\"><b>⚡ Read DRHP Review (Instant View)</b></a>\n\n" if telegraph_url else ""

    if fresh_issue and ofs:
        size_summary_compact = f"Fresh: ₹{fresh_issue} Cr | OFS: ₹{ofs} Cr"
    elif fresh_issue:
        size_summary_compact = f"100% Fresh Issue (₹{fresh_issue} Cr)"
    elif ofs:
        size_summary_compact = f"100% OFS (₹{ofs} Cr)"
    else:
        size_summary_compact = "Book Built"

    snapshot_box = (
        f"⚡ <b>2-SECOND EXECUTIVE SNAPSHOT</b>\n"
        f"• <b>Price Band:</b> <code>{price_band}</code> (FV: ₹{face_val})\n"
        f"• <b>Minimum Lot:</b> <code>{lot_size} Shares</code> ({min_inv_str})\n"
        f"• <b>Issue Size:</b> <code>{issue_size}</code> ({size_summary_compact})\n"
        f"• <b>Bidding Window:</b> <code>{open_d} – {close_d}</code>\n"
        f"• <b>Listing Day:</b> <code>{list_d}</code> (NSE/BSE)\n\n"
    )

    timetable_box = (
        f"📅 <b>COMPLETE ISSUE TIMETABLE</b>\n"
        f"<code>• Bidding Opens : {open_d}\n"
        f"• Bidding Closes: {close_d} (5 PM)\n"
        f"• Basis of Allot: {allot_d}\n"
        f"• Refunds Start : {refund_d}\n"
        f"• Demat Credit  : {demat_d}\n"
        f"• Listing Debut : {list_d} (NSE/BSE)</code>\n\n"
    )

    retail_min_line = f"• Ret Min (1 Lot) : {str(lot_size):>3} Sh · {min_inv_str}"
    if lot_int and cut_off_num:
        retail_max_line = f"• Ret Max ({ret_max_lots:>2} Lot): {ret_max_lots * lot_int:>3} Sh · ₹{format_inr(ret_max_amt)}"
        snii_line = f"• sNII Min({snii_lots:>2} Lot): {snii_lots * lot_int:>3} Sh · ₹{format_inr(snii_amt)}"
        bnii_line = f"• bNII Min({bnii_lots:>2} Lot): {bnii_lots * lot_int:>3} Sh · ₹{format_inr(bnii_amt)}"
    else:
        retail_max_line = f"• Ret Max: {retail_max_str}"
        snii_line = f"• sNII Min: {snii_str}"
        bnii_line = f"• bNII Min: {bnii_str}"

    tiers_box = (
        f"💰 <b>BIDDING TIERS &amp; APPLICATION SIZES</b>\n"
        f"<code>{retail_min_line}\n"
        f"{retail_max_line}\n"
        f"{snii_line}\n"
        f"{bnii_line}</code>\n\n"
    )

    if fresh_issue or ofs:
        fresh_txt = f"₹{fresh_issue} Cr" if fresh_issue and not fresh_issue.startswith("₹") else (fresh_issue or "TBA")
        ofs_txt = f"₹{ofs} Cr" if ofs and not ofs.startswith("₹") else (ofs or "TBA")
        structure_box = (
            f"📊 <b>ISSUE STRUCTURE &amp; CAPITAL REALITY</b>\n"
            f"<code>• Total Issue Size : {issue_size}\n"
            f"  ├ Fresh Issue    : {fresh_txt} (Growth)\n"
            f"  └ Offer for Sale : {ofs_txt} (Exit)</code>\n\n"
        )
    else:
        structure_box = (
            f"📊 <b>ISSUE STRUCTURE &amp; CAPITAL REALITY</b>\n"
            f"<code>• Total Issue Size : {issue_size} (Mainboard EQ)</code>\n\n"
        )

    quota_box = (
        f"📊 <b>SEBI DRHP ISSUE ALLOCATION</b>\n"
        f"<code>• QIB Quota   : {qib_q} (Anchor: max 60%)\n"
        f"• NII / HNI   : {nii_q} (bNII 10% | sNII 5%)\n"
        f"• Retail (RII): {ret_q} Reserved for Retail</code>"
    )

    post = (
        f"📢 <b>NEW MAINBOARD IPO ALERT · DRHP OVERVIEW</b>\n"
        f"━━━━━━━━━━━━━━━━━━━━━━\n"
        f"🏢 <b>{comp_name}</b>{sym_tag}\n"
        f"🏭 <b>Sector:</b> {sector} · <i>Mainboard Issue (NSE &amp; BSE)</i>\n\n"
        f"{snapshot_box}"
        f"{telegraph_banner}"
        f"{timetable_box}"
        f"{tiers_box}"
        f"{structure_box}"
        f"🔥 <b>GREY MARKET PREMIUM (GMP)</b>\n"
        f"• <b>Current GMP:</b> {gmp_text}{est_list_line}{rate_line}\n\n"
        f"{quota_box}"
        f"{fin_section}"
        f"{kpi_section}"
        f"{obj_section}"
        f"{promo_section}"
        f"{reg_section}"
        f"{about_section}"
        f"{drhp_line}\n"
        f"━━━━━━━━━━━━━━━━━━━━━━\n"
        f"📡 <b>Official Channel:</b> {CHANNEL_HANDLE}\n"
        f"{DISCLAIMER}"
    )

    # Safety Guard: Telegram 4,096-character limit
    if len(post) > 3900 and about_section:
        about_short = about[:180].rstrip() + "..."
        about_section_short = f"\n\n<blockquote expandable>ℹ️ <b>Business Overview:</b>\n{about_short}</blockquote>"
        post = post.replace(about_section, about_section_short)

    if len(post) > 4050:
        post = post[:4000] + f"\n...\n━━━━━━━━━━━━━━━━━━━━━━\n📡 <b>Official Channel:</b> {CHANNEL_HANDLE}\n{DISCLAIMER}"

    return post


def format_opens_today_alert(ipo: dict) -> str:
    """Curated mobile-optimized template for Opening Day bidding alert."""
    comp_name = safe_text(ipo.get("company_name"))
    sym = safe_text(ipo.get("symbol"), default="")
    sym_tag = f" ({sym})" if sym and sym != "TBA" else ""

    open_d = ipo.get("open_date")
    close_d = ipo.get("close_date")
    bidding_d = format_date_range_display(open_d, close_d)
    close_d_str = format_short_date(close_d)
    allot_d = format_short_date(ipo.get("allotment_date"))
    demat_d = format_short_date(
        ipo.get("demat_credit_date")
        or ipo.get("demat_date")
        or derive_demat_date(ipo.get("allotment_date"), ipo.get("listing_date"), ipo.get("close_date"))
    )
    list_d = format_short_date(ipo.get("listing_date"))

    price_band = safe_text(ipo.get("price_band"))
    if not price_band.startswith("₹") and price_band != "TBA":
        price_band = f"₹{price_band}"

    lot_size = safe_text(ipo.get("lot_size"))
    min_inv = ipo.get("min_investment")
    min_inv_str = f"₹{format_currency(min_inv)}" if min_inv else "TBA"

    issue_size = format_issue_size(ipo.get("issue_size_cr"))

    gmp = safe_text(ipo.get("gmp"))
    gmp_pct_str = format_gmp_percent(ipo.get("gmp_percent"))
    if gmp and str(gmp).strip() not in ("--", "0", "TBA", ""):
        gmp_badge = " 🟢" if gmp_pct_str and not gmp_pct_str.startswith("-") else (" 🔻" if gmp_pct_str.startswith("-") else "")
        gmp_text = f"<code>{gmp}</code> (<code>{gmp_pct_str}</code>){gmp_badge}" if gmp_pct_str else f"<code>{gmp}</code>{gmp_badge}"
    else:
        gmp_text = "<code>Trading yet to start</code>"

    est_list = safe_text(ipo.get("est_listing_price"), default="TBA")
    kostak = safe_text(ipo.get("kostak"), default="")
    sub2 = safe_text(ipo.get("sub2sauda"), default="")
    rate_parts = []
    if kostak and kostak != "TBA":
        rate_parts.append(f"<b>Kostak:</b> <code>{kostak}</code>")
    if sub2 and sub2 != "TBA":
        rate_parts.append(f"<b>Sub2Sauda:</b> <code>{sub2}</code>")
    rate_line = ("\n• " + " | ".join(rate_parts)) if rate_parts else ""

    res = ipo.get("reservation", {})
    retail_q = safe_text(res.get("retail_pct"), default="35%")

    reg_html = get_registrar_link_html(ipo.get("registrar"))

    telegraph_raw = ipo.get("telegraph_url")
    telegraph_url = telegraph_raw.replace("https://telegra.ph/", "https://graph.org/") if telegraph_raw else ""
    telegraph_banner = f"📖 <b>Full In-Depth Analysis:</b> <a href=\"{html.escape(telegraph_url, quote=True)}\"><b>⚡ Read DRHP Review (Instant View)</b></a>\n\n" if telegraph_url else ""

    snapshot_box = (
        f"⚡ <b>2-SECOND EXECUTIVE SNAPSHOT</b>\n"
        f"• <b>Price Band:</b> <code>{price_band}</code>\n"
        f"• <b>Minimum Lot:</b> <code>{lot_size} Shares</code> ({min_inv_str})\n"
        f"• <b>Issue Size:</b> <code>{issue_size}</code>\n"
        f"• <b>Retail Quota:</b> <code>{retail_q} Reserved</code>\n"
        f"• <b>Bidding Ends:</b> <code>{close_d_str} (05:00 PM IST)</code>\n\n"
    )

    timeline_box = (
        f"📅 <b>CONFIRMED TIMELINE &amp; DATES</b>\n"
        f"• <b>Bidding Window:</b> <code>{bidding_d}</code>\n"
        f"• <b>Basis of Allotment:</b> <code>{allot_d}</code>\n"
        f"• <b>Demat Credit:</b> <code>{demat_d}</code>\n"
        f"• <b>Exchange Debut:</b> <code>{list_d}</code> (NSE/BSE)\n\n"
    )

    reg_section = f"🏛️ <b>OFFICIAL REGISTRAR PORTAL</b>\n👉 {reg_html}\n\n" if reg_html else ""

    return (
        f"🟢 <b>IPO OPENS TODAY: BIDDING IS LIVE</b>\n"
        f"━━━━━━━━━━━━━━━━━━━━━━\n"
        f"🏢 <b>{comp_name}</b>{sym_tag}\n"
        f"🏷️ <i>Mainboard IPO · NSE &amp; BSE Live Order Book</i>\n\n"
        f"{snapshot_box}"
        f"{telegraph_banner}"
        f"{timeline_box}"
        f"🔥 <b>LATEST GREY MARKET PREMIUM (GMP)</b>\n"
        f"• <b>Current GMP:</b> {gmp_text}\n"
        f"• <b>Expected Listing:</b> <code>{est_list}</code>{rate_line}\n\n"
        f"{reg_section}"
        f"💡 <i>Pro Tip: Bidding at Cut-Off Price maximizes SEBI randomized draw-of-lots allocation probability.</i>\n\n"
        f"━━━━━━━━━━━━━━━━━━━━━━\n"
        f"📡 <b>Real-time Bidding Telemetry:</b> {CHANNEL_HANDLE}\n"
        f"{DISCLAIMER}"
    )


def format_closing_today_alert(ipo: dict) -> str:
    """Curated mobile-optimized template for Final Day bidding alert."""
    comp_name = safe_text(ipo.get("company_name"))
    sym = safe_text(ipo.get("symbol"), default="")
    sym_tag = f" ({sym})" if sym and sym != "TBA" else ""

    cut_off = ipo.get("cut_off_price") or ipo.get("price_band")
    cut_off_str = f"₹{safe_text(cut_off)}" if cut_off and not str(cut_off).startswith("₹") else safe_text(cut_off)

    lot_size = safe_text(ipo.get("lot_size"))
    min_inv = ipo.get("min_investment")
    min_inv_str = f"₹{format_currency(min_inv)}" if min_inv else "TBA"

    issue_size = format_issue_size(ipo.get("issue_size_cr"))
    fresh_issue = str(ipo.get("fresh_issue_cr") or "").strip()
    ofs = str(ipo.get("ofs_cr") or "").strip()
    struct_badge = ""
    if fresh_issue or ofs:
        try:
            f_num = float(re.sub(r"[^\d.]", "", fresh_issue) or "0")
            o_num = float(re.sub(r"[^\d.]", "", ofs) or "0")
            tot = f_num + o_num
            if tot > 0:
                if f_num == 0 and o_num > 0:
                    struct_badge = " · 100% OFS ⚠️"
                elif o_num == 0 and f_num > 0:
                    struct_badge = " · 100% Fresh 🟢"
                elif f_num > 0 and o_num > 0:
                    f_pct = int(round((f_num / tot) * 100))
                    struct_badge = f" · {f_pct}% Fresh 🟢"
        except Exception:
            pass

    sub = ipo.get("subscription", {})
    qib = str(sub.get("qib") or "").strip()
    nii = str(sub.get("nii") or "").strip()
    retail = str(sub.get("retail") or "").strip()
    total = str(sub.get("total") or "").strip()

    q_badge = ""
    if qib:
        m_q = re.search(r"(\d+(?:\.\d+)?)", qib)
        if m_q:
            q_val = float(m_q.group(1))
            if q_val >= 10.0:
                q_badge = " 🔥"
            elif q_val < 1.0:
                q_badge = " ⚠️"

    ret_odds = ""
    if retail:
        m_r = re.search(r"(\d+(?:\.\d+)?)", retail)
        if m_r:
            r_val = float(m_r.group(1))
            if r_val > 1.0:
                odds_pct = (1.0 / r_val) * 100
                ret_odds = f" (~{odds_pct:.1f}% Odds)"
            elif r_val > 0.0:
                ret_odds = " (~100% Odds)"

    if total and ("x" in total.lower() or "times" in total.lower()):
        sub_box_lines = [
            f"• <b>Total Bids:</b> <code>{safe_text(total)}</code>",
            f"• <b>QIB (Inst):</b> <code>{safe_text(qib or 'N/A')}</code>{q_badge}",
            f"• <b>NII (HNI):</b> <code>{safe_text(nii or 'N/A')}</code>",
            f"• <b>Retail RII:</b> <code>{safe_text(retail or 'N/A')}</code>{ret_odds}",
        ]
        sub_section = (
            f"📊 <b>FINAL DAY SUBSCRIPTION TELEMETRY</b>\n"
            + "\n".join(sub_box_lines) + "\n\n"
        )
    else:
        sub_section = (
            f"📊 <b>LIVE NSE/BSE SUBSCRIPTION DEMAND</b>\n"
            f"• <b>Status:</b> <code>Bidding updates in progress...</code>\n\n"
        )

    gmp = safe_text(ipo.get("gmp"))
    gmp_pct_str = format_gmp_percent(ipo.get("gmp_percent"))
    if gmp and str(gmp).strip() not in ("--", "0", "TBA", ""):
        gmp_badge = " 🟢" if gmp_pct_str and not gmp_pct_str.startswith("-") else (" 🔻" if gmp_pct_str.startswith("-") else "")
        gmp_text = f"<code>{gmp}</code> (<code>{gmp_pct_str}</code>){gmp_badge}" if gmp_pct_str else f"<code>{gmp}</code>{gmp_badge}"
    else:
        gmp_text = "<code>Trading yet to start</code>"

    est_list = safe_text(ipo.get("est_listing_price"), default="TBA")
    allot_d = format_short_date(ipo.get("allotment_date"))
    demat_d = format_short_date(
        ipo.get("demat_credit_date")
        or ipo.get("demat_date")
        or derive_demat_date(ipo.get("allotment_date"), ipo.get("listing_date"), ipo.get("close_date"))
    )
    list_d = format_short_date(ipo.get("listing_date"))

    reg_html = get_registrar_link_html(ipo.get("registrar"))
    reg_section = f"🏛️ <b>OFFICIAL REGISTRAR PORTAL</b>\n👉 {reg_html}\n" if reg_html else ""

    snapshot_box = (
        f"⚡ <b>2-SECOND CLOSING SNAPSHOT</b>\n"
        f"• <b>Bidding Closes:</b> <code>Today by 05:00 PM IST</code>\n"
        f"• <b>UPI Mandate:</b> <code>Approve by 05:00 PM IST</code>\n"
        f"• <b>Cut-off Price:</b> <code>{cut_off_str}</code>\n"
        f"• <b>Minimum Lot:</b> <code>{lot_size} Shares</code> ({min_inv_str})\n"
        f"• <b>Total Issue:</b> <code>{issue_size}</code>{struct_badge}\n\n"
    )

    timeline_box = (
        f"📅 <b>NEXT ALLOTMENT MILESTONES</b>\n"
        f"• <b>Basis of Allotment:</b> <code>{allot_d}</code>\n"
        f"• <b>Demat Credit:</b> <code>{demat_d}</code>\n"
        f"• <b>Exchange Debut:</b> <code>{list_d}</code> (NSE/BSE)\n\n"
    )

    return (
        f"🔴 <b>IPO CLOSING TODAY: FINAL BIDDING CALL</b>\n"
        f"━━━━━━━━━━━━━━━━━━━━━━\n"
        f"🏢 <b>{comp_name}</b>{sym_tag}\n"
        f"🏷️ <i>Mainboard IPO · Final Bidding Day!</i>\n\n"
        f"{snapshot_box}"
        f"{sub_section}"
        f"🔥 <b>LATEST GREY MARKET PREMIUM (GMP)</b>\n"
        f"• <b>Current GMP:</b> {gmp_text}\n"
        f"• <b>Expected Listing:</b> {est_list}\n\n"
        f"{timeline_box}"
        f"{reg_section}"
        f"━━━━━━━━━━━━━━━━━━━━━━\n"
        f"📡 <b>Instant Allotment Alerts:</b> {CHANNEL_HANDLE}\n"
        f"{DISCLAIMER}"
    )


def format_allotment_out_alert(ipo: dict) -> str:
    """Curated mobile-optimized template for Allotment Out alert with direct 1-click links."""
    comp_name = safe_text(ipo.get("company_name"))
    sym = safe_text(ipo.get("symbol"), default="")
    sym_tag = f" ({sym})" if sym and sym != "TBA" else ""

    issue_size = format_issue_size(ipo.get("issue_size_cr"))
    issue_price = safe_text(ipo.get("cut_off_price") or ipo.get("price_band"))
    if not issue_price.startswith("₹") and issue_price != "TBA":
        issue_price = f"₹{issue_price}"

    gmp = safe_text(ipo.get("gmp"))
    gmp_pct_str = format_gmp_percent(ipo.get("gmp_percent"))
    if gmp and str(gmp).strip() not in ("--", "0", "TBA", ""):
        gmp_badge = " 🟢" if gmp_pct_str and not gmp_pct_str.startswith("-") else (" 🔻" if gmp_pct_str.startswith("-") else "")
        gmp_text = f"<code>{gmp}</code> (<code>{gmp_pct_str}</code>){gmp_badge}" if gmp_pct_str else f"<code>{gmp}</code>{gmp_badge}"
    else:
        gmp_text = "<code>Trading yet to start</code>"
    est_list = safe_text(ipo.get("est_listing_price"), default="TBA")

    demat_d = format_short_date(
        ipo.get("demat_credit_date")
        or ipo.get("demat_date")
        or derive_demat_date(ipo.get("allotment_date"), ipo.get("listing_date"), ipo.get("close_date"))
    )
    list_d = format_short_date(ipo.get("listing_date"))

    reg = ipo.get("registrar", {})
    reg_name = clean_registrar_name(reg.get("name") if isinstance(reg, dict) else reg) or "Registrar Portal"
    reg_html = get_registrar_link_html(reg)
    reg_block = f"• <b>Official Registrar ({reg_name}):</b>\n  👉 {reg_html}\n\n" if reg_html else ""

    snapshot_box = (
        f"⚡ <b>2-SECOND STATUS SNAPSHOT</b>\n"
        f"• <b>Issue Price:</b> <code>{issue_price}</code>\n"
        f"• <b>Total Issue:</b> <code>{issue_size}</code>\n"
        f"• <b>Demat Credit:</b> <code>{demat_d}</code>\n"
        f"• <b>Listing Debut:</b> <code>{list_d}</code> (NSE/BSE)\n\n"
    )

    return (
        f"🎯 <b>IPO ALLOTMENT OUT: CHECK STATUS NOW</b>\n"
        f"━━━━━━━━━━━━━━━━━━━━━━\n"
        f"🏢 <b>{comp_name}</b>{sym_tag}\n"
        f"🏷️ <i>Mainboard IPO Allotment Finalized</i>\n\n"
        f"{snapshot_box}"
        f"Basis of allotment has been finalized. Investors can verify status using PAN, Application Number, or DP Client ID.\n\n"
        f"🔗 <b>DIRECT 1-CLICK ALLOTMENT VERIFICATION</b>\n"
        f"{reg_block}"
        f"• <b>BSE India Official Portal:</b>\n"
        f"  👉 <a href=\"https://www.bseindia.com/investors/appli_check.aspx\"><b>Check Application on BSE India</b></a>\n\n"
        f"• <b>NSE India Allotment Portal:</b>\n"
        f"  👉 <a href=\"https://www.nseindia.com/products/dynaContent/equities/ipos/ipo_login.jsp\"><b>Verify Bids on NSE India</b></a>\n\n"
        f"💰 <b>PRE-LISTING METRICS</b>\n"
        f"• <b>Current GMP:</b> {gmp_text}\n"
        f"• <b>Est. Listing Price:</b> <code>{est_list}</code>\n\n"
        f"💡 <i>Allotment Status Note: If shares are allotted, debit notification or SMS from bank/CDSL will follow. Unallotted funds will be unblocked automatically via UPI ASBA.</i>\n\n"
        f"━━━━━━━━━━━━━━━━━━━━━━\n"
        f"📡 <b>Stay Tuned for Listing Day Updates:</b> {CHANNEL_HANDLE}\n"
        f"{DISCLAIMER}"
    )


def format_gmp_update_alert(ipo: dict, old_gmp: str = "", surge_text: str = "") -> str:
    """Curated mobile-optimized template for significant GMP movement alert."""
    comp_name = safe_text(ipo.get("company_name"))
    sym = safe_text(ipo.get("symbol"), default="")
    sym_tag = f" ({sym})" if sym and sym != "TBA" else ""

    price_band = safe_text(ipo.get("price_band") or ipo.get("cut_off_price"), default="TBA")
    if not price_band.startswith("₹") and price_band != "TBA":
        price_band = f"₹{price_band}"

    open_d = ipo.get("open_date")
    close_d = ipo.get("close_date")
    bidding_d = format_date_range_display(open_d, close_d)
    list_d = format_short_date(ipo.get("listing_date"))
    demat_d = format_short_date(
        ipo.get("demat_credit_date")
        or ipo.get("demat_date")
        or derive_demat_date(ipo.get("allotment_date"), ipo.get("listing_date"), ipo.get("close_date"))
    )
    issue_size = format_issue_size(ipo.get("issue_size_cr"))

    est_list = safe_text(ipo.get("est_listing_price"), default="TBA")
    gmp = safe_text(ipo.get("gmp"), default="N/A")
    gmp_pct_str = format_gmp_percent(ipo.get("gmp_percent"))

    surge_disp = f" <b>{safe_text(surge_text)}</b>" if surge_text else ""
    gmp_str = f"<b>{gmp}</b> ({gmp_pct_str}){surge_disp}" if gmp_pct_str else f"<b>{gmp}</b>{surge_disp}"

    old_gmp_safe = safe_text(old_gmp, default="")
    old_str = f"• <b>Previous GMP:</b> {old_gmp_safe}\n" if old_gmp_safe else ""
    kostak = safe_text(ipo.get("kostak"), default="")
    kostak_str = f"• <b>Kostak Rate:</b> {kostak}\n" if kostak and kostak != "TBA" else ""

    reg_html = get_registrar_link_html(ipo.get("registrar"))
    reg_line = f"📌 <b>Registrar:</b> {reg_html}\n" if reg_html else ""

    # Live NSE Demand / Bids if available
    sub = ipo.get("subscription", {})
    sub_summary = format_subscription_summary(sub)
    demand_line = f"• <b>NSE Demand:</b> {sub_summary}\n" if sub_summary else ""

    telegraph_raw = ipo.get("telegraph_url")
    telegraph_url = telegraph_raw.replace("https://telegra.ph/", "https://graph.org/") if telegraph_raw else ""
    telegraph_line = f"• <b>Full Review:</b> <a href=\"{html.escape(telegraph_url, quote=True)}\">⚡ Read on Instant View</a>\n" if telegraph_url else ""

    return (
        f"⚡ <b>LIVE GMP MOVEMENT ALERT</b>\n"
        f"━━━━━━━━━━━━━━━━━━━━━━\n"
        f"🏢 <b>{comp_name}</b>{sym_tag}\n"
        f"🏷️ <i>Mainboard IPO · Grey Market Revision</i>\n\n"
        f"💰 <b>IPO Issue Size:</b> {issue_size}\n"
        f"🏷️ <b>Price Band:</b> {price_band}\n"
        f"📅 <b>Bidding:</b> {bidding_d}\n"
        f"🚀 <b>IPO Listing Date:</b> <b>{list_d}</b>\n"
        f"📌 <b>Demat Credit:</b> {demat_d}\n"
        f"{reg_line}\n"
        f"🔥 <b>UPDATED GREY MARKET PREMIUM:</b>\n"
        f"{old_str}"
        f"• <b>Current GMP:</b> {gmp_str}\n"
        f"• <b>Expected Listing Price:</b> {est_list}\n"
        f"{kostak_str}"
        f"{demand_line}"
        f"{telegraph_line}\n"
        f"<i>*GMP is based on unofficial market trades &amp; subject to rapid fluctuations.</i>\n"
        f"━━━━━━━━━━━━━━━━━━━━━━\n"
        f"📡 <b>Real-time IPO Tracking:</b> {CHANNEL_HANDLE}\n"
        f"{DISCLAIMER}"
    )


def format_listing_today_alert(ipo: dict) -> str:
    """Curated mobile-optimized template for Listing Day debut alert."""
    comp_name = safe_text(ipo.get("company_name"))
    sym = safe_text(ipo.get("symbol"), default="")
    sym_tag = f" ({sym})" if sym and sym != "TBA" else ""

    issue_p = safe_text(ipo.get("cut_off_price") or ipo.get("price_band"))
    if not issue_p.startswith("₹") and issue_p != "TBA":
        issue_p = f"₹{issue_p}"

    list_p = safe_text(ipo.get("listing_price"), default="Updating...")
    if list_p != "Updating..." and not list_p.startswith("₹"):
        list_p = f"₹{list_p}"

    gain = safe_text(ipo.get("listing_gain"), default="")
    gain_str = f" ({gain})" if gain else ""

    issue_size = format_issue_size(ipo.get("issue_size_cr"))

    sub = ipo.get("subscription", {})
    total_sub = safe_text(sub.get("total"), default="Over-subscribed")

    reg_html = get_registrar_link_html(ipo.get("registrar"))
    reg_line = f"• <b>Registrar:</b> {reg_html}\n" if reg_html else ""

    snapshot_box = (
        f"⚡ <b>2-SECOND LISTING SNAPSHOT</b>\n"
        f"• <b>Issue Price:</b> <code>{issue_p}</code>\n"
        f"• <b>Listing Price:</b> <code>{list_p}</code>{gain_str}\n"
        f"• <b>Total Issue:</b> <code>{issue_size}</code>\n"
        f"• <b>Overall Bids:</b> <code>{total_sub}</code>\n"
        f"• <b>Exchanges:</b> <code>NSE &amp; BSE Mainboard</code>\n\n"
    )

    return (
        f"🚀 <b>IPO LISTING TODAY: MARKET DEBUT</b>\n"
        f"━━━━━━━━━━━━━━━━━━━━━━\n"
        f"🏢 <b>{comp_name}</b>{sym_tag}\n"
        f"🏷️ <i>Mainboard Listing · Trading Commences at 10:00 AM IST</i>\n\n"
        f"{snapshot_box}"
        f"{reg_line}\n"
        f"💡 <i>Post-Listing Advisory: Allottees can track exchange order book volume and quarterly performance. Consult a SEBI registered advisor for investment decisions.</i>\n\n"
        f"━━━━━━━━━━━━━━━━━━━━━━\n"
        f"📡 <b>Real-time Debut Telemetry:</b> {CHANNEL_HANDLE}\n"
        f"{DISCLAIMER}"
    )


def format_bids_telemetry_lines(sub: dict | None) -> list[str]:
    """Format complete QIB, NII, Retail demand and mathematical allotment odds with high-contrast pills."""
    if not isinstance(sub, dict) or not sub:
        return []
    total = str(sub.get("total") or "").strip()
    if not total or not ("x" in total.lower() or "times" in total.lower()):
        return []

    qib = str(sub.get("qib") or "").strip()
    nii = str(sub.get("nii") or "").strip()
    ret = str(sub.get("retail") or "").strip()

    lines = [f"• <b>Total Bids:</b> <code>{safe_text(total)}</code>"]

    q_badge = ""
    if qib:
        m_q = re.search(r"(\d+(?:\.\d+)?)", qib)
        if m_q:
            q_val = float(m_q.group(1))
            if q_val >= 10.0:
                q_badge = " 🔥"
            elif q_val < 1.0:
                q_badge = " ⚠️"

    ret_odds = ""
    if ret:
        m_r = re.search(r"(\d+(?:\.\d+)?)", ret)
        if m_r:
            r_val = float(m_r.group(1))
            if r_val > 1.0:
                odds_pct = (1.0 / r_val) * 100
                ret_odds = f" (~{odds_pct:.1f}% Odds)"
            elif r_val > 0.0:
                ret_odds = " (~100% Odds)"

    if qib and nii and ret:
        lines.append(f"• <b>QIB (FII):</b> <code>{safe_text(qib)}</code>{q_badge}")
        lines.append(f"• <b>NII (HNI):</b> <code>{safe_text(nii)}</code>")
        lines.append(f"• <b>Retail:</b> <code>{safe_text(ret)}</code>{ret_odds}")
    elif qib or ret:
        if qib:
            lines.append(f"• <b>QIB (FII):</b> <code>{safe_text(qib)}</code>{q_badge}")
        if ret:
            lines.append(f"• <b>Retail:</b> <code>{safe_text(ret)}</code>{ret_odds}")

    return lines


def _format_dashboard_card(ipo: dict) -> str:
    """Format single IPO entry with clean high-contrast pill badges and native card layout."""
    name = safe_text(ipo.get("company_name"))
    price = normalize_price_band(ipo.get("price_band") or ipo.get("cut_off_price"))
    issue_size = format_issue_size(ipo.get("issue_size_cr"))
    bidding_d = format_date_range_display(ipo.get("open_date"), ipo.get("close_date"))
    list_d = format_short_date(ipo.get("listing_date"))

    # Lot & Minimum Investment Calculation
    lot_int = None
    try:
        lot_int = int(str(ipo.get("lot_size", "")).strip())
    except (ValueError, TypeError):
        pass

    cut_off_num = None
    try:
        p_src = str(ipo.get("cut_off_price") or ipo.get("price_band") or "")
        p_nums = re.findall(r"\d+(?:\.\d+)?", p_src.replace(",", ""))
        if p_nums:
            cut_off_num = float(p_nums[-1])
    except (ValueError, TypeError):
        pass

    min_inv = ipo.get("min_investment")
    if not min_inv and lot_int and cut_off_num:
        min_inv = int(round(lot_int * cut_off_num))

    if lot_int and min_inv:
        lot_str = f"<code>{lot_int} Sh</code> (Min <code>₹{format_inr(min_inv)}</code>)"
    elif lot_int:
        lot_str = f"<code>{lot_int} Shares</code>"
    elif min_inv:
        lot_str = f"<code>₹{format_inr(min_inv)}</code>"
    else:
        lot_str = "<code>TBA</code>"

    # Capital Reality / Structure Badge
    fresh_issue = str(ipo.get("fresh_issue_cr") or "").strip()
    ofs = str(ipo.get("ofs_cr") or "").strip()
    struct_badge = ""
    if fresh_issue or ofs:
        try:
            f_num = float(re.sub(r"[^\d.]", "", fresh_issue) or "0")
            o_num = float(re.sub(r"[^\d.]", "", ofs) or "0")
            tot = f_num + o_num
            if tot > 0:
                if f_num == 0 and o_num > 0:
                    struct_badge = " · 100% OFS ⚠️"
                elif o_num == 0 and f_num > 0:
                    struct_badge = " · 100% Fresh 🟢"
                elif f_num > 0 and o_num > 0:
                    f_pct = int(round((f_num / tot) * 100))
                    struct_badge = f" · {f_pct}% Fresh 🟢"
        except Exception:
            pass

    gmp = str(ipo.get("gmp") or "").strip()
    gmp_pct = format_gmp_percent(ipo.get("gmp_percent"))
    if gmp and gmp not in ("--", "0", "TBA", "N/A"):
        gmp_badge = " 🟢" if gmp_pct and not gmp_pct.startswith("-") else (" 🔻" if gmp_pct.startswith("-") else "")
        gmp_str = f"<code>{safe_text(gmp)}</code> (<code>{gmp_pct}</code>){gmp_badge}" if gmp_pct else f"<code>{safe_text(gmp)}</code>{gmp_badge}"
    else:
        gmp_str = "<code>Trading yet to start</code>"

    kostak = safe_text(ipo.get("kostak"), default="")
    if kostak and kostak != "TBA":
        gmp_str += f" | Kostak: <code>{kostak}</code>"

    card_lines = [
        f"• <b>Price Band:</b> <code>{price}</code>",
        f"• <b>Retail Lot:</b> {lot_str}",
        f"• <b>Issue Size:</b> <code>{issue_size}</code>{struct_badge}",
        f"• <b>Bidding:</b> <code>{bidding_d}</code>",
    ]
    if list_d != "TBA":
        card_lines.append(f"• <b>Listing:</b> <code>{list_d}</code>")

    sub_lines = format_bids_telemetry_lines(ipo.get("subscription"))
    if sub_lines:
        card_lines.extend(sub_lines)

    card_lines.append(f"• <b>Live GMP:</b> {gmp_str}")

    card_content = "\n".join(card_lines)

    links = []
    reg_html = get_registrar_link_html(ipo.get("registrar"))
    if reg_html:
        links.append(f"Registrar: {reg_html}")
    tg_raw = ipo.get("telegraph_url")
    if tg_raw:
        tg_url = tg_raw.replace("https://telegra.ph/", "https://graph.org/")
        links.append(f'<a href="{html.escape(tg_url, quote=True)}"><b>⚡ Instant View</b></a>')

    links_line = ("\n• " + " · ".join(links)) if links else ""

    return f"🔹 <b>{name}</b>\n{card_content}{links_line}"


def format_gmp_dashboard(ipos: list[dict], as_of_date: str | None = None) -> str:
    """Curated mobile-optimized template for Daily/Weekly Mainboard IPO GMP Dashboard."""
    date_str = as_of_date or datetime.now(IST).strftime("%d %b %Y")
    today_str = datetime.now(IST).strftime("%Y-%m-%d")
    if as_of_date:
        for fmt in ("%d-%b-%Y", "%d %b %Y", "%Y-%m-%d"):
            try:
                today_str = datetime.strptime(as_of_date, fmt).strftime("%Y-%m-%d")
                break
            except Exception:
                pass

    open_now, upcoming = [], []
    for ipo in ipos:
        # Strictly exclude already listed issues
        if ipo.get("is_already_listed"):
            continue
        open_d = str(ipo.get("open_date") or "")
        close_d = str(ipo.get("close_date") or "")
        # Strictly exclude issues closed in the past
        if re.match(r"^\d{4}-\d{2}-\d{2}$", close_d) and close_d < today_str:
            continue
        if re.match(r"^\d{4}-\d{2}-\d{2}$", open_d) and re.match(r"^\d{4}-\d{2}-\d{2}$", close_d) and open_d <= today_str <= close_d:
            open_now.append(ipo)
        else:
            upcoming.append(ipo)

    # Sort upcoming by earliest open_date first
    upcoming.sort(key=lambda x: str(x.get("open_date") or "9999-12-31"))

    sections = []
    if open_now:
        sections.append(f"🟢 <b>LIVE NOW ({len(open_now)})</b>\n\n" + "\n\n".join(_format_dashboard_card(i) for i in open_now))
    if upcoming:
        sections.append(f"📅 <b>UPCOMING ({len(upcoming)})</b>\n\n" + "\n\n".join(_format_dashboard_card(i) for i in upcoming))

    body = "\n\n".join(sections) if sections else "<i>Currently, no Mainboard IPO is actively open for bidding on NSE/BSE. Tracking upcoming SEBI DRHP issue filings &amp; announcements...</i>"

    return (
        f"📊 <b>MAINBOARD IPO: LIVE GMP DASHBOARD</b>\n"
        f"━━━━━━━━━━━━━━━━━━━━━━\n"
        f"📅 <i>As of {safe_text(date_str)}</i>\n\n"
        f"{body}\n\n"
        f"⚡ <i>*Note: Grey Market Premium (GMP) is unofficial market sentiment &amp; subject to rapid fluctuations.</i>\n"
        f"━━━━━━━━━━━━━━━━━━━━━━\n"
        f"📢 <b>Join {CHANNEL_HANDLE} for Fastest Mainboard IPO Alerts</b>\n"
        f"{DISCLAIMER}"
    )


# ============================================================
# DISPATCHER
# ============================================================

def format_ipo_post(event_type: str, ipo: dict) -> str | None:
    """Format an IPO alert message based on its lifecycle event type."""
    formatters = {
        "TEST_VERIFICATION": lambda x: format_test_verification_post(),
        "NEW_IPO_ANNOUNCED": format_new_ipo_alert,
        "IPO_OPENS_TODAY": format_opens_today_alert,
        "IPO_CLOSING_TODAY": format_closing_today_alert,
        "ALLOTMENT_OUT": format_allotment_out_alert,
        "LISTING_TODAY": format_listing_today_alert,
        "GMP_UPDATE": lambda x: format_gmp_update_alert(
            x,
            old_gmp=x.get("last_posted_gmp", ""),
            surge_text=x.get("surge_text", ""),
        ),
    }
    formatter = formatters.get(event_type)
    if not formatter:
        return None
    return formatter(ipo)
