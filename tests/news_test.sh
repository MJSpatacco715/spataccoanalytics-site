#!/usr/bin/env bash
# Press releases (scripts/build_news.py): one dated release at /news/<slug>/, on the Insights post page. A draft is
# not built, listed or announced, and taking "draft" out is the whole of publishing one. The page gives search
# engines NewsArticle data with the firm as author, its links to the scorer carry the release's tags, what a release
# says is text and never markup, and a release that breaks a rule of the site does not build.
#   bash tests/news_test.sh
set -uo pipefail
here=$(cd "$(dirname "$0")/.." && pwd)
t=$(mktemp -d); trap 'rm -rf "$t"' EXIT
fails=0; n=0
check() { n=$((n+1)); if eval "$2"; then :; else fails=$((fails+1)); echo "FAIL $1"; fi; }
news() { (cd "$here/scripts" && python3 build_news.py --out "$1" --src "$2" ${3:-}) >/dev/null 2>&1; }
field() { python3 -c "import json,sys; print(json.dumps(json.load(open(sys.argv[1], encoding='utf-8')).get(sys.argv[2])))" "$1" "$2"; }
now() { printf '%s\n' "$2" | python3 "$here/scripts/indexnow.py" --site "$here/site" --dist "$1"; }
base="https://spataccoanalytics.com"

# --- the repository as it stands: one release, and it is a draft
real="$here/content/news/advisor-presence-index-launch.json"
check "the launch release is in the repository as a draft, named for its address, with its placeholder text and no day yet" '[ "$(field "$real" draft)" = true ] && [ "$(field "$real" campaign)" = "\"presence-index-launch\"" ] && [ "$(field "$real" blocks)" = "[{\"type\": \"p\", \"text\": \"Release text pending owner approval\"}]" ] && [ "$(field "$real" date)" = null ]'
python3 "$here/scripts/build_site.py" --site "$here/site" --out "$t/real" >/dev/null 2>&1
check "the site builds with it" '[ -s "$t/real/index.html" ] && [ -s "$t/real/sitemap.xml" ] && [ -s "$t/real/llms.txt" ]'
check "a draft is not built: there is no page and no /news/ folder" '[ ! -e "$t/real/news" ]'
check "a draft is not listed: not in the sitemap, not in llms.txt as kept or as built" '! grep -q "/news/" "$t/real/sitemap.xml" "$t/real/llms.txt" "$here/site/llms.txt" "$here/site/sitemap.xml" && ! grep -q "^## News" "$t/real/llms.txt" "$here/site/llms.txt"'
check "a draft is not announced: its file changing names nothing to IndexNow" '[ -z "$(now "$t/real" content/news/advisor-presence-index-launch.json)" ]'
check "no page links to a release while none is published" '! grep -rl "href=\"/news/" "$t/real" --include=*.html | grep -q .'
mkdir -p "$t/look" && cp "$t/real/sitemap.xml" "$t/real/llms.txt" "$t/look/"
check "a draft can be looked at on request, without touching the site, and one with no day yet shows today" 'news "$t/look" "$here/content/news" --drafts && grep -q "<p>Release text pending owner approval</p>" "$t/look/news/advisor-presence-index-launch/index.html" && grep -q "utm_campaign=presence-index-launch\"" "$t/look/news/advisor-presence-index-launch/index.html" && grep -Eq "<time datetime=\"20[0-9]{2}-[0-9]{2}-[0-9]{2}\">" "$t/look/news/advisor-presence-index-launch/index.html" && [ ! -e "$here/site/news" ]'
# Taking "draft" out of the placeholder must not publish it. `ready` writes a copy of the repository's draft with
# "draft" taken out and the changes named: a day, and the placeholder words replaced or left in.
ready() { rm -rf "$t/rdy" "$t/rdyout"; mkdir -p "$t/rdy"; python3 - "$real" "$t/rdy/advisor-presence-index-launch.json" "$1" "$2" <<'PY'
import json, sys
d = json.load(open(sys.argv[1], encoding="utf-8"))
del d["draft"]
if sys.argv[3] == "day":
    d["date"] = "2026-12-17"
if sys.argv[4] == "words":
    d["title"] = "An approved headline"
    d["summary"] = "An approved summary, long enough to be shown whole on a results page by a search engine today."
    d["blocks"] = [{"type": "p", "text": "The approved text."}]
json.dump(d, open(sys.argv[2], "w", encoding="utf-8"))
PY
news "$t/rdyout" "$t/rdy"; }
check "the placeholder is not published by taking draft out: not without a day, and not while it still says it is pending approval" '! ready noday words && ! ready day placeholder && ! ready noday placeholder'
check "with a day and the approved words in, taking draft out builds it" 'ready day words && grep -q "<h1>An approved headline</h1>" "$t/rdyout/news/advisor-presence-index-launch/index.html" && ! grep -qi "pending owner approval" "$t/rdyout/news/advisor-presence-index-launch/index.html"'

