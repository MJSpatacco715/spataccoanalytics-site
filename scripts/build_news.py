#!/usr/bin/env python3
"""Press releases: one dated release, one address, /news/<slug>/, and /news/, which lists them newest first.

The site is where a release lives. Copies sent elsewhere (a wire service, a LinkedIn post) link back to its page.

A release is one JSON file in content/news/, named for its address:

  content/news/advisor-presence-index-launch.json   ->   /news/advisor-presence-index-launch/

  {"title": "The headline",                        also the search title (the firm's name is added)
   "date": "2027-01-12",                           the day it is released; shown on the page and given to search engines
   "summary": "80 to 160 characters: the search and share description, and the line under the headline.",
   "campaign": "presence-index-launch",            the utm_campaign on every link from the page to the scorer
   "blocks": [...],                                the same blocks an Insights post takes (p, h, quote, list, link, image, stat)
   "updated": "2027-01-14",                        optional: the day the words last changed, when that is later
   "draft": true}                                  a draft is not built, listed or announced

The slug is the file's name and is the page's address for good: a headline may be reworded, a published slug is
never changed.

A draft may leave "date" out until its day is known: looked at with --drafts it shows today. A release is not
published without a day, nor while any of it still says "pending owner approval" (PENDING), so taking "draft" out
of a placeholder does not build, and nothing unapproved goes out by that one change.

While a release is a draft nothing about it leaves the repository: no page is built, the sitemap and llms.txt do
not list it, it has no breadcrumb, and the publish names nothing to IndexNow (scripts/indexnow.py names only what
the built sitemap lists). Taking "draft" out is the whole of publishing it: the page, its sitemap entry, its line
under News in the built llms.txt and its IndexNow notice follow from that one change. A draft can be looked at with
`python3 scripts/build_news.py --out /tmp/x --drafts`, which never touches the site.

The page is the Insights post page: the same shell, the same slim top, the same article styles. Search engines are
given NewsArticle data: the headline, the day published, and the firm as author and publisher.

/news/ is the index: the newest release whole across the top, the others as cards under it, drawn as the Insights
page draws its own. It exists only while a release is published. With every release a draft there is no /news/
folder at all, and the index is in no sitemap, llms.txt or IndexNow notice.

Every release page ends on a media contact: the founder, the phone (PHONE), and one link. No email address is
written on the page or anywhere in this file. The link goes to the Contact page and carries the two classes the
site's shared script (site/js/shared.js) fills in a visitor's browser, from two parts it holds apart, so with
script it reads as the firm's address and opens a message to it, and without script it is the way to the Contact
page. The build refuses a release page or an index that spells an address out (EMAIL), whatever put it there.

Links from a release to the scorer carry one set of tags (TOOL_TAGS, with the release's own campaign). The page is
on this site, so site/js/source.js treats such a link as an inside link: a form filled in afterwards keeps the
visitor's first outside source and records the link's utm_source beside it as "via". The medium and campaign on an
inside link are not recorded. To tell the release page's readers apart on the record, change the source here.

The rules a release is held to: no em dash, no plain email address, a statistic (a finding somebody published)
only inside a `stat` block with its full source, no link to the printed forwarding addresses (/presence-index,
/score/), and a link is https:// or a path. A plain fact about the product (seven categories, 100 points) is not
a statistic. The build checks the first two, the block's source and the links; the rest is for whoever writes it.
"""
from __future__ import annotations

import argparse
import inspect
import json
import re
from datetime import date
from pathlib import Path
from urllib.parse import parse_qsl, urlencode, urlsplit

import build_insights as bi

ROOT = Path(__file__).resolve().parent.parent
BASE = bi.BASE
TAG = "Press release"                      # the small line over the headline
INDEX = "/news/"                           # the page that lists the releases
INDEX_TAG, INDEX_H1 = "News", "Press releases"
INDEX_TITLE = "Press Releases and News"
INDEX_DESC = ("Press releases from Spatacco Analytics, the Bala Cynwyd, PA firm that builds and fixes websites, CRM and data "
              "for independent financial advisors.")
