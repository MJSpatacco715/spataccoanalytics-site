#!/usr/bin/env python3
"""The Insights section: posts kept as files, built into pages.

A post is one JSON file in content/posts/, named YYYY-MM-DD-slug.json:

  {"title": "...", "date": "2026-12-01", "category": "practice",
   "summary": "One or two sentences. Also the search and share description.",
   "blocks": [
     {"type": "p", "text": "A paragraph."},
     {"type": "h", "text": "A subheading"},
     {"type": "stat", "value": "35%", "label": "of advisors plan to retire within 10 years",
      "source": {"name": "Cerulli", "year": "2026", "finding": "...", "sample": "...", "url": "https://..."}},
     {"type": "quote", "text": "...", "by": "Who said it"},
     {"type": "list", "items": ["...", "..."]},
     {"type": "link", "text": "Score your website", "url": "/tools/website-scorer/"},
     {"type": "image", "src": "/img/insights/x.png", "alt": "...", "caption": "..."}],
   "linkedin": "Optional: the exact words for the LinkedIn post.",
   "card": "/img/insights/slug.png",
   "draft": true}

card is optional: the post's own picture (drawn by scripts/stat_card.cjs),
shown when the post is shared. It must be a file in site/img/insights/.

Categories: practice (for advisors; the only one shown on the homepage),
markets, business, sports. A stat must carry its source: a post with a
number and no source does not build.

The Insights section also carries the firm's LinkedIn posts, word for word,
with the text in the page source. They are site/data/posts.json, newest first:

  [{"date": "YYYY-MM-DD", "slug": "words-joined-by-hyphens", "title": "",
    "body": "Paragraphs parted by a blank line.",
    "image": "/img/posts/x.png or empty", "linkedin_url": "the post on LinkedIn, or empty",
    "article": "optional: the slug of the article that carries the same words",
    "description": "optional: the page's search and share description, 80 to 160 characters"}]

An update's description is drawn from its opening unless it names its own.

The file is read at build, not by PHP on each visit: the pages are already
built into plain HTML and the host's page cache then has nothing to flush. An
update with no linkedin_url shows no "View on LinkedIn" link.

Each update has a page of its own, /insights/<slug>/, with its words in full.
The slug is that page's address and is for good: a title can be reworded, an
address cannot. The Insights page shows the newest piece on its first screen
(its picture, its title, its opening lines and the way in) and the rest as
cards, three across; the full words are in the source of the piece's own page,
not on the Insights page.

An update whose words are also published as an article names that article's
slug as "article". While that article is published, the update's page gives
the article's address as its canonical address and is left out of the sitemap,
so search engines are not handed the same words at two addresses.

With no published posts nothing is written, and the site is exactly as it
was. `python3 scripts/build_insights.py --linkedin SLUG` prints the words to
post on LinkedIn for one post.
"""
from __future__ import annotations

import argparse
import html
import json
import re
import sys
from datetime import date, datetime, timezone
from email.utils import format_datetime
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
BASE = "https://spataccoanalytics.com"
CATEGORIES = {"practice": "For advisors", "markets": "Markets", "business": "Business", "sports": "Sports"}
HOME_MARK = "<!-- sa-insights -->"
HOME_COUNT = 3
SLUG = r"[a-z0-9]+(?:-[a-z0-9]+)*"
UPDATE = "Update"          # what a LinkedIn post is called on its card and on its page
MORE_COUNT = 3             # other pieces offered under a piece


def esc(v) -> str:
    return html.escape(str(v if v is not None else ""), quote=True)


def fail(msg: str) -> None:
    print(f"ERROR: {msg}", file=sys.stderr)
    sys.exit(1)


def safe_url(u: str, where: str) -> str:
    u = str(u or "")
    if not (u.startswith("https://") or u.startswith("/")) or any(c in u for c in '"<> '):
        fail(f"{where}: a link must start with https:// or /, got {u!r}")
    return u


