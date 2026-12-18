#!/usr/bin/env python3
"""The sitemap search engines are given: the firm's pages, each with the day it last changed.

The owner, 2026-12-11, after twelve questions put to four AI assistants named the firm only when asked for it by
name: "Trim sitemap.xml to the 12 core pages with lastmod", then "generated, lastmod from git history, hobby pages
out of the sitemap but still indexed". So this runs last in the build, on the list every earlier step worked from:

- A page under UNLISTED (the film lists, the sports tools, the two explainers, the card evaluator) is taken off the
  list. Nothing else about it changes: it is still built, still linked from the Tools page, still has its
  breadcrumb, and is NOT marked noindex. It is only no longer put forward as what the firm is about.
- Every page left gets <lastmod>, the day of the last commit that changed its own source file. A commit that only
  changed a `?v=` on a shared stylesheet or script is passed over: the page did not change, and a date that moves
  when nothing did is a date a search engine learns to ignore.
- A checkout without its history (a shallow clone) cannot say when anything changed, so there no date is written at
  all. No date is better than a wrong one. The publish checks out the whole history and fails if a date is missing.

A page added to the site is listed by adding it to site/sitemap.xml as before; a page that should be built and
linked but not put forward goes in UNLISTED.
"""
from __future__ import annotations

import functools
import json
import re
import subprocess
from pathlib import Path

BASE = "https://spataccoanalytics.com"
UNLISTED = ("/films/", "/tools/afi-tracker/", "/tools/oscar-tracker/", "/tools/card-evaluator/",
            "/tools/cricket-explainer/", "/tools/curling-explainer/", "/tools/football/")
VERSION = re.compile(r"\?v=[0-9a-f]{6,12}")


def git(repo: Path, *args: str) -> str:
    r = subprocess.run(["git", "-C", str(repo), *args], capture_output=True, text=True)
    return r.stdout if r.returncode == 0 else ""


def has_history(repo: Path) -> bool:
    return git(repo, "rev-parse", "--is-inside-work-tree").strip() == "true" and \
        git(repo, "rev-parse", "--is-shallow-repository").strip() == "false"


def changed(repo: Path, f: Path) -> str | None:
    """The day of the last commit that changed f by more than an asset's version."""
    repo = Path(git(repo, "rev-parse", "--show-toplevel").strip())
    try:
        rel = str(f.resolve().relative_to(repo))
    except ValueError:      # a file outside the repository has no history here (a test's fixture, a preview's sample)
        return None
    for line in git(repo, "log", "--format=%H %cs", "--", rel).splitlines():
        sha, day = line.split()
        diff = git(repo, "show", "--format=", "-U0", sha, "--", rel)
        gone = sorted(VERSION.sub("", x[1:]) for x in diff.splitlines() if x.startswith("-") and not x.startswith("---"))
        came = sorted(VERSION.sub("", x[1:]) for x in diff.splitlines() if x.startswith("+") and not x.startswith("+++"))
        if gone != came:
            return day
    return None


@functools.lru_cache(maxsize=None)
def _updates_at(repo: str, sha: str, rel: str) -> dict:
    """The LinkedIn updates in the posts file as one commit left it: slug -> what the post says."""
    from build_insights import slug_of      # a row from before rows named their slug is found by its title
    try:
        rows = json.loads(git(Path(repo), "show", f"{sha}:{rel}") or "[]")
    except ValueError:
        return {}
    said = ("date", "title", "body", "image", "linkedin_url", "description")
    return {str(r.get("slug") or slug_of(r.get("title", ""))): json.dumps([r.get(k) or "" for k in said])
            for r in rows if isinstance(r, dict)} if isinstance(rows, list) else {}


def update_changed(site: Path, slug: str) -> str | None:
    """The day of the last commit that changed what one LinkedIn update says. The updates share one file, so the
    day that file last changed would move every update's date whenever a new one was added."""
    f = site / "data" / "posts.json"
    if not f.is_file():
        return None
    repo = Path(git(site, "rev-parse", "--show-toplevel").strip())
    rel = str(f.resolve().relative_to(repo))
    log = [line.split() for line in git(repo, "log", "--format=%H %cs", "--", rel).splitlines()]
    for i, (sha, day) in enumerate(log):
        now = _updates_at(str(repo), sha, rel).get(slug)
        before = _updates_at(str(repo), log[i + 1][0], rel).get(slug) if i + 1 < len(log) else None
        if now is not None and now != before:
            return day
    return None


def draft(f: Path) -> bool:
    """Whether a content file is a draft (or cannot be read): a draft is on no page, so its change is no page's."""
    try:
        return bool(json.loads(f.read_text(encoding="utf-8")).get("draft"))
    except (OSError, ValueError, AttributeError):
        return True


def sources(u: str, site: Path, posts: Path, news: Path | None = None) -> list[Path]:
    """The files whose change is a change to the page at u."""
    releases = news or site.parent / "content" / "news"
    if u == "/news/":       # the index of press releases: every release that is published (a draft is not on it)
        return [p for p in sorted(releases.glob("*.json")) if not draft(p)]
    m = re.fullmatch(r"/news/([^/]+)/", u)
    if m:       # a press release is built from its own file, named for its address (scripts/build_news.py)
        return [p for p in [releases / (m.group(1) + ".json")] if p.is_file()]
    if u == "/insights/":
        return [p for p in [site / "data" / "posts.json", *sorted(posts.glob("*.json"))] if p.is_file()]
    m = re.fullmatch(r"/insights/([^/]+)/", u)
    if m:       # an article is built from its own file; a LinkedIn update has none (finish() dates it by its row)
        return [p for p in posts.glob("*.json") if re.fullmatch(r"\d{4}-\d{2}-\d{2}-" + re.escape(m.group(1)), p.stem)]
    import json as _json
    for a in sorted((site.parent / "content" / "answers").glob("*.json")):   # an answer page is built from its own file
        if _json.loads(a.read_text(encoding="utf-8")).get("path") == u:
            return [a]
    f = site / u.strip("/") / "index.html"
    return [f] if f.is_file() else [g for g in [site / u.strip("/") / "index.php"] if g.is_file()]


def finish(out: Path, site: Path, posts: Path, news: Path | None = None) -> tuple[int, int]:
    sm = out / "sitemap.xml"
    if not sm.is_file():
        return 0, 0
    urls = re.findall(r"<loc>" + re.escape(BASE) + r"(/[^<]*)</loc>", sm.read_text(encoding="utf-8"))
    keep = [u for u in dict.fromkeys(urls) if not u.startswith(UNLISTED)]
    known = has_history(site)
    rows, dated = [], 0
    for u in keep:
        files = sources(u, site, posts, news)
        days = [d for d in (changed(site, f) for f in files) if d] if known else []
        own = re.fullmatch(r"/insights/([^/]+)/", u)
        if known and own and not files:         # not an article's file: a LinkedIn update, one row of the posts file
            days = [d for d in [update_changed(site, own.group(1))] if d]
        if days:
            dated += 1
            rows.append(f"  <url><loc>{BASE}{u}</loc><lastmod>{max(days)}</lastmod></url>\n")
        else:
            rows.append(f"  <url><loc>{BASE}{u}</loc></url>\n")
    sm.write_text('<?xml version="1.0" encoding="UTF-8"?>\n<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9">\n'
                  + "".join(rows) + "</urlset>\n", encoding="utf-8")
    return len(keep), dated
