#!/usr/bin/env python3
"""Keep the relay's copy of the scorer's rubric the same as the page's.

  python3 scripts/relay_rubric.py            # write it into worker/ria-scorer.js
  python3 scripts/relay_rubric.py --check    # exit 1 if the relay's copy is not the page's

Why. The owner, 2026-11-28: "i need/want a way to run firms through the scorer for myself ... a button to score all
sites in a particular campaign". His CRM asks the relay, through a door only it can open, and the relay scores the
site itself. So the relay needs the rubric: the instructions, the categories and their points, which red flags are
serious, and the five ratings. The page (site/tools/website-scorer/index.html) is where the rubric is written and
changed. This copies it from there, so there is one rubric and a score from the CRM is a score from the page.
The Worker is one file pasted into Cloudflare by hand, which is why it is a copy and not an import.
"""
from __future__ import annotations

import json
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
PAGE = ROOT / "site/tools/website-scorer/index.html"
RELAY = ROOT / "worker/ria-scorer.js"
YEAR = "${new Date().getFullYear()}"
BEGIN, END = "// rubric:begin (written by scripts/relay_rubric.py from the scorer's page; do not edit here)", "// rubric:end"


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
    last = lift(tier_src, r'return\s+\{ label:"([^"]+)"[^\n]*\n?$', "the lowest rating").group(1)
    tiers.append({"from": 0, "label": last})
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
    if "--check" in sys.argv[1:]:
        if new != old:
            print("the relay's rubric is not the scorer page's (run scripts/relay_rubric.py, then the relay has to be pasted in again)")
            return 1
        print("ok: the relay's rubric is the scorer page's")
        return 0
    if new != old:
        RELAY.write_text(new, encoding="utf-8")
        print("rewrote worker/ria-scorer.js: merge it and the relay deploys with the new rubric")
    return 0


if __name__ == "__main__":
    sys.exit(main())