def load(posts_dir: Path, drafts: bool = False) -> list[dict]:
    posts = []
    for f in sorted(posts_dir.glob("*.json")):
        m = re.fullmatch(r"(\d{4}-\d{2}-\d{2})-([a-z0-9]+(?:-[a-z0-9]+)*)", f.stem)
        if not m:
            fail(f"{f.name}: name a post YYYY-MM-DD-slug.json, lower case, words joined by hyphens")
        try:
            p = json.loads(f.read_text(encoding="utf-8"))
        except json.JSONDecodeError as e:
            fail(f"{f.name}: not valid JSON ({e})")
        for k in ("title", "date", "category", "summary", "blocks"):
            if not p.get(k):
                fail(f"{f.name}: missing {k}")
        if p["date"] != m.group(1):
            fail(f"{f.name}: its date field must match the date in its name")
        date.fromisoformat(p["date"])
        if p["category"] not in CATEGORIES:
            fail(f"{f.name}: category must be one of {', '.join(CATEGORIES)}")
        if "\u2014" in json.dumps(p, ensure_ascii=False):
            fail(f"{f.name}: no em dashes on the site")
        for i, b in enumerate(p["blocks"]):
            if b.get("type") == "stat":
                s = b.get("source") or {}
                if not all(s.get(k) for k in ("name", "year", "finding", "url")):
                    fail(f"{f.name}: block {i + 1} is a statistic without a full source (name, year, finding, url)")
        if p.get("card") is not None and not re.fullmatch(r"/img/insights/[a-z0-9]+(?:-[a-z0-9]+)*\.(?:png|jpg)", str(p["card"])):
            fail(f"{f.name}: card must be a picture in /img/insights/, lower case, .png or .jpg")
        if p.get("draft") and not drafts:
            continue
        p["slug"] = m.group(2)
        p["url"] = f"/insights/{p['slug']}/"
        posts.append(p)
    return sorted(posts, key=lambda p: (p["date"], p["slug"]), reverse=True)


def ld_json(d: dict) -> str:
    """Structured data as it is written into a page. A title is text there too: it cannot close the script it sits in."""
    return json.dumps(d, separators=(",", ":")).replace("<", "\\u003c").replace(">", "\\u003e")


def long_date(ymd: str) -> str:
    d = date.fromisoformat(ymd)
    return f"{d.strftime('%B')} {d.day}, {d.year}"


def block(b: dict, where: str) -> str:
    t = b.get("type")
    if t == "p":
        return f"<p>{esc(b.get('text'))}</p>"
    if t == "h":
        return f"<h2>{esc(b.get('text'))}</h2>"
    if t == "quote":
        by = f"<cite>{esc(b['by'])}</cite>" if b.get("by") else ""
        return f"<blockquote><p>{esc(b.get('text'))}</p>{by}</blockquote>"
    if t == "list":
        return "<ul>" + "".join(f"<li>{esc(x)}</li>" for x in b.get("items", [])) + "</ul>"
    if t == "link":
        return f'<p><a class="in-link" href="{safe_url(b.get("url"), where)}">{esc(b.get("text"))} &rarr;</a></p>'
    if t == "image":
        cap = f"<figcaption>{esc(b['caption'])}</figcaption>" if b.get("caption") else ""
        return f'<figure><img src="{safe_url(b.get("src"), where)}" alt="{esc(b.get("alt"))}" loading="lazy">{cap}</figure>'
    if t == "stat":
        s = b["source"]
        sample = f"<span>{esc(s['sample'])}</span>" if s.get("sample") else ""
        return (f'<div class="in-stat sa-cite" tabindex="0"><div class="in-stat-num">{esc(b.get("value"))}</div>'
                f'<div class="in-stat-label">{esc(b.get("label"))}</div>'
                f'<span class="sa-cite-src">Source: {esc(s["name"])}, {esc(s["year"])}</span>'
                f'<span class="sa-cite-card" role="note"><strong>{esc(s["finding"])}</strong>{sample}'
                f'<a href="{safe_url(s["url"], where)}" target="_blank" rel="noopener">Read the source</a></span></div>')
    fail(f"{where}: unknown block type {t!r}")
    return ""