MORE_COUNT = 3                             # other releases offered under a release
PHONE, TEL = "484 278 1697", "+14842781697"
TOOL = "/tools/website-scorer/"            # the scorer: what "the tool" is on a release
TOOL_TAGS = {"utm_source": "press", "utm_medium": "newsroom"}   # with the release's campaign, on every link to the tool
INSIDE = "press"                           # the utm_source on the page's other links into the site
PRINTED = ("/presence-index", "/score")    # forwarding addresses for print and outside copies: never linked from a page
VALUE = r"[a-z0-9]+(?:-[a-z0-9]+)*"        # a tag's value: lower-case letters, digits and hyphens
ORG = {"@type": "Organization", "@id": BASE + "/#organization", "name": "Spatacco Analytics", "url": BASE + "/"}
LLMS_HEAD = "## News"
PENDING = "pending owner approval"         # what a placeholder says; a release that still says it is not published
EMAIL = re.compile(r"[\w.+-]+@[\w-]+\.[a-z]{2,}|mailto:", re.I)     # an address spelled out, or a link that would hold one


def tool_url(u: str, campaign: str) -> str:
    """A link to the scorer, with the release's tags. Anything else on the link is kept (a scope, a mode, an anchor)."""
    parts = urlsplit(u)
    keep = [(k, v) for k, v in parse_qsl(parts.query, keep_blank_values=True) if not k.startswith("utm_")]
    query = urlencode(keep + list(TOOL_TAGS.items()) + [("utm_campaign", campaign)])
    return TOOL + "?" + query + ("#" + parts.fragment if parts.fragment else "")


def is_tool(u: str) -> bool:
    parts = urlsplit(u)
    return parts.netloc in ("", "spataccoanalytics.com", "www.spataccoanalytics.com") and parts.path.rstrip("/") + "/" == TOOL


def load(src: Path, drafts: bool = False) -> list[dict]:
    releases = []
    for f in sorted(src.glob("*.json")) if src.is_dir() else []:
        raw = f.read_text(encoding="utf-8")
        try:
            r = json.loads(raw)
        except json.JSONDecodeError as e:
            bi.fail(f"{f.name}: not valid JSON ({e})")
        if r.get("draft") and not drafts:
            continue
        if r.get("draft") and not r.get("date"):
            r["date"] = date.today().isoformat()        # a draft being looked at: today stands in for the day not yet set
        if not r.get("draft") and PENDING in raw.lower():
            bi.fail(f'{f.name}: it still says "{PENDING}": put in the approved headline, summary and text first')
        if not re.fullmatch(bi.SLUG, f.stem):
            bi.fail(f"{f.name}: name a release for its address, lower case, words joined by hyphens")
        for k in ("title", "date", "summary", "campaign", "blocks"):
            if not r.get(k):
                bi.fail(f"{f.name}: no {k}")
        for k in ("date", "updated"):
            if r.get(k) is not None:
                try:
                    ok = bool(re.fullmatch(r"20\d\d-\d\d-\d\d", str(r[k]))) and bool(date.fromisoformat(r[k]))
                except ValueError:
                    ok = False
                if not ok:
                    bi.fail(f"{f.name}: {k} must be a date, YYYY-MM-DD")
        if r.get("updated") and r["updated"] < r["date"]:
            bi.fail(f"{f.name}: updated is before the day it was released")
        if not 80 <= len(r["summary"]) <= 160:
            bi.fail(f"{f.name}: summary is {len(r['summary'])} characters; a results page shows 80 to 160 whole")
        if not re.fullmatch(VALUE, str(r["campaign"])):
            bi.fail(f"{f.name}: campaign is lower-case letters, digits and hyphens")
        if chr(8212) in raw or "&mdash;" in raw or "\\u2014" in raw:
            bi.fail(f"{f.name}: an em dash")
        if EMAIL.search(raw):
            bi.fail(f"{f.name}: a plain email address")
        if not isinstance(r["blocks"], list):
            bi.fail(f"{f.name}: blocks is a list")
        for i, b in enumerate(r["blocks"]):
            if b.get("type") == "stat":
                s = b.get("source") or {}
                if not all(s.get(k) for k in ("name", "year", "finding", "url")):
                    bi.fail(f"{f.name}: block {i + 1} is a statistic without a full source (name, year, finding, url)")
            if b.get("type") == "link":
                path = urlsplit(str(b.get("url") or "")).path.rstrip("/")
                if urlsplit(str(b.get("url") or "")).netloc in ("", "spataccoanalytics.com", "www.spataccoanalytics.com") and path in PRINTED:
                    bi.fail(f"{f.name}: block {i + 1} links to {path}, a forwarding address for print: link the scorer itself")
        r["slug"], r["url"], r["file"] = f.stem, f"/news/{f.stem}/", f
        releases.append(r)
    return sorted(releases, key=lambda r: (r["date"], r["slug"]), reverse=True)


