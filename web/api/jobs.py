"""Read-only, bounded live job aggregation for the public Olive web MVP."""
from concurrent.futures import ThreadPoolExecutor
from datetime import datetime, timezone
from html.parser import HTMLParser
from http.server import BaseHTTPRequestHandler
import json
import re
from urllib.parse import urlparse
from urllib.request import Request, urlopen
from xml.etree import ElementTree

FEEDS = {
    "FreeJobAlert": "https://www.freejobalert.com/feed/",
    "Indian Govt Jobs": "https://www.indgovtjobs.in/feeds/posts/default?alt=rss",
}
BOARDS = {"CRED": "cred", "100ms": "100ms", "JumpCloud": "jumpcloud",
          "Drivetrain": "drivetrain", "Acceldata": "acceldata",
          "Entrata": "entrata", "Saviynt": "saviynt"}
INDIA = re.compile(r"\b(india|bengaluru|bangalore|mumbai|delhi|gurugram|gurgaon|noida|hyderabad|pune|chennai|kolkata|ahmedabad|chandigarh|mohali|kochi|jaipur|indore|worldwide|anywhere)\b", re.I)
NON_JOB = re.compile(r"\b(admit card|answer key|exam result|results?|syllabus)\b", re.I)

class TextOnly(HTMLParser):
    def __init__(self):
        super().__init__()
        self.parts = []
    def handle_data(self, data):
        self.parts.append(data)

def clean(value):
    parser = TextOnly()
    parser.feed(str(value or ""))
    return " ".join(" ".join(parser.parts).split())

def https(value):
    try:
        u = urlparse(value)
        return u.scheme == "https" and bool(u.hostname) and not u.username and not u.password
    except (ValueError, TypeError):
        return False

def get(url):
    with urlopen(Request(url, headers={"User-Agent": "Olive/1.3 live job reader"}), timeout=7) as response:
        data = response.read(2_000_001)
        if len(data) > 2_000_000:
            raise ValueError("Response too large")
        return data

def parse_feed(name, data):
    if b"<!DOCTYPE" in data.upper() or b"<!ENTITY" in data.upper():
        raise ValueError("Unexpected XML declaration")
    root = ElementTree.fromstring(data)
    if root.tag != "rss" or root.find("channel") is None:
        raise ValueError("Expected RSS feed")
    jobs = []
    for item in root.findall("./channel/item")[:80]:
        title, link = clean(item.findtext("title")), (item.findtext("link") or "").strip()
        if title and not NON_JOB.search(title) and https(link):
            jobs.append(dict(title=title, source=name, sector="Government", location="",
                             url=link, date=item.findtext("pubDate") or "",
                             summary=clean(item.findtext("description"))[:1500]))
    return jobs

def parse_board(name, data):
    records = json.loads(data)
    if not isinstance(records, list):
        raise ValueError("Expected postings list")
    jobs = []
    for item in records:
        if not isinstance(item, dict):
            continue
        cat = item.get("categories")
        cat = cat if isinstance(cat, dict) else {}
        loc = str(cat.get("location") or "")
        title, url = clean(item.get("text")), item.get("hostedUrl")
        if not INDIA.search(loc + " " + str(cat.get("allLocations") or "")) or not title or not https(url):
            continue
        if urlparse(url).hostname != "jobs.lever.co":
            continue
        jobs.append(dict(title=title, source=name+" careers", sector="Private",
                         location=loc, url=url, date="", summary=clean(item.get("descriptionPlain"))[:1500]))
    return jobs[:100]

def aggregate():
    specs = [(name, url, parse_feed) for name, url in FEEDS.items()]
    specs += [(name, "https://api.lever.co/v0/postings/"+slug+"?mode=json", parse_board) for name, slug in BOARDS.items()]
    def load(spec):
        name, url, parse = spec
        try:
            return name, True, parse(name, get(url))
        except Exception:
            return name, False, []
    with ThreadPoolExecutor(max_workers=9) as pool:
        results = list(pool.map(load, specs))
    jobs = {}
    for _, _, listings in results:
        for job in listings:
            jobs.setdefault(job["url"], job)
    return {"jobs": list(jobs.values()), "sources": [{"name": n, "available": ok, "listings": len(j)} for n,ok,j in results],
            "checkedAt": datetime.now(timezone.utc).isoformat()}

class handler(BaseHTTPRequestHandler):
    def do_GET(self):
        result = aggregate()
        ok = any(s["available"] for s in result["sources"])
        data = json.dumps(result, ensure_ascii=False).encode()
        self.send_response(200 if ok else 503)
        self.send_header("Content-Type", "application/json; charset=utf-8")
        self.send_header("Cache-Control", "s-maxage=180, stale-while-revalidate=300" if ok else "no-store")
        self.send_header("X-Content-Type-Options", "nosniff")
        self.end_headers()
        self.wfile.write(data)