def shell(title: str, desc: str, path: str, body: str, linkedin: str, extra_head: str = "", image: str = "/img/social-card.png?v=fa9978ce", canonical: str = "") -> str:
    follow = f' &middot; {sign_off_link(linkedin, "LinkedIn")}' if linkedin else ""
    return f"""<!DOCTYPE html>
<html lang="en" class="sa-scale">
<head>
<meta charset="UTF-8">
<meta name="viewport" content="width=device-width, initial-scale=1.0">
<title>{esc(title)} | Spatacco Analytics</title>
<meta name="description" content="{esc(desc)}">
<link rel="canonical" href="{BASE}{canonical or path}">
<link rel="icon" type="image/x-icon" href="/favicon.ico?v=2">
<link rel="icon" type="image/png" sizes="96x96" href="/favicon-96x96.png?v=2">
<link rel="apple-touch-icon" sizes="180x180" href="/favicon-180x180.png?v=2">
<link rel="alternate" type="application/rss+xml" title="Spatacco Analytics Insights" href="/insights/feed.xml">
<meta property="og:site_name" content="Spatacco Analytics">
<meta property="og:title" content="{esc(title)}">
<meta property="og:description" content="{esc(desc)}">
<meta property="og:url" content="{BASE}{canonical or path}">
<meta property="og:image" content="{BASE}{esc(image)}">
<meta name="twitter:card" content="summary_large_image">
{extra_head}<link rel="preconnect" href="https://fonts.googleapis.com">
<link rel="preconnect" href="https://fonts.gstatic.com" crossorigin>
<link href="https://fonts.googleapis.com/css2?family=Cormorant+Garamond:ital,wght@0,300;0,400;0,500;0,600;0,700;1,400&family=DM+Sans:wght@300;400;500;600;700&display=swap" rel="stylesheet">
<link rel="stylesheet" href="/css/shared.css?v=86097631">
<link rel="stylesheet" href="/css/cite.css?v=91d0411c">
<link rel="stylesheet" href="/css/insights.css?v=4e0df453">
</head>
<body>
<script>try{{if(localStorage.getItem("sa_theme")==="light")document.documentElement.setAttribute("data-theme","light")}}catch(e){{}}</script>
<script src="/js/theme.js?v=5ba29e60" defer></script>
<!-- where the visitor came from, kept for the session (js/source.js) -->
<script src="/js/source.js?v=44b7e638" defer></script>
<nav id="main-nav">
  <a href="/" class="brand"><img src="/img/wordmark-on-dark.png?v=da9b4528" alt="Spatacco Analytics" class="logo" width="520" height="163"></a>
  <div class="nav-links">
    <a href="/services/">Services</a>
    <a href="/approach/">Approach</a>
    <a href="/tools/">Tools</a>
    <a href="/about/">About</a>
    <a href="/contact/">Contact</a>
  </div>
</nav>
{body}
<footer>
  <a href="/" class="footer-brand"><img src="/img/wordmark-on-dark.png?v=da9b4528" alt="Spatacco Analytics" class="footer-logo" width="520" height="163"></a>
  <div class="footer-text">Bala Cynwyd, PA &middot; <a href="tel:+14842781697" style="color:inherit;text-decoration:underline;text-underline-offset:0.1875rem">484 278 1697</a> &middot; &copy; 2026 Spatacco Analytics LLC &middot; {sign_off_link("/insights/", "Insights")}{follow} &middot; {sign_off_link("/philadelphia-main-line/", "Philadelphia")} &middot; {sign_off_link("/faq/", "FAQ")} &middot; {sign_off_link("/privacy/", "Privacy")}</div>
  <img src="/img/logo-square.png" alt="" class="footer-mark" width="512" height="512">
</footer>
<script src="/js/shared.js"></script>
<script src="/js/cite.js"></script>
</body>
</html>
"""