def block(b: dict, where: str, campaign: str) -> str:
    """A block as an Insights post draws it; a link to the scorer gets the release's tags."""
    if b.get("type") == "link" and is_tool(str(b.get("url") or "")):
        b = dict(b, url=tool_url(b["url"], campaign))
        return f'<p><a class="in-link" href="{bi.esc(bi.safe_url(b["url"], where))}">{bi.esc(b.get("text"))} &rarr;</a></p>'
    return bi.block(b, where)


def piece(r: dict) -> dict:
    """A release as the Insights page's card takes a piece: no picture, so its headline is drawn where one would be."""
    return {"tag": TAG, "date": r["date"], "excerpt": r["summary"], "image": "", "size": "", "title": r["title"], "url": r["url"], "kind": "release"}


def contact() -> str:
    """The media contact. No address is written here: see the notes at the top."""
    return ('<p class="nw-contact"><strong>Media contact:</strong> <a class="in-link" href="/about/">Michael J. Spatacco</a>, Founder &amp; CEO. '
            f'Call or text <a class="in-link" href="tel:{TEL}">{PHONE}</a>, or '
            f'<a class="in-link sa-email-link sa-email-display" href="/contact/?utm_source={INSIDE}">send a message</a>.</p>')


def others(releases: list[dict], r: dict) -> str:
    """Under a release: the newest of the other releases, and the way back to all of them."""
    rest = [x for x in releases if x["slug"] != r["slug"]][:MORE_COUNT]
    if not rest:
        return ""
    return ('<div class="in-feed in-more-row"><h2 class="in-h">More releases</h2>'
            f'<div class="in-grid">{"".join(bi.tile(piece(x)) for x in rest)}</div>'
            f'<p class="in-more"><a class="in-link" href="{INDEX}">All press releases &rarr;</a></p></div>')


def checked(page: str, where: str) -> str:
    """A page of this type never spells an email address out, whatever put one there."""
    if EMAIL.search(page):
        bi.fail(f"{where}: an email address is spelled out on the page")
    return page


def render(r: dict, linkedin: str, releases: list[dict]) -> str:
    where = r["file"].name
    image = inspect.signature(bi.shell).parameters["image"].default      # the site's share picture, by its version
    ld = {"@context": "https://schema.org", "@type": "NewsArticle", "headline": r["title"], "description": r["summary"],
          "datePublished": r["date"], "dateModified": r.get("updated") or r["date"], "mainEntityOfPage": BASE + r["url"],
          "url": BASE + r["url"], "image": BASE + image, "author": ORG, "publisher": {"@id": BASE + "/#organization"},
          "isPartOf": {"@id": BASE + "/#website"}}
    head = f'<script type="application/ld+json">{bi.ld_json(ld)}</script>\n'
    changed = (f' &middot; Updated <time datetime="{bi.esc(r["updated"])}">{bi.long_date(r["updated"])}</time>'
               if r.get("updated") and r["updated"] != r["date"] else "")
    score = bi.esc(tool_url(TOOL + "?scope=website", r["campaign"]))
    body = f"""<section class="page-hero in-top">
  <div class="page-hero-inner">
    <div class="page-hero-tag"><a href="{INDEX}">{bi.esc(INDEX_TAG)}</a> &middot; {bi.esc(TAG)}</div>
    <h1>{bi.esc(r['title'])}</h1>
    <p class="page-hero-sub"><time datetime="{bi.esc(r['date'])}">{bi.long_date(r['date'])}</time> &middot; Bala Cynwyd, PA{changed}</p>
  </div>
</section>
<section class="section-light in-body">
  <article class="in-post">
    <p class="in-summary">{bi.esc(r['summary'])}</p>
    {''.join(block(b, where, r['campaign']) for b in r['blocks'])}
    <div class="in-end">
      <p>Spatacco Analytics builds and fixes the digital front office of independent advisory firms: websites, CRM, and data. Based in Bala Cynwyd, PA.</p>
      {contact()}
      <p><a class="btn-primary" href="{score}">Score your website, free</a> <a class="in-link" href="{INDEX}">All press releases &rarr;</a></p>
    </div>
  </article>
  {others(releases, r)}
</section>"""
    return checked(bi.shell(r["title"], r["summary"], r["url"], body, linkedin, extra_head=head), where)


