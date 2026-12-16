#!/usr/bin/env python3
"""Keep the relay's copy of the scorer's rubric the same as the page's.

  python3 scripts/relay_rubric.py            # write it into worker/ria-scorer.js (and the page's two legends)
  python3 scripts/relay_rubric.py --check    # exit 1 if the relay's copy, or a legend, is not the page's

Why. The owner, 2026-11-28: "i need/want a way to run firms through the scorer for myself ... a button to score all
sites in a particular campaign". His CRM asks the relay, through a door only it can open, and the relay scores the
site itself. So the relay needs the rubric: the instructions, the categories and their points, which red flags are
serious, and the five ratings. The page (site/tools/website-scorer/index.html) is where the rubric is written and
changed. This copies it from there, so there is one rubric and a score from the CRM is a score from the page.
The Worker is one file pasted into Cloudflare by hand, which is why it is a copy and not an import.

The name of the fifth rating is one constant in the page's script (LOWEST_RATING). The page's two legends are
markup, read by a visitor before any script runs, so each carries a copy of that name between two markers, and
this writes those copies too. Change the constant, run this, and the legends and the relay follow. So does the one
line of worker/README.md that lists the ratings an answer from the owner's door can carry.
"""
from __future__ import annotations

import json
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
PAGE = ROOT / "site/tools/website-scorer/index.html"
RELAY = ROOT / "worker/ria-scorer.js"
NOTES = ROOT / "worker/README.md"
YEAR = "${new Date().getFullYear()}"
BEGIN, END = "// rubric:begin (written by scripts/relay_rubric.py from the scorer's page; do not edit here)", "// rubric:end"
# the fifth rating's name in the page's markup: one copy in each legend, between these two
LOW_BEGIN, LOW_END = "<!--lowest-rating:begin-->", "<!--lowest-rating:end-->"
LEGENDS = 2


def lift(src: str, pattern: str, what: str) -> re.Match:
    m = re.search(pattern, src, re.S)
    if not m:
        raise SystemExit("the scorer's page changed: cannot find " + what)
    return m


def rubric() -> dict:
    src = PAGE.read_text(encoding="utf-8")
    prompt = lift(src, r"askClaude\(`(You are a knowledgeable digital marketing consultant.*?)`, SCORE_ASK\)", "the website instructions").group(1)
    # what the page fills in as it asks: the site, and this year (for the footer-year check). The relay fills both too.
    if prompt.count("${url}") != 1 or "${" in prompt.replace("${url}", "").replace(YEAR, ""):
        raise SystemExit("the website instructions fill in something the relay does not know how to: only ${url} and the year are filled")
    cats = [{"id": i, "max": int(n)} for i, n in re.findall(r'\{ id:"([a-z_]+)",\s+label:"[^"]+",\s+group:"(?:website|contact)", max:(\d+) \}',
            lift(src, r"const WEBSITE_CATS = \[(.*?)\];", "the categories").group(1))]
    kinds = {k: {"label": label, "serious": s == "true"} for k, label, s in re.findall(r'([a-z_]+):\s+\{ label:"([^"]+)",\s+serious:(true|false) \}',
             lift(src, r"const FLAG_KINDS = \{(.*?)\};", "the red flag kinds").group(1))}
    tier_src = lift(src, r"function getTier\(s, max\) \{(.*?)\n\}", "the ratings").group(1)
    tiers = [{"from": int(p), "label": label} for p, label in re.findall(r'if \(pct >= (\d+)\) return \{ label:"([^"]+)"', tier_src)]
    # the fifth is named once, in a constant, and getTier's last line gives that constant
    lift(tier_src, r'return\s+\{ label:LOWEST_RATING,[^\n]*\n?$', "the lowest rating (getTier's last line gives LOWEST_RATING)")
    tiers.append({"from": 0, "label": lowest(src)})
    # the scorer never calls anything a violation, and a rating's name is where a visitor would read it first
    said = [t["label"] for t in tiers if "violation" in t["label"].lower()]
    if said:
        raise SystemExit("a rating must not be named a violation: " + ", ".join(said))
    held = lift(src, r'const HELD_AT = "([^"]+)";', "the rating a serious flag holds a site at").group(1)
    # the checks each category is made of (id, points, steps, the words a visitor reads), LinkedIn's left out:
    # the owner's door scores a website only
    checks = json.loads(lift(src, r"// checks:begin\nconst CHECKS = (\{.*?\});\n// checks:end", "the checks").group(1))
    checks.pop("linkedin_presence", None)
    if len(cats) != 7 or len(kinds) < 6 or len(tiers) != 5 or held not in [t["label"] for t in tiers]:
        raise SystemExit("the scorer's page changed: the rubric read from it is not whole")
    for c in cats:
        if c["id"] != "compliance_red_flags" and sum(x[1] for x in checks.get(c["id"], [])) != c["max"]:
            raise SystemExit("the scorer's page changed: the checks of " + c["id"] + " do not add up to its points")
    return {"prompt": prompt, "cats": cats, "kinds": kinds, "tiers": tiers, "held_at": held, "checks": checks}