def load_updates(out: Path) -> list[dict]:
    """The LinkedIn posts in site/data/posts.json, checked, newest first."""
    f = out / "data" / "posts.json"
    if not f.is_file():
        return []
    try:
        rows = json.loads(f.read_text(encoding="utf-8"))
    except ValueError as e:
        fail(f"data/posts.json is not valid JSON: {e}")
    if not isinstance(rows, list):
        fail("data/posts.json must be a list of posts")
    ups = []
    for n, r in enumerate(rows, 1):
        where = f"data/posts.json entry {n}"
        if not isinstance(r, dict):
            fail(f"{where}: not an object")
        u = {k: str(r.get(k) or "").strip() for k in ("date", "slug", "title", "body", "image", "linkedin_url", "article", "description")}
        if not re.fullmatch(r"\d{4}-\d{2}-\d{2}", u["date"]):
            fail(f"{where}: date must be YYYY-MM-DD")
        date.fromisoformat(u["date"])
        if not u["title"] or not u["body"]:
            fail(f"{where}: needs a title and a body")
        if not re.fullmatch(SLUG, u["slug"]):
            fail(f"{where}: needs a slug, lower case with its words joined by hyphens: it is the address of the post's own page, /insights/<slug>/, and is for good")
        if any(x["slug"] == u["slug"] for x in ups):
            fail(f"{where}: another update already has the slug {u['slug']}")
        if "\u2014" in u["title"] + u["body"]:
            fail(f"{where}: no em dashes on the site")
        if re.search(r"[\w.+-]+@[\w-]+\.[\w.]+", u["title"] + u["body"]):
            fail(f"{where}: an email address is never written into a page as plain text")
        if u["image"]:
            if not re.fullmatch(r"/img/posts/[A-Za-z0-9][A-Za-z0-9._-]*\.(?:png|jpe?g|webp|gif)", u["image"]):
                fail(f"{where}: its image must be a picture in /img/posts/")
            if not (out / u["image"].lstrip("/")).is_file():
                fail(f"{where}: its image {u['image']} is not in site/img/posts/")
        if u["linkedin_url"] and not re.fullmatch(r"https://(?:www\.)?linkedin\.com/[^\s\"<>]+", u["linkedin_url"]):
            fail(f"{where}: linkedin_url must be the post's address on linkedin.com")
        if u["article"] and not re.fullmatch(SLUG, u["article"]):
            fail(f"{where}: article must be the slug of the article that carries the same words")
        if u["description"]:
            if not 80 <= len(u["description"]) <= 160:
                fail(f"{where}: description must be 80 to 160 characters")
            if "\u2014" in u["description"]:
                fail(f"{where}: no em dashes on the site")
            if re.search(r"[\w.+-]+@[\w-]+\.[\w.]+", u["description"]):
                fail(f"{where}: an email address is never written into a page as plain text")
        # A LinkedIn post opens on its own headline. On its page that line is the heading, so it is not printed
        # a second time under it: every word is still there once.
        paras = [x.strip() for x in re.split(r"\n\s*\n", u["body"]) if x.strip()]
        u["paras"] = paras[1:] if len(paras) > 1 and same_line(paras[0], u["title"]) else paras
        u["url"] = f"/insights/{u['slug']}/"
        ups.append(u)
    return sorted(ups, key=lambda u: u["date"], reverse=True)


def slug_of(title: str) -> str:
    """A title as an address. Only for a row written before rows named their own slug: scripts/sitemap_finish.py
    reads the posts file's history to say when a post last changed."""
    return re.sub(r"[^a-z0-9]+", "-", html.unescape(str(title)).lower().replace("'", "").replace("\u2019", "")).strip("-")


def same_line(a: str, b: str) -> bool:
    """Two lines that say the same thing, whatever closes them ("A check:" and "A check")."""
    tidy = lambda x: re.sub(r"[\s.:!?]+$", "", re.sub(r"\s+", " ", x)).strip().lower()
    return tidy(a) == tidy(b)


def sentences(paras: list[str]) -> list[str]:
    """The opening of a piece as whole sentences, up to its first list."""
    out: list[str] = []
    for x in paras:
        if "\u2022" in x or re.search(r"(?m)^\s*[-*]\s", x):
            break
        out += [y for y in re.split(r"(?<=[.!?])\s+", re.sub(r"\s+", " ", x).strip()) if y]
    return out


def opening(paras: list[str], limit: int) -> str:
    """As many whole sentences from the start as fit in `limit` characters. It does not close on a sentence that
    only leads into a list (one ending on a colon), and a first sentence longer than the limit is cut at a word."""
    got = ""
    for y in sentences(paras):
        if (y.endswith(":") and got) or len((got + " " + y).strip()) > limit:
            break
        got = (got + " " + y).strip()
    if not got:
        first = (sentences(paras) or [""])[0]
        got = first if len(first) <= limit else first[: limit - 3].rsplit(" ", 1)[0].rstrip(",;:") + "..."
    return got


def describe(u: dict) -> str:
    """What a search result says under an update's title: its own description where it names one, else its
    opening, 80 to 160 characters where it has the words."""
    if u["description"]:
        return u["description"]
    d = opening(u["paras"], 160)
    if len(d) < 80:
        d = opening([f"{u['title'].rstrip('.:!? ')}. {d} From the Spatacco Analytics page on LinkedIn, {long_date(u['date'])}."], 160)
    return d


def pic_size(f: Path) -> str:
    """A picture's width and height as attributes, so the page keeps its place while it loads (a PNG says both
    in its first bytes; anything else goes without)."""
    try:
        b = f.read_bytes()[:26]
        if b[:8] == b"\x89PNG\r\n\x1a\n":
            return f' width="{int.from_bytes(b[16:20], "big")}" height="{int.from_bytes(b[20:24], "big")}"'
    except OSError:
        pass
    return ""