def index(releases: list[dict], linkedin: str) -> str:
    """/news/: the newest release across the top, the rest as cards, as the Insights page shows its pieces."""
    first, rest = releases[0], releases[1:]
    grid = f'<div class="in-grid">{"".join(bi.tile(piece(r)) for r in rest)}</div>' if rest else ""
    body = f"""<section class="page-hero in-top">
  <div class="page-hero-inner">
    <div class="page-hero-tag">{bi.esc(INDEX_TAG)}</div>
    <h1>{bi.esc(INDEX_H1)}</h1>
  </div>
</section>
<section class="section-light in-body">
  <div class="in-feed">
    <article class="in-lead in-lead-plain">
      <div class="in-lead-head"><div class="in-meta"><span class="in-tag">{bi.esc(TAG)}</span><time class="in-date" datetime="{bi.esc(first['date'])}">{bi.long_date(first['date'])}</time></div>
      <h2><a href="{first['url']}">{bi.esc(first['title'])}</a></h2></div>
      <div class="in-lead-rest"><p class="in-lead-words">{bi.esc(first['summary'])}</p>
      <p class="in-lead-go"><a class="btn-primary" href="{first['url']}">Read the release</a></p></div>
    </article>
    {grid}
  </div>
</section>"""
    return checked(bi.shell(INDEX_TITLE, INDEX_DESC, INDEX, body, linkedin), "the news index")


def list_in_llms(out: Path, releases: list[dict]) -> None:
    """The built llms.txt gains a News section naming the index and each published release, above Contact. The file
    in site/ is kept by hand and names no release, so a draft is never in it."""
    f = out / "llms.txt"
    if not releases or not f.is_file():
        return
    s = f.read_text(encoding="utf-8")
    if LLMS_HEAD + "\n" in s or BASE + "/news/" in s:
        bi.fail("llms.txt already names a release: its News section is written by the build, from content/news")
    news = (LLMS_HEAD + "\n\n" + f"- [{INDEX_TITLE}]({BASE}{INDEX}): {INDEX_DESC}\n"
            + "".join(f"- [{r['title']}]({BASE}{r['url']}): {r['summary']}\n" for r in releases) + "\n")
    mark = "## Contact\n"
    f.write_text(s.replace(mark, news + mark, 1) if mark in s else s.rstrip("\n") + "\n\n" + news, encoding="utf-8")


def build(out: Path, src: Path, drafts: bool = False, linkedin: str = "") -> int:
    releases = load(src, drafts)
    if not 80 <= len(INDEX_DESC) <= 160:
        bi.fail(f"the news index's description is {len(INDEX_DESC)} characters; a results page shows 80 to 160 whole")
    for r in releases:
        d = out / "news" / r["slug"]
        d.mkdir(parents=True, exist_ok=True)
        (d / "index.html").write_text(render(r, linkedin, releases), encoding="utf-8")
    if releases:        # the index exists only while there is a release to list
        (out / "news" / "index.html").write_text(index(releases, linkedin), encoding="utf-8")
    sm = out / "sitemap.xml"
    if releases and sm.is_file():
        s = sm.read_text(encoding="utf-8")
        add = "".join(f"  <url><loc>{BASE}{u}</loc></url>\n" for u in [INDEX] + [r["url"] for r in releases] if f"<loc>{BASE}{u}</loc>" not in s)
        sm.write_text(s.replace("</urlset>", add + "</urlset>"), encoding="utf-8")
    list_in_llms(out, releases)
    return len(releases)


if __name__ == "__main__":
    ap = argparse.ArgumentParser()
    ap.add_argument("--out", required=True)
    ap.add_argument("--src", default=str(ROOT / "content" / "news"))
    ap.add_argument("--drafts", action="store_true", help="build drafts too, to look at; never used by the publish")
    a = ap.parse_args()
    cfg = ROOT / "content" / "site.json"
    follow = (json.loads(cfg.read_text(encoding="utf-8")) if cfg.is_file() else {}).get("linkedin_url") or ""
    print(f"{build(Path(a.out), Path(a.src), a.drafts, linkedin=follow)} release(s)")