def lowest(src: str) -> str:
    """The fifth rating's name: the page's one constant."""
    return lift(src, r'\nconst LOWEST_RATING = "([^"<>&]+)";', "the lowest rating's name (const LOWEST_RATING)").group(1)


def legends(src: str) -> str:
    """The page with the fifth rating's name written into its two legends, from the constant."""
    name = lowest(src)
    spot = re.compile(re.escape(LOW_BEGIN) + r"[^<]*" + re.escape(LOW_END))
    if len(spot.findall(src)) != LEGENDS:
        raise SystemExit("the scorer's page changed: its %d legends each mark where the lowest rating's name goes (%s...%s)" % (LEGENDS, LOW_BEGIN, LOW_END))
    return spot.sub(lambda _: LOW_BEGIN + name + LOW_END, src)


def notes(text: str, tiers: list) -> str:
    """worker/README.md with the ratings an answer can carry listed as the rubric names them."""
    spot = re.compile(r'"rating": "[^"\n]*"')
    if len(spot.findall(text)) != 1:
        raise SystemExit("worker/README.md changed: it lists the ratings an answer can carry on one line (\"rating\": \"...\")")
    return spot.sub(lambda _: '"rating": "' + " | ".join(t["label"] for t in tiers) + '"', text)


def tally() -> str:
    """The page's own arithmetic, word for word, so a score from the owner's door is a score from the page."""
    src = PAGE.read_text(encoding="utf-8")
    return lift(src, r"(// tally:begin[^\n]*\n.*?\n// tally:end)", "the arithmetic").group(1)


def block() -> str:
    return BEGIN + "\nexport const RUBRIC = " + json.dumps(rubric(), ensure_ascii=True, separators=(",", ":")) + ";\n" + tally() + "\n" + END


def main() -> int:
    old = RELAY.read_text(encoding="utf-8")
    if BEGIN not in old or END not in old:
        raise SystemExit("worker/ria-scorer.js has no place for the rubric (its two marker lines)")
    a, b = old.index(BEGIN), old.index(END) + len(END)
    new = old[:a] + block() + old[b:]
    page = PAGE.read_text(encoding="utf-8")
    named = legends(page)
    readme = NOTES.read_text(encoding="utf-8")
    listed = notes(readme, rubric()["tiers"])
    if "--check" in sys.argv[1:]:
        bad = 0
        if named != page:
            print("the scorer page's legends do not name the lowest rating as its LOWEST_RATING does (run scripts/relay_rubric.py)")
            bad = 1
        if listed != readme:
            print("worker/README.md does not list the ratings as the scorer's page names them (run scripts/relay_rubric.py)")
            bad = 1
        if new != old:
            print("the relay's rubric is not the scorer page's (run scripts/relay_rubric.py, then the relay has to be pasted in again)")
            bad = 1
        if not bad:
            print("ok: the relay's rubric is the scorer page's")
        return bad
    if named != page:
        PAGE.write_text(named, encoding="utf-8")
        print("rewrote the legends in site/tools/website-scorer/index.html: the lowest rating is named as LOWEST_RATING names it")
    if listed != readme:
        NOTES.write_text(listed, encoding="utf-8")
        print("rewrote the ratings line in worker/README.md")
    if new != old:
        RELAY.write_text(new, encoding="utf-8")
        print("rewrote worker/ria-scorer.js: merge it and the relay deploys with the new rubric")
    return 0


if __name__ == "__main__":
    sys.exit(main())