def tile(it: dict) -> str:
    """A piece on the Insights page: its picture, or its title drawn where a picture would be, then what it is."""
    tag = f'<span class="in-tag">{esc(it["tag"])}</span>'
    when = f'<time class="in-date" datetime="{it["date"]}">{long_date(it["date"])}</time>'
    words = f'<p>{esc(it["excerpt"])}</p>' if it["excerpt"] else ""
    if it["image"]:
        top = f'<img class="in-tile-pic" src="{esc(it["image"])}" alt=""{it["size"]} loading="lazy">'
        text = f'{tag}<h3>{esc(it["title"])}</h3>{words}{when}'
    else:   # no picture: the title is set where the picture would be, on the pictures' own navy in both versions
        top = f'<div class="in-tile-cover sa-dark">{tag}<h3>{esc(it["title"])}</h3></div>'
        text = f'{words}{when}'
    return f'<a class="in-tile" href="{it["url"]}" data-category="{it["kind"]}">{top}<div class="in-tile-text">{text}</div></a>'


def lead(it: dict) -> str:
    """The newest piece, on the first screen: its picture beside its title and opening lines."""
    pic = (f'<a class="in-lead-pic sa-dark" href="{it["url"]}" tabindex="-1" aria-hidden="true">'
           f'<img src="{esc(it["image"])}" alt=""{it["size"]} fetchpriority="high"></a>') if it["image"] else ""
    there = (f'<a class="in-link" href="{esc(it["linkedin_url"])}" target="_blank" rel="noopener">View on LinkedIn &rarr;</a>'
             if it.get("linkedin_url") else "")
    go = "Read the post" if it["kind"] == "update" else "Read the article"
    return (f'<article class="in-lead{"" if it["image"] else " in-lead-plain"}">'
            f'<div class="in-lead-head"><div class="in-meta"><span class="in-tag">{esc(it["tag"])}</span>'
            f'<time class="in-date" datetime="{it["date"]}">{long_date(it["date"])}</time></div>'
            f'<h2><a href="{it["url"]}">{esc(it["title"])}</a></h2></div>{pic}'
            f'<div class="in-lead-rest"><p class="in-lead-words">{esc(it["lead"])}</p>'
            f'<p class="in-lead-go"><a class="btn-primary" href="{it["url"]}">{go}</a>{there}</p></div></article>')


def more(pieces: list[dict], url: str) -> str:
    """Under a piece: the newest of the others, and the way back to all of them."""
    rest = [it for it in pieces if it["url"] != url][:MORE_COUNT]
    if not rest:
        return ""
    return ('<div class="in-feed in-more-row"><h2 class="in-h">Keep reading</h2>'
            f'<div class="in-grid">{"".join(tile(it) for it in rest)}</div>'
            '<p class="in-more"><a class="in-link" href="/insights/">All insights &rarr;</a></p></div>')


def card(p: dict) -> str:
    return (f'<a class="in-card" href="{p["url"]}" data-category="{p["category"]}"><span class="in-tag">{esc(CATEGORIES[p["category"]])}</span>'
            f'<h3>{esc(p["title"])}</h3><p>{esc(p["summary"])}</p><span class="in-date">{long_date(p["date"])}</span></a>')


def sign_off_link(url: str, text: str) -> str:
    """A link in a page's last line. Pages style their footers in different
    places and some style no links there at all, where a browser would draw
    one dark blue on the navy footer. So it carries its own look: the colour
    of the line it sits in, underlined. A link off the site opens a new tab."""
    away = ' target="_blank" rel="noopener"' if url.startswith("http") else ""
    return f'<a href="{esc(url)}"{away} style="color:inherit;text-decoration:underline;text-underline-offset:0.1875rem">{esc(text)}</a>'


def linkedin_text(p: dict) -> str:
    if p.get("linkedin"):
        return p["linkedin"].strip() + f"\n\n{BASE}{p['url']}"
    lines = [p["title"], "", p["summary"]]
    stats = [b for b in p["blocks"] if b.get("type") == "stat"][:3]
    if stats:
        lines.append("")
        lines += [f"- {b['value']} {b['label']} ({b['source']['name']}, {b['source']['year']})" for b in stats]
    lines += ["", f"Full piece: {BASE}{p['url']}"]
    return "\n".join(lines)


