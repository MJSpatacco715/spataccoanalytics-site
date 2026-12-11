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
import hashlib
import json
import re
import sys
from pathlib import Path

import build_insights as bi

ROOT = Path(__file__).resolve().parent.parent
BASE = bi.BASE
FOUNDER = {"@type": "Person", "@id": BASE + "/about/#founder", "name": "Michael J. Spatacco", "jobTitle": "Founder & CEO",
           "url": BASE + "/about/"}
PDF_LIB = "pdf-lib-1.17.1.min.js"   # vendored, MIT; its version is in its name, so a newer one is a new address
STYLE = """<style>
.an-answer{font-size:1.1875rem;line-height:1.6;border-left:3px solid var(--cyan);padding:.25rem 0 .25rem 1.125rem;margin:0 0 2rem}
.an-faq h3{font-family:'DM Sans',sans-serif;font-size:1.0625rem;font-weight:600;margin:1.5rem 0 .375rem}
.an-faq p{margin:0 0 .5rem}
.an-paper{display:grid;grid-template-columns:minmax(0,19rem) minmax(0,1fr);gap:2rem;align-items:start;padding:1.75rem;background:var(--white);border:1px solid var(--navy);border-top:.1875rem solid var(--cyan);scroll-margin-top:6rem}
.an-cover{position:relative;container-type:inline-size;box-shadow:0 .75rem 2rem rgba(0,0,0,.28);border-radius:.25rem;overflow:hidden;line-height:1}
.an-cover img{display:block;width:100%;height:auto}
.an-for{position:absolute;left:10.8%;right:8%;top:72.6%;font-family:'DM Sans',sans-serif;white-space:nowrap}
.an-for span,.an-for b,.an-for i{display:block;overflow:hidden;text-overflow:ellipsis;font-style:normal}
.an-for span{font-size:1.6cqw;font-weight:700;letter-spacing:.34cqw;color:#3DD8D8}
.an-for b{font-size:3.4cqw;font-weight:700;color:#FFFFFF;margin-top:1.5cqw;opacity:.45;transition:opacity .25s}
.an-for i{font-size:2.1cqw;color:#AEB9CC;margin-top:1.3cqw}
.an-paper.named .an-for b{opacity:1}
.an-form h2,.an-done h2{margin:0 0 .5rem;font-size:1.75rem}
.an-form>p,.an-done>p{font-size:1rem;line-height:1.6;margin:0 0 1rem}
.an-form label{display:block;font-size:.875rem;font-weight:600;color:var(--navy);margin:0 0 .875rem}
.an-form label small{font-weight:400;font-size:.875rem;color:var(--slate)}
.an-form input{display:block;width:100%;margin-top:.3125rem;padding:.75rem .875rem;min-height:3rem;font:inherit;font-size:1.0625rem;font-weight:400;color:var(--navy);background:var(--white);border:1px solid var(--navy);border-radius:0}
.an-form input:focus{outline:.125rem solid var(--cyan);outline-offset:.125rem}
.an-form button,.an-again{border:0;cursor:pointer;font-family:inherit;min-height:3rem}
.an-form button[disabled],.an-again[disabled]{opacity:.6;cursor:progress}
.an-note{font-size:.875rem!important;color:var(--slate);margin-top:.875rem!important}
.an-note a,.an-other{color:inherit;text-underline-offset:.1875rem}
.an-said,.an-done-said{min-height:1.5rem;font-size:1rem!important}
.an-said.bad,.an-done-said.bad{font-weight:600}
.an-other{background:none;border:0;padding:0;font:inherit;font-size:.875rem;text-decoration:underline;cursor:pointer;color:var(--slate);margin-top:1rem;display:block}
.an-paper [hidden]{display:none}
@media (max-width:640px){.an-paper{grid-template-columns:1fr;padding:1.25rem;gap:1.25rem}.an-cover{width:100%;max-width:14rem;margin:0 auto}}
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


def paper(b: dict, where: str) -> str:
    """The gate for a paper (site/papers/get.php, site/js/paper.js): the cover, made out to the reader as they type,
    beside the form they know. The PDF is not in the site: it is handed over by the endpoint alone."""
    pid = b.get("id", "")
    for k in ("id", "file", "heading", "text", "button"):
        if not b.get(k):
            bi.fail(f"{where}: a paper block with no {k}")
    if f"'{pid}'" not in (ROOT / "site" / "papers" / "get.php").read_text(encoding="utf-8"):
        bi.fail(f"{where}: papers/get.php does not know the paper {pid}")
    cover = ROOT / "site" / "img" / "papers" / f"{pid}.webp"
    if not cover.is_file() or not re.fullmatch(r"[A-Za-z0-9-]+\.pdf", b["file"]):
        bi.fail(f"{where}: the paper {pid} needs its cover in site/img/papers/ and a plain file name")
    v = lambda f: hashlib.sha1(f.read_bytes()).hexdigest()[:8]
    return f"""<div class="an-paper" id="paper" data-paper="{bi.esc(pid)}" data-file="{bi.esc(b['file'])}" data-lib="/js/vendor/{PDF_LIB}">
  <div class="an-cover" aria-hidden="true">
    <img src="/img/papers/{bi.esc(pid)}.webp?v={v(cover)}" width="1050" height="1424" alt="" loading="lazy">
    <div class="an-for"><span>PREPARED FOR</span><b data-for-name data-empty="Your name"></b><i data-for-firm></i></div>
  </div>
  <div>
    <form class="an-form" novalidate>
      <h2>{bi.esc(b['heading'])}</h2>
      <p>{bi.esc(b['text'])}</p>
      <label>Name<input type="text" name="name" autocomplete="name" maxlength="120" required></label>
      <label>Work email<input type="email" name="email" autocomplete="email" inputmode="email" maxlength="254" required></label>
      <label>Firm <small>(optional)</small><input type="text" name="firm" autocomplete="organization" maxlength="160"></label>
      <input type="text" name="company" tabindex="-1" autocomplete="off" aria-hidden="true" style="position:absolute;left:-624.9375rem;width:1px;height:1px;opacity:0">
      <button class="btn-primary" type="submit">{bi.esc(b['button'])}</button>
      <p class="an-said" role="status" aria-live="polite"></p>
      <p class="an-note">We do not sell or share your details. <a href="/privacy/">Privacy policy</a></p>
      <noscript><p>This form needs JavaScript. You can also ask for the paper through the <a href="/contact/">Contact page</a>.</p></noscript>
    </form>
    <div class="an-done" hidden>
      <h2>{bi.esc(b['heading'])}</h2>
      <p class="an-done-said" role="status" aria-live="polite"></p>
      <button class="btn-primary an-again" type="button" data-again="Download it again" data-back="Download my copy" data-phone="Save my copy" data-phone-again="Save it again">Download my copy</button>
      <p class="an-note">Questions about what you read? <a href="/contact/?utm_source=paper">Start a conversation</a>.</p>
      <button class="an-other" type="button">Not you? Make out a different copy</button>
    </div>
  </div>
</div>
<script src="/js/paper.js?v={v(ROOT / 'site' / 'js' / 'paper.js')}" defer></script>"""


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
    {''.join(paper(b, where) if b.get('type') == 'paper' else bi.block(b, where) for b in p['blocks'])}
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
