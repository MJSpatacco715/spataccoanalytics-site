#!/usr/bin/env bash
# Answer pages (scripts/build_answers.py): a draft is never built; a published page opens on its answer, shows when
# it was updated, carries its questions for search engines, and is listed with the firm's pages.
set -u
here="$(cd "$(dirname "$0")/.." && pwd)"; t="$(mktemp -d)"; trap 'rm -rf "$t"' EXIT
n=0; fails=0
check() { n=$((n+1)); if eval "$2" >/dev/null 2>&1; then :; else fails=$((fails+1)); echo "FAIL $1"; fi; }
mkdir -p "$t/src" "$t/out"
printf '<?xml version="1.0"?>\n<urlset>\n</urlset>\n' > "$t/out/sitemap.xml"
cat > "$t/src/sample.json" <<'J'
{"path":"/services/sample-answer/","title":"A Sample Answer","question":"What is a sample answer?","tag":"Sample",
 "summary":"A sample answer page used by the tests, long enough to be shown whole on a results page by a search engine.",
 "answer":"It is a page that answers one question. Michael J. Spatacco wrote the rule for it.","updated":"2026-12-11",
 "blocks":[{"type":"h","text":"More"},{"type":"p","text":"A paragraph."}],"faq":[{"q":"Is it real?","a":"No."}]}
J
sed 's#"/services/sample-answer/"#"/services/held-back/"#; s#"updated"#"draft":true,"updated"#' "$t/src/sample.json" > "$t/src/held.json"
run() { (cd "$here/scripts" && python3 build_answers.py --out "$1" --src "$2" ${3:-}); }
check "the builder runs" 'run "$t/out" "$t/src"'
p="$t/out/services/sample-answer/index.html"
check "a published page is built at its own address and a draft is not" '[ -s "$p" ] && [ ! -e "$t/out/services/held-back" ]'
check "it opens on the question, then the answer, before anything else in the article" 'python3 - "$p" <<'"'"'PY'"'"'
import sys; s = open(sys.argv[1]).read()
a = s.index("<h1>What is a sample answer?</h1>"); b = s.index("class=\"an-answer\">It is a page that answers one question."); c = s.index("<h2>More</h2>")
sys.exit(0 if a < b < c and s.index("<article") < b else 1)
PY'
check "it shows when it was updated and who wrote it" 'grep -q "Updated December 11, 2026 &middot; By <a href=\"/about/\"[^>]*>Michael J. Spatacco</a>" "$p"'
check "search engines get the page, its date, its author and its questions" 'python3 - "$p" <<'"'"'PY'"'"'
import json, re, sys
l = [json.loads(x) for x in re.findall(r"<script type=\"application/ld\+json\">(.*?)</script>", open(sys.argv[1]).read(), re.S)]
w = [x for x in l if x.get("@type") == "WebPage"][0]; f = [x for x in l if x.get("@type") == "FAQPage"][0]
ok = w["dateModified"] == "2026-12-11" and w["author"]["@id"].endswith("/about/#founder") and f["mainEntity"][0]["name"] == "Is it real?" and f["mainEntity"][0]["acceptedAnswer"]["text"] == "No."
sys.exit(0 if ok else 1)
PY'
check "the questions are on the page too, and it has its own title, description and canonical address" 'grep -q "<h3>Is it real?</h3><p>No.</p>" "$p" && grep -q "<title>A Sample Answer | Spatacco Analytics</title>" "$p" && grep -q "<link rel=\"canonical\" href=\"https://spataccoanalytics.com/services/sample-answer/\">" "$p"'
check "it closes on the Contact page, not the scorer, and gives no plain email address" 'grep -q "href=\"/contact/?utm_source=answers\"" "$p" && ! grep -q "website-scorer" "$p" && ! grep -q "mailto:" "$p"'
check "it is listed for search engines, once, and the draft is not" '[ "$(grep -c "/services/sample-answer/</loc>" "$t/out/sitemap.xml")" = 1 ] && ! grep -q held-back "$t/out/sitemap.xml"'
check "a draft can be looked at on request" 'mkdir -p "$t/look" && run "$t/look" "$t/src" --drafts && [ -s "$t/look/services/held-back/index.html" ]'
bad() { mkdir -p "$t/bad"; rm -f "$t/bad/"*; sed "$1" "$t/src/sample.json" > "$t/bad/x.json"; ! run "$t/badout" "$t/bad"; }
check "an em dash does not build" 'bad "s/A paragraph\./A paragraph \xe2\x80\x94 with a dash./"'
check "a plain email address does not build" 'bad "s/A paragraph\./Write to someone@example.com./"'
check "an answer of one sentence, or of five, does not build" 'bad "s/ Michael J. Spatacco wrote the rule for it\.//" && bad "s/wrote the rule for it\./wrote it. One. Two. Three./"'
check "a description too short for a results page does not build" 'bad "s/\"summary\":\"[^\"]*\"/\"summary\":\"Too short.\"/"'
if [ "$fails" -eq 0 ]; then echo "$n/$n answer checks passed"; else echo "$fails of $n answer checks failed"; exit 1; fi