# --- a published release, and a draft beside it
mkdir -p "$t/src"
cat > "$t/src/sample-release.json" <<'J'
{"title": "A sample <release> & more",
 "date": "2026-12-17",
 "summary": "A sample release used by the tests, long enough to be shown whole on a results page by a search engine.",
 "campaign": "sample-campaign",
 "blocks": [
  {"type": "p", "text": "A first paragraph. It carries <b>markup</b> that must stay text."},
  {"type": "quote", "text": "A quotation.", "by": "A Person, Title"},
  {"type": "stat", "value": "9%", "label": "of something.", "source": {"name": "Test Bureau", "year": "2026", "finding": "9% of something.", "url": "https://example.com/source"}},
  {"type": "link", "text": "Score one person", "url": "/tools/website-scorer/?mode=individual&utm_source=old&utm_medium=old"},
  {"type": "link", "text": "Score a firm", "url": "https://spataccoanalytics.com/tools/website-scorer"},
  {"type": "link", "text": "See services", "url": "/services/"}
 ]}
J
sed 's/"title": "A sample <release> & more"/"title": "A release held back", "draft": true/' "$t/src/sample-release.json" > "$t/src/held-release.json"
python3 "$here/scripts/build_site.py" --site "$here/site" --out "$t/out" --news "$t/src" >/dev/null 2>&1
p="$t/out/news/sample-release/index.html"
check "a published release is built at its own address, a draft beside it is not, and there is no /news/ index page" '[ -s "$p" ] && [ ! -e "$t/out/news/held-release" ] && [ ! -e "$t/out/news/index.html" ]'
check "it is the Insights post page: the same menu in the same order, the slim top, the article, the theme and the source scripts" '[ "$(grep -A6 "<div class=\"nav-links\">" "$p" | grep -o "href=\"[^\"]*\"" | tr "\n" " ")" = "href=\"/services/\" href=\"/approach/\" href=\"/tools/\" href=\"/about/\" href=\"/contact/\" " ] && grep -q "<html lang=\"en\" class=\"sa-scale\">" "$p" && grep -q "<section class=\"page-hero in-top\">" "$p" && grep -q "<section class=\"section-light in-body\">" "$p" && grep -q "<article class=\"in-post\">" "$p" && grep -q "sa_theme" "$p" && grep -q "/js/theme.js?v=" "$p" && grep -q "/js/source.js?v=" "$p" && grep -q "/css/insights.css?v=" "$p"'
check "it opens on its tag, its headline and the day it was released" 'grep -q "<div class=\"page-hero-tag\">Press release</div>" "$p" && grep -q "<h1>A sample &lt;release&gt; &amp; more</h1>" "$p" && [ "$(grep -c "<h1" "$p")" = 1 ] && grep -q "<time datetime=\"2026-12-17\">December 17, 2026</time> &middot; Bala Cynwyd, PA</p>" "$p"'
check "its head says what it is: a title, a description of 80 to 160 characters, its own address, and nothing keeping it out of search" 'grep -q "<title>A sample &lt;release&gt; &amp; more | Spatacco Analytics</title>" "$p" && grep -q "<meta name=\"description\" content=\"A sample release used by the tests, long enough to be shown whole on a results page by a search engine.\">" "$p" && grep -q "<link rel=\"canonical\" href=\"$base/news/sample-release/\">" "$p" && grep -q "<meta property=\"og:url\" content=\"$base/news/sample-release/\">" "$p" && ! grep -qi "noindex" "$p"'
ld() { python3 - "$1" "$2" <<'PY'
import json, re, sys
s = open(sys.argv[1], encoding="utf-8").read()
l = [json.loads(x) for x in re.findall(r'<script type="application/ld\+json">(.*?)</script>', s, re.S)]
a = [x for x in l if x.get("@type") == "NewsArticle"]
if len(a) != 1:
    sys.exit("not one NewsArticle")
a = a[0]
want = {"headline": "A sample <release> & more", "datePublished": "2026-12-17", "dateModified": sys.argv[2],
        "mainEntityOfPage": "https://spataccoanalytics.com/news/sample-release/", "url": "https://spataccoanalytics.com/news/sample-release/"}
for k, v in want.items():
    if a.get(k) != v:
        sys.exit(k + " is " + repr(a.get(k)))
who = a.get("author") or {}
if who.get("@type") != "Organization" or who.get("@id") != "https://spataccoanalytics.com/#organization" or who.get("name") != "Spatacco Analytics":
    sys.exit("the author is not the firm")
if (a.get("publisher") or {}).get("@id") != "https://spataccoanalytics.com/#organization":
    sys.exit("the publisher is not the firm")
if not str(a.get("image", "")).startswith("https://spataccoanalytics.com/img/") or not 80 <= len(a.get("description", "")) <= 160:
    sys.exit("no picture or no description")
if "</script" in json.dumps(a) or "<release>" in re.findall(r'<script type="application/ld\+json">(.*?)</script>', s, re.S)[0]:
    sys.exit("a headline could close the script it sits in")
print("ok")
PY
}
check "search engines are given NewsArticle data: the headline, the day published, the firm as author and publisher" '[ "$(ld "$p" 2026-12-17 2>&1)" = ok ]'
tool() { python3 - "$1" "$2" <<'PY'
import html, re, sys
from urllib.parse import parse_qsl, urlsplit
s = open(sys.argv[1], encoding="utf-8").read()
art = s[s.index("<article"):s.index("</article>")]
hrefs = [html.unescape(h) for h in re.findall(r'href="([^"]+)"', art)]
links = [h for h in hrefs if "website-scorer" in h]
if len(links) != 3:
    sys.exit("expected the two links in the release and the closing button, found %d" % len(links))
for h in links:
    u = urlsplit(h)
    if u.netloc or u.path != "/tools/website-scorer/":
        sys.exit("not the scorer by its own path: " + h)
    if [(k, v) for k, v in parse_qsl(u.query) if k.startswith("utm_")] != [("utm_source", "press"), ("utm_medium", "newsroom"), ("utm_campaign", sys.argv[2])]:
        sys.exit("not the release's tags, once each: " + h)
if sum(("mode", "individual") in parse_qsl(urlsplit(h).query) for h in links) != 1 or sum(("scope", "website") in parse_qsl(urlsplit(h).query) for h in links) != 1:
    sys.exit("a link lost what else it carried")
if "&utm_" in art.replace("&amp;utm_", ""):
    sys.exit("an ampersand is not written as &amp;")
if any(urlsplit(h).path.rstrip("/") in ("/presence-index", "/score") for h in hrefs):
    sys.exit("a link to a printed forwarding address")
if "/services/" not in hrefs or not any(h.startswith("/contact/?utm_source=press") for h in hrefs):
    sys.exit("another link was changed, or the closing link to Contact is gone")
print("ok")
PY
}
check "every link from the release to the scorer carries its tags (press, newsroom, its campaign) and keeps what else it carried" '[ "$(tool "$p" sample-campaign 2>&1)" = ok ]'
check "what a release says is text, never markup" 'grep -q "It carries &lt;b&gt;markup&lt;/b&gt; that must stay text." "$p" && ! grep -q "<b>markup</b>" "$p"'
check "a statistic carries its source card" 'grep -q "sa-cite-card" "$p" && grep -q "Source: Test Bureau, 2026" "$p" && grep -q "href=\"https://example.com/source\"" "$p"'
check "it is listed for search engines once, and the draft is not" '[ "$(grep -c "<loc>$base/news/sample-release/</loc>" "$t/out/sitemap.xml")" = 1 ] && ! grep -q "held-release" "$t/out/sitemap.xml"'
crumb() { python3 - "$1" <<'PY'
import json, re, sys
l = [json.loads(x) for x in re.findall(r'<script type="application/ld\+json">(.*?)</script>', open(sys.argv[1], encoding="utf-8").read(), re.S)]
b = [x for x in l if x.get("@type") == "BreadcrumbList"]
print("ok" if len(b) == 1 and [(i["name"], i["item"]) for i in b[0]["itemListElement"]] == [("Home", "https://spataccoanalytics.com/"), ("A sample <release> & more", "https://spataccoanalytics.com/news/sample-release/")] else "no: %r" % (b,))
PY
}
check "it has its breadcrumb, Home and then itself, since there is no /news/ page between" '[ "$(crumb "$p" 2>&1)" = ok ]'
check "the built llms.txt names it under News, above Contact, by its own title and summary; the draft is not there and the kept file names no release" 'grep -qxF -- "- [A sample <release> & more]($base/news/sample-release/): A sample release used by the tests, long enough to be shown whole on a results page by a search engine." "$t/out/llms.txt" && [ "$(grep -c "^## News$" "$t/out/llms.txt")" = 1 ] && [ "$(grep -n "^## News$" "$t/out/llms.txt" | cut -d: -f1)" -lt "$(grep -n "^## Contact$" "$t/out/llms.txt" | cut -d: -f1)" ] && ! grep -q "held-release" "$t/out/llms.txt" && ! grep -q "/news/" "$here/site/llms.txt"'
check "its file changing names its page to IndexNow, and the draft's names nothing" '[ "$(now "$t/out" content/news/sample-release.json | python3 -c "import json,sys; print(\" \".join(json.load(sys.stdin)[\"urlList\"]))")" = "$base/news/sample-release/" ] && [ -z "$(now "$t/out" content/news/held-release.json)" ]'
dated() { (cd "$here/scripts" && python3 - "$here" "$t/src" <<'PY'
import sys
from pathlib import Path
import sitemap_finish as s
here, src = Path(sys.argv[1]), Path(sys.argv[2])
site, posts = here / "site", here / "content" / "posts"
ok = s.sources("/news/advisor-presence-index-launch/", site, posts) == [here / "content" / "news" / "advisor-presence-index-launch.json"]
ok = ok and s.sources("/news/sample-release/", site, posts, src) == [src / "sample-release.json"]
ok = ok and s.sources("/news/no-such-release/", site, posts) == []
print("ok" if ok else "no")
PY
) }
check "the sitemap dates a release by its own file" '[ "$(dated 2>&1)" = ok ]'

