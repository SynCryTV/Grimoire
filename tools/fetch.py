"""Network and output policy shared by the Forever importers."""
import os
from pathlib import Path
from tempfile import NamedTemporaryFile
from time import sleep
from threading import Event

import requests
from bs4 import BeautifulSoup


PAGES = ("https://www.icy-veins.com/wow-forever/", "https://www.method.gg/wow-forever/",
         "https://www.wowhead.com/forever/news/")
TOOLTIPS = "https://nether.wowhead.com/forever/tooltip/"
HEADERS = {"User-Agent": "Grimoire-Scraper/4", "Accept-Language": "en-US,en;q=0.9",
           "Accept-Encoding": "gzip, deflate"}
denied = Event()
TRANSIENT = {408, 429, 500, 502, 503, 504}


def request(url, expected):
    options = {"timeout": (6, 25), "allow_redirects": False}
    if os.getenv("GRIMOIRE_SHARED_CLIENT") == "1" and url.startswith(PAGES[:2]):
        # Use the same connection pool as the regular guides. No disk/memory cache.
        from http_client import _pooled_session
        return _pooled_session(url).get(url, **options)
    return requests.get(url, headers={**HEADERS, "Accept": expected}, **options)


def download(url):
    """Fetch the exact public resource. Never follow redirects or fall back to stale data."""
    if not url.startswith((*PAGES, TOOLTIPS)):
        raise ValueError(f"Not a Forever source: {url}")
    expected = "application/json" if url.startswith(TOOLTIPS) else "text/html"
    for attempt in range(3):
        if denied.is_set():
            raise ValueError("Import stopped after access was denied by a source")
        delay = 2 ** attempt
        try:
            response = request(url, expected)
        except (requests.Timeout, requests.ConnectionError, requests.exceptions.ChunkedEncodingError):
            if attempt == 2:
                raise
        else:
            if response.status_code == 200:
                mime = response.headers.get("Content-Type", "").partition(";")[0].strip().lower()
                if response.url != url or mime != expected or not response.content:
                    raise ValueError(f"Unexpected response for {url}: {response.url}, {mime}")
                return response.content
            if response.status_code == 403:
                denied.set()
            wait = response.headers.get("Retry-After")
            if wait and wait.isdecimal():
                delay = max(delay, int(wait))
            if response.status_code not in TRANSIENT or attempt == 2 or delay > 10:
                raise ValueError(f"HTTP {response.status_code} for {url}")
        sleep(delay)


def page(url, content=None):
    """Reject partial HTML, bot challenges and soft redirects to other guides."""
    if content is None:
        content = download(url)
    if b"</html>" not in content.lower():
        raise ValueError(f"Truncated HTML for {url}")
    doc = BeautifulSoup(content, "html.parser", from_encoding="utf-8")
    canonical = doc.select_one("link[rel=canonical]")
    if not canonical or canonical.get("href", "").rstrip("/") != url.rstrip("/"):
        raise ValueError(f"Missing or mismatched canonical URL for {url}")
    return doc


def save(path, content, check):
    """Write LF on every OS, only after the whole import has passed validation."""
    if check:
        if path.read_text(encoding="utf-8") != content:
            raise SystemExit(f"Forever data changed: {path.name}")
        return
    path.parent.mkdir(parents=True, exist_ok=True)
    with NamedTemporaryFile(dir=path.parent, delete=False) as handle:
        temp = Path(handle.name)
    try:
        temp.write_bytes(content.encode("utf-8"))
        temp.replace(path)
    finally:
        temp.unlink(missing_ok=True)