def build(out: Path, posts_dir: Path | None = None, drafts: bool = False) -> int:
    posts_dir = posts_dir or ROOT / "content" / "posts"
    cfg_file = ROOT / "content" / "site.json"
    cfg = json.loads(cfg_file.read_text()) if cfg_file.is_file() else {}
    linkedin = cfg.get("linkedin_url") or ""
    if linkedin:
        safe_url(linkedin, "content/site.json linkedin_url")

    posts = load(posts_dir, drafts) if posts_dir.is_dir() else []

    # Where the site signs off: the Insights section once it has a post, so a
    # visitor and a search engine can reach it from any page, then the firm's
    # LinkedIn page. The home page also tells search engines the page is the firm's.
    tail = (f' &middot; {sign_off_link("/insights/", "Insights")}' if posts else "") + \
           (f' &middot; {sign_off_link(linkedin, "LinkedIn")}' if linkedin else "") + \
           f' &middot; {sign_off_link("/philadelphia-main-line/", "Philadelphia")} &middot; {sign_off_link("/faq/", "FAQ")} &middot; {sign_off_link("/privacy/", "Privacy")}'
    if tail:
        sign = "&copy; 2026 Spatacco Analytics LLC"
        for f in out.rglob("*.html"):
            s = f.read_text(encoding="utf-8")
            if sign in s and sign + tail not in s:
                f.write_text(s.replace(sign, sign + tail), encoding="utf-8")
    # The organization's sameAs is written here, at build, and nowhere else: site/index.html carries none of its own
    # (only the founder's), so the built page is the one to read. It lists the firm's LinkedIn page (content/site.json).
    # The Google Business Profile address joins this list once the profile is verified.
    if linkedin:
        home = out / "index.html"
        s = home.read_text(encoding="utf-8")
        mark = '"@type":"ProfessionalService",'
        if mark in s and mark + '"sameAs"' not in s:   # the founder inside it has a sameAs of his own
            home.write_text(s.replace(mark, mark + '"sameAs":[' + json.dumps(linkedin) + '],', 1), encoding="utf-8")
    if not posts:
        return 0

    root = out / "insights"
    root.mkdir(parents=True, exist_ok=True)
    follow = (f'<p class="in-follow">New pieces are posted on <a href="{esc(linkedin)}" target="_blank" rel="noopener">LinkedIn</a> as they go up.</p>'
              if linkedin else "")
    ups = load_updates(out)
    for u in ups:
        if any(p["slug"] == u["slug"] for p in posts) or u["slug"] in ("feed", "index"):
            fail(f"data/posts.json: the slug {u['slug']} is already an address under /insights/")
        # The same words at two addresses: search engines are given the article's. The update keeps its page and its
        # card, for a reader; the page names the article as its canonical address and stays out of the sitemap. While
        # that article is not published (a draft, or a build from other posts) the update's page stands for itself.
        twin = [p for p in posts if p["slug"] == u["article"]]
        u["canonical"] = twin[0]["url"] if twin else ""
    # every piece, an update or an article, as the Insights page shows it; on one day the updates come first
    pieces = sorted(
        [{"kind": "update", "tag": UPDATE, "date": u["date"], "title": u["title"], "url": u["url"], "image": u["image"],
          "size": pic_size(out / u["image"].lstrip("/")) if u["image"] else "", "linkedin_url": u["linkedin_url"],
          "excerpt": opening(u["paras"], 240), "lead": opening(u["paras"], 330), "listed": not u["canonical"]} for u in ups] +
        [{"kind": p["category"], "tag": CATEGORIES[p["category"]], "date": p["date"], "title": p["title"], "url": p["url"],
          "image": "", "size": "", "linkedin_url": "", "excerpt": p["summary"], "lead": p["summary"], "listed": True} for p in posts],
        key=lambda it: it["date"], reverse=True)
    for p in posts:
        where = f"{p['date']}-{p['slug']}"
        ld = ld_json({"@context": "https://schema.org", "@type": "Article", "headline": p["title"], "description": p["summary"],
                         "datePublished": p["date"], "mainEntityOfPage": BASE + p["url"],
                         "author": {"@type": "Person", "@id": BASE + "/about/#founder", "name": "Michael J. Spatacco",
                                    "jobTitle": "Founder & CEO", "url": BASE + "/about/"},
                         "publisher": {"@id": BASE + "/#organization"}})
        body = f"""<section class="page-hero in-top">
  <div class="page-hero-inner">
    <div class="page-hero-tag"><a href="/insights/">Insights</a> &middot; {esc(CATEGORIES[p['category']])}</div>
    <h1>{esc(p['title'])}</h1>
    <p class="page-hero-sub">{long_date(p['date'])} &middot; By <a href="/about/" style="color:inherit">Michael J. Spatacco</a></p>
  </div>
</section>
<section class="section-light in-body">
  <article class="in-post">
    <p class="in-summary">{esc(p['summary'])}</p>
    {''.join(block(b, where) for b in p['blocks'])}
    <div class="in-end">
      <p>Spatacco Analytics builds and fixes the digital front office of independent advisory firms: websites, CRM, and data.</p>
      <p><a class="btn-primary" href="/tools/website-scorer/?scope=website&amp;utm_source=insights">Score your website, free</a> <a class="in-link" href="/services/?utm_source=insights">See services &rarr;</a></p>
      {follow}
    </div>
  </article>
  {more(pieces, p["url"])}
</section>"""
        d = root / p["slug"]
        d.mkdir(parents=True, exist_ok=True)
        image = "/img/social-card.png?v=fa9978ce"
        if p.get("card"):
            if not (out / p["card"].lstrip("/")).is_file():
                fail(f"{where}: its card {p['card']} is not in site/img/insights/")
            image = p["card"]
        (d / "index.html").write_text(shell(p["title"], p["summary"], p["url"], body, linkedin, f'<script type="application/ld+json">{ld}</script>\n', image), encoding="utf-8")

    # an update's own page: its words in full, its picture, and where it was posted
    for u in ups:
        desc = describe(u)
        words = "".join("<p>" + "<br>".join(esc(l.strip()) for l in x.split("\n")) + "</p>" for x in u["paras"])   # a paragraph's own line breaks are kept (a short list, one item a line)
        there = (f'<p class="in-there"><a class="in-link" href="{esc(u["linkedin_url"])}" target="_blank" rel="noopener">View on LinkedIn &rarr;</a></p>'
                 if u["linkedin_url"] else "")
        pic = (f'<figure class="in-upd-pic"><img src="{esc(u["image"])}" alt=""{pic_size(out / u["image"].lstrip("/"))}></figure>'
               if u["image"] else "")
        ld = {"@context": "https://schema.org", "@type": "BlogPosting", "headline": u["title"], "description": desc,
              "datePublished": u["date"], "mainEntityOfPage": BASE + u["url"],
              "author": {"@type": "Organization", "@id": BASE + "/#organization", "name": "Spatacco Analytics", "url": BASE + "/"},
              "publisher": {"@id": BASE + "/#organization"}}
        if u["image"]:
            ld["image"] = BASE + u["image"]
        if u["linkedin_url"]:
            ld["sameAs"] = u["linkedin_url"]
        body = f"""<section class="page-hero in-top">
  <div class="page-hero-inner">
    <div class="page-hero-tag"><a href="/insights/">Insights</a> &middot; {UPDATE}</div>
    <h1>{esc(u['title'])}</h1>
    <p class="page-hero-sub"><time datetime="{u['date']}">{long_date(u['date'])}</time> &middot; From our LinkedIn page</p>
  </div>
</section>
<section class="section-light in-body">
  <article class="in-upd{'' if u['image'] else ' in-upd-plain'}">
    <div class="in-upd-words">
      {words}
      {there}
      <div class="in-end">
        <p>Spatacco Analytics builds and fixes the digital front office of independent advisory firms: websites, CRM, and data.</p>
        <p><a class="btn-primary" href="/tools/website-scorer/?scope=website&amp;utm_source=insights">Score your website, free</a> <a class="in-link" href="/services/?utm_source=insights">See services &rarr;</a></p>
      </div>
    </div>
    {pic}
  </article>
  {more(pieces, u["url"])}
</section>"""
        d = root / u["slug"]
        d.mkdir(parents=True, exist_ok=True)
        (d / "index.html").write_text(shell(u["title"], desc, u["url"], body, linkedin,
                                            "" if u["canonical"] else f'<script type="application/ld+json">{ld_json(ld)}</script>\n',
                                            u["image"] or "/img/social-card.png?v=fa9978ce", u["canonical"]), encoding="utf-8")

    # the Insights page: a slim top, the newest piece on the first screen, the rest as cards
    used = [c for c in CATEGORIES if any(p["category"] == c for p in posts)]
    filters = ('<div class="in-filters" role="group" aria-label="Show"><button type="button" class="on" data-show="all">All</button>'
               + ('<button type="button" data-show="update">Updates</button>' if ups else "")
               + "".join(f'<button type="button" data-show="{c}">{esc(CATEGORIES[c])}</button>' for c in used) + "</div>") if len(used) > 1 else ""
    first, rest = pieces[0], pieces[1:]
    grid = f'<div class="in-grid">{"".join(tile(it) for it in rest)}</div>' if rest else ""
    feed_body = f"""<section class="page-hero in-top">
  <div class="page-hero-inner">
    <div class="page-hero-tag">Insights</div>
    <h1>Making advisor technology <em>fit the practice.</em></h1>
  </div>
</section>
<section class="section-light in-body">
  <div class="in-feed">
    {lead(first)}
    {filters}
    {grid}
    {follow}
  </div>
</section>
<script>
document.querySelectorAll('.in-filters button').forEach(function (b) {{
  b.addEventListener('click', function () {{
    document.querySelectorAll('.in-filters button').forEach(function (x) {{ x.classList.toggle('on', x === b); }});
    var show = b.getAttribute('data-show');
    document.querySelectorAll('.in-grid .in-tile').forEach(function (c) {{ c.hidden = show !== 'all' && c.getAttribute('data-category') !== show; }});
  }});
}});
</script>"""
    (root / "index.html").write_text(shell("Insights for Independent Advisors", "Short, sourced notes for independent advisors and RIAs on CRM, client data and websites, from Spatacco Analytics in Bala Cynwyd, PA.", "/insights/", feed_body, linkedin), encoding="utf-8")

    items = "".join(
        f"<item><title>{esc(p['title'])}</title><link>{BASE}{p['url']}</link><guid>{BASE}{p['url']}</guid>"
        f"<category>{esc(CATEGORIES[p['category']])}</category>"
        f"<pubDate>{format_datetime(datetime.fromisoformat(p['date']).replace(hour=13, tzinfo=timezone.utc))}</pubDate>"
        f"<description>{esc(p['summary'])}</description></item>" for p in posts[:30])
    (root / "feed.xml").write_text(
        '<?xml version="1.0" encoding="UTF-8"?>\n<rss version="2.0"><channel><title>Spatacco Analytics Insights</title>'
        f"<link>{BASE}/insights/</link><description>Short, sourced observations from Spatacco Analytics.</description>{items}</channel></rss>\n", encoding="utf-8")

    # the homepage shows the newest pieces written for advisors, and only those
    home = out / "index.html"
    s = home.read_text(encoding="utf-8")
    front = [p for p in posts if p["category"] == "practice"][:HOME_COUNT]
    if HOME_MARK in s and front:
        teaser = ('<link rel="stylesheet" href="/css/insights.css?v=4e0df453"><section class="section-light in-home"><div class="section-inner">'
                  '<div class="section-tag">Insights</div><h2 class="section-heading section-heading-light">What the data says about practices like yours.</h2>'
                  f'<div class="accent-line"></div><div class="in-grid">{"".join(card(p) for p in front)}</div>'
                  '<p class="in-more"><a class="in-link" href="/insights/">All insights &rarr;</a></p></div></section>')
        home.write_text(s.replace(HOME_MARK, teaser, 1), encoding="utf-8")

    sm = out / "sitemap.xml"
    if sm.is_file():
        s = sm.read_text(encoding="utf-8")
        add = "".join(f"  <url><loc>{BASE}{u}</loc></url>\n" for u in ["/insights/"] + [it["url"] for it in pieces if it["listed"]] if f"<loc>{BASE}{u}</loc>" not in s)
        sm.write_text(s.replace("</urlset>", add + "</urlset>"), encoding="utf-8")
    return len(posts)


if __name__ == "__main__":
    ap = argparse.ArgumentParser()
    ap.add_argument("--linkedin", metavar="SLUG", help="print the words to post on LinkedIn for one post")
    ap.add_argument("--posts", default=str(ROOT / "content" / "posts"))
    a = ap.parse_args()
    if a.linkedin:
        match = [p for p in load(Path(a.posts), drafts=True) if p["slug"] == a.linkedin]
        if not match:
            fail(f"no post with the slug {a.linkedin}")
        print(linkedin_text(match[0]))
    else:
        print(f"{len(load(Path(a.posts)))} published post(s) in {a.posts}")