# --- a release whose words changed after it went out
mkdir -p "$t/upd" "$t/updout"
sed 's/"date": "2026-12-17"/"date": "2026-12-17", "updated": "2026-12-19"/' "$t/src/sample-release.json" > "$t/upd/sample-release.json"
check "a release changed after the day it went out says so, on the page and to search engines" 'news "$t/updout" "$t/upd" && grep -q "Bala Cynwyd, PA &middot; Updated <time datetime=\"2026-12-19\">December 19, 2026</time></p>" "$t/updout/news/sample-release/index.html" && [ "$(ld "$t/updout/news/sample-release/index.html" 2026-12-19 2>&1)" = ok ]'

# --- what does not build. `bad` changes the sample by one sed script and expects the builder to refuse it.
bad() { rm -rf "$t/bad" "$t/badout"; mkdir -p "$t/bad"; sed "$1" "$t/src/sample-release.json" > "$t/bad/${2:-sample-release}.json"; ! news "$t/badout" "$t/bad"; }
check "the sample itself builds by the same path, so a refusal below is for its own reason" '! bad "s/^$//"'
check "an em dash does not build" 'bad "s/A first paragraph\./A first paragraph \xe2\x80\x94 with a dash./"'
check "a plain email address does not build" 'bad "s/A first paragraph\./Write to someone@example.com./"'
check "a description too short for a results page does not build" 'bad "s/\"summary\": \"[^\"]*\"/\"summary\": \"Too short.\"/"'
check "a release with no campaign, or one that is not a plain tag value, does not build" 'bad "s/ \"campaign\": \"sample-campaign\",//" && bad "s/\"campaign\": \"sample-campaign\"/\"campaign\": \"Sample Campaign\"/"'
check "a release with no day does not build" 'bad "s/ \"date\": \"2026-12-17\",//"'
check "a day that is not a date does not build, nor an update dated before the release" 'bad "s/\"date\": \"2026-12-17\"/\"date\": \"2026-13-45\"/" && bad "s/\"date\": \"2026-12-17\"/\"date\": \"2026-12-17\", \"updated\": \"2026-12-01\"/"'
check "a number without a source does not build" 'bad "s/\"source\": {[^}]*}/\"source\": {\"name\": \"Test Bureau\"}/"'
check "a link to a printed forwarding address does not build: the scorer is linked by its own address" 'bad "s#\"url\": \"/services/\"#\"url\": \"/presence-index\"#" && bad "s#\"url\": \"/services/\"#\"url\": \"https://spataccoanalytics.com/score/\"#"'
check "a link that is not a web address does not build" 'bad "s#\"url\": \"/services/\"#\"url\": \"javascript:alert(1)\"#"'
check "a file not named for an address does not build" 'bad "s/^$//" "Not_A_Slug"'
mkdir -p "$t/dr" "$t/drout"
sed 's/A first paragraph\./A first paragraph \xe2\x80\x94 with a dash./' "$t/src/held-release.json" > "$t/dr/held-release.json"
check "a draft that breaks a rule cannot stop a publish, and is refused once it is asked for" 'news "$t/drout" "$t/dr" && [ ! -e "$t/drout/news" ] && ! news "$t/drout" "$t/dr" --drafts'
mkdir -p "$t/hand" && printf '# x\n\n## News\n\n- hand written\n\n## Contact\n' > "$t/hand/llms.txt"
check "a News section written into llms.txt by hand is refused: the build writes it" '! news "$t/hand" "$t/src"'

# --- where it is wired in
check "the build, the sitemap dates and IndexNow know the page type, and this test runs in CI and before a push" 'grep -q "build_news.build(out, Path(a.news)" "$here/scripts/build_site.py" && grep -q "/news/" "$here/scripts/sitemap_finish.py" && grep -q "content/news/" "$here/scripts/indexnow.py" && grep -q "bash tests/news_test.sh" "$here/.github/workflows/ci.yml" && grep -q "^bash tests/news_test.sh$" "$here/CLAUDE.md"'
# A release page is on this site, so a link from it to the scorer is an inside link to site/js/source.js: only the
# two forwarding addresses count as outside. The builder's notes on what the tags record rest on this.
check "the visitor-source script still counts only the two forwarding addresses as outside, as the builder's notes say" 'grep -qF "FORWARDS = /^\/(score|presence-index)\/?\$/" "$here/site/js/source.js" && grep -q "via: inside ? own.source" "$here/site/js/source.js"'

if [ "$fails" = 0 ]; then echo "$n/$n news checks passed"; else echo "$fails of $n news checks failed"; exit 1; fi
