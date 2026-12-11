#!/usr/bin/env python3
"""Answer pages: one question an advisor asks, one address, the answer first.

The owner, 2026-12-11, after AI assistants named the firm only when asked for it by name: "Add answer pages, one
URL each, opening with a 2 to 3 sentence direct answer, FAQ schema and a visible updated date", three to start,
"Build the template first and send me the copy for approval before publishing."

A page is one JSON file in content/answers/:

  {"path": "/services/ai-visibility-audit/",      where it is published; ends in a slash
   "title": "AI Visibility Audit for RIAs",        the search title (the firm's name is added)
   "question": "What is an AI visibility audit for an RIA?",   the headline
   "tag": "Website & AI Audit",                    the small line over the headline
   "summary": "80 to 160 characters: the search and share description.",
   "answer": "Two or three sentences that answer the question outright.",
   "updated": "2026-12-11",                        shown on the page; change it when the words change
   "blocks": [...],                                the same blocks an Insights post takes (p, h, list, link, stat, quote)
   "faq": [{"q": "...", "a": "..."}],              shown on the page and given to search engines as FAQPage
   "draft": true}                                  a draft is not built, linked or listed

Nothing here is published until its file loses "draft": the wording is the owner's to approve. A draft can be
looked at with `python3 scripts/build_answers.py --out /tmp/x --drafts`, which never touches the site.

The rules a page is held to: no em dash, no plain email address, a figure about the market only inside a `stat`
block with its source, and the closing link goes to the Contact page (the scorer is not put forward while its hold stands).
"""
from __future__ import annotations

import argparse
import json
import re
import sys
from pathlib import Path

import build_insights as bi

ROOT = Path(__file__).resolve().parent.parent
BASE = bi.BASE
FOUNDER = {"@type": "Person", "@id": BASE + "/about/#founder", "name": "Michael J. Spatacco", "jobTitle": "Founder & CEO",
           "url": BASE + "/about/"}
STYLE = """<style>
.an-answer{font-size:1.1875rem;line-height:1.6;border-left:3px solid var(--cyan);padding:.25rem 0 .25rem 1.125rem;margin:0 0 2rem}
.an-faq h3{font-family:'DM Sans',sans-serif;font-size:1.0625rem;font-weight:600;margin:1.5rem 0 .375rem}
.an-faq p{margin:0 0 .5rem}
</style>"""


def load(src: Path, drafts: bool = False) -> list[dict]:
    pages = []
    for f in sorted(src.glob("*.json")) if src.is_dir() else []:
        raw = f.read_text(encoding="utf-8")
        p = json.loads(raw)
        if p.get("draft") and not drafts:
            continue
        for k in ("path", "title", "question", "tag", "summary", "answer", "updated", "blocks", "faq"):
            if not p.get(k):
                bi.fail(f"{f.name}: no {k}")
        if not re.fullmatch(r"/[a-z0-9/-]+/", p["path"]):
            bi.fail(f"{f.name}: path must be lower-case words between slashes")
        if not re.fullmatch(r"20\d\d-\d\d-\d\d", p["updated"]):
            bi.fail(f"{f.name}: updated must be a date, YYYY-MM-DD")
        if not 80 <= len(p["summary"]) <= 160:
            bi.fail(f"{f.name}: summary is {len(p['summary'])} characters; a results page shows 80 to 160 whole")
        if chr(8212) in raw or "&mdash;" in raw:
            bi.fail(f"{f.name}: an em dash")
        if re.search(r"[\w.+-]+@[\w-]+\.[a-z]{2,}", raw):
            bi.fail(f"{f.name}: a plain email address")
        if not 2 <= len(re.findall(r"(?<!\b[A-Z])[.?!](?:\s|$)", p["answer"])) <= 3:
            bi.fail(f"{f.name}: the answer is two or three sentences")
        p["file"] = f
        pages.append(p)
    return pages


def render(p: dict, linkedin: str) -> str:
    where = p["file"].name
    faq = "".join(f"<h3>{bi.esc(x['q'])}</h3><p>{bi.esc(x['a'])}</p>" for x in p["faq"])
    ld = [{"@context": "https://schema.org", "@type": "WebPage", "@id": BASE + p["path"] + "#webpage", "url": BASE + p["path"],
           "name": p["question"], "description": p["summary"], "dateModified": p["updated"],
           "isPartOf": {"@id": BASE + "/#website"}, "about": {"@id": BASE + "/#organization"}, "author": FOUNDER,
           "publisher": {"@id": BASE + "/#organization"}},
          {"@context": "https://schema.org", "@type": "FAQPage",
           "mainEntity": [{"@type": "Question", "name": x["q"], "acceptedAnswer": {"@type": "Answer", "text": x["a"]}} for x in p["faq"]]}]
    head = STYLE + "".join('<script type="application/ld+json">' + json.dumps(x, separators=(",", ":"), ensure_ascii=False) + "</script>" for x in ld)
    body = f"""<section class="page-hero">
  <div class="page-hero-inner">
    <div class="page-hero-tag">{bi.esc(p['tag'])}</div>
    <h1>{bi.esc(p['question'])}</h1>
    <p class="page-hero-sub">Updated {bi.long_date(p['updated'])} &middot; By <a href="/about/" style="color:inherit">Michael J. Spatacco</a></p>
  </div>
</section>
<section class="section-light">
  <article class="in-post">
    <p class="an-answer">{bi.esc(p['answer'])}</p>
    {''.join(bi.block(b, where) for b in p['blocks'])}
    <div class="an-faq"><h2>Common questions</h2>{faq}</div>
    <div class="in-end">
      <p>Spatacco Analytics builds and fixes the digital front office of independent advisory firms: websites, CRM, and data. Based in Bala Cynwyd, PA.</p>
      <p><a class="btn-primary" href="/contact/?utm_source=answers">Start a conversation</a> <a class="in-link" href="/services/?utm_source=answers">See services &rarr;</a></p>
    </div>
  </article>
</section>"""
    return bi.shell(p["title"], p["summary"], p["path"], body, linkedin, extra_head=head)


def build(out: Path, src: Path, drafts: bool = False, linkedin: str = "") -> int:
    pages = load(src, drafts)
    for p in pages:
        d = out / p["path"].strip("/")
        d.mkdir(parents=True, exist_ok=True)
        (d / "index.html").write_text(render(p, linkedin), encoding="utf-8")
    sm = out / "sitemap.xml"
    if pages and sm.is_file():
        s = sm.read_text(encoding="utf-8")
        add = "".join(f"  <url><loc>{BASE}{p['path']}</loc></url>\n" for p in pages if f"<loc>{BASE}{p['path']}</loc>" not in s)
        sm.write_text(s.replace("</urlset>", add + "</urlset>"), encoding="utf-8")
    return len(pages)


if __name__ == "__main__":
    ap = argparse.ArgumentParser()
    ap.add_argument("--out", required=True)
    ap.add_argument("--src", default=str(ROOT / "content" / "answers"))
    ap.add_argument("--drafts", action="store_true", help="build drafts too, to look at; never used by the publish")
    a = ap.parse_args()
    print(f"{build(Path(a.out), Path(a.src), a.drafts)} answer page(s)")
