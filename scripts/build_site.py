#!/usr/bin/env python3
"""Build the deployable site into dist/.

  build_site.py [--site DIR] [--out DIR] [--posts DIR] [--films DIR] [--news DIR]

1. Copies the main site's managed files (--site, default site/) into --out.
2. Applies site-edits.json (approved copy edits).
3. Builds the Insights pages, the answer pages, the press releases and the film
   lists into --out.
4. Gives every page in the sitemap its breadcrumb, and finishes the sitemap.
"""
from __future__ import annotations

import argparse
import html
import json
import shutil
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent


def fail(msg: str) -> None:
    print(f"build: {msg}", file=sys.stderr)
    sys.exit(1)


def apply_edits(out: Path, edits: list[dict]) -> None:
    for e in edits:
        f = out / e["file"]
        if not f.is_file():
            fail(f"edit target missing: {e['file']}")
        s = f.read_text()
        if e["replace"] in s:
            continue
        if e["find"] not in s:
            fail(f"edit no longer applies to {e['file']} ({e['why']}): neither the old nor the new text is there")
        f.write_text(s.replace(e["find"], e["replace"], 1))


# Breadcrumbs, for search engines: every page in the sitemap but the home page says where it sits (Home, its
# section, itself) as a BreadcrumbList. It goes at the end of the body, never in a head.
CRUMB_NAMES = {"/services/": "Services", "/approach/": "Approach", "/tools/": "Tools", "/about/": "About", "/contact/": "Contact",
               "/faq/": "FAQ", "/privacy/": "Privacy Policy", "/insights/": "Insights", "/news/": "News", "/films/": "Mike's Movie List"}


def breadcrumbs(out: Path) -> int:
    import re as _re
    base = "https://spataccoanalytics.com"
    sm = out / "sitemap.xml"
    urls = _re.findall(r"<loc>" + _re.escape(base) + r"(/[^<]*)</loc>", sm.read_text(encoding="utf-8")) if sm.is_file() else []
    n = 0
    for u in urls:
        f = out / u.strip("/") / "index.html"
        if u == "/" or not f.is_file():
            continue
        s = f.read_text(encoding="utf-8")
        if '"BreadcrumbList"' in s or "</body>" not in s:
            continue
        t = _re.search(r"<title>(.*?)</title>", s, _re.S)
        own = CRUMB_NAMES.get(u) or _re.split(r"\s[|:]\s|: ", html.unescape(t.group(1)).strip())[0] if t else u
        trail, parts = [("Home", "/")], u.strip("/").split("/")
        for i in range(1, len(parts)):
            up = "/" + "/".join(parts[:i]) + "/"
            if up in CRUMB_NAMES and (out / up.strip("/") / "index.html").is_file() and trail[-1][1] != up and CRUMB_NAMES[up] != trail[-1][0]:
                trail.append((CRUMB_NAMES[up], up))
        trail.append((own, u))
        ld = {"@context": "https://schema.org", "@type": "BreadcrumbList",
              "itemListElement": [{"@type": "ListItem", "position": i + 1, "name": nm, "item": base + path} for i, (nm, path) in enumerate(trail)]}
        # a page's name is text here too: it cannot close the script it sits in
        crumbs = json.dumps(ld, separators=(",", ":")).replace("<", "\\u003c").replace(">", "\\u003e")
        f.write_text(s.replace("</body>", '<script type="application/ld+json">' + crumbs + "</script>\n</body>", 1), encoding="utf-8")
        n += 1
    return n


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--site", default=str(ROOT / "site"))
    ap.add_argument("--out", default=str(ROOT / "dist"))
    ap.add_argument("--posts", default=str(ROOT / "content" / "posts"), help="the Insights posts")
    ap.add_argument("--films", default=str(ROOT / "content" / "films"), help="the owner's exported film lists")
    ap.add_argument("--news", default=str(ROOT / "content" / "news"), help="the press releases")
    a = ap.parse_args()

    site, out = Path(a.site), Path(a.out)
    if not (site / "tools" / "index.html").is_file():
        fail(f"{site}/tools/index.html not found (import the live site first, or pass --site reference/live for a preview)")

    if out.exists():
        shutil.rmtree(out)
    shutil.copytree(site, out, ignore=shutil.ignore_patterns("LINKS.txt", ".imported"))
    apply_edits(out, json.loads((ROOT / "site-edits.json").read_text())["edits"])

    import build_insights
    posts = build_insights.build(out, Path(a.posts))
    print(f"built {out}: {posts} insights post(s)")
    import build_answers
    answers = build_answers.build(out, ROOT / "content" / "answers", linkedin=json.loads((ROOT / "content" / "site.json").read_text()).get("linkedin_url") or "")
    if answers:
        print(f"built {out}: {answers} answer page(s)")
    import build_news
    releases = build_news.build(out, Path(a.news), linkedin=json.loads((ROOT / "content" / "site.json").read_text()).get("linkedin_url") or "")
    if releases:
        print(f"built {out}: {releases} press release(s)")
    import build_films
    lists = build_films.build(out, Path(a.site), Path(a.films))
    if lists:
        print(f"built {out}: Mike's movie list, {lists} list(s)")
    print(f"built {out}: breadcrumbs on {breadcrumbs(out)} page(s)")
    import sitemap_finish
    kept, dated = sitemap_finish.finish(out, Path(a.site), Path(a.posts), Path(a.news))
    print(f"built {out}: sitemap lists {kept} page(s), {dated} with the date it last changed")


if __name__ == "__main__":
    main()
