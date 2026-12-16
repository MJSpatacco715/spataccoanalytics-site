#!/usr/bin/env bash
# Press releases (scripts/build_news.py): one dated release at /news/<slug>/, on the Insights post page, and /news/,
# which lists the published ones newest first and exists only while there is one. A draft is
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

# --- the repository as it stands. Its one release is a placeholder until its text is approved; the day it is
# published only its own file changes, so what is checked here follows the state that file is in.
real="$here/content/news/advisor-presence-index-launch.json"
python3 "$here/scripts/build_site.py" --site "$here/site" --out "$t/real" >/dev/null 2>&1; realbuilt=$?
check "the site builds with the repository's own releases, to its last step" '[ "$realbuilt" = 0 ] && [ -s "$t/real/index.html" ] && [ -s "$t/real/sitemap.xml" ] && [ -s "$t/real/llms.txt" ]'
check "the launch release is named for its address and carries its campaign" '[ "$(field "$real" campaign)" = "\"presence-index-launch\"" ]'
plain() { ! grep -qiE "[A-Za-z0-9._+-]+@[A-Za-z0-9-]+\.[a-z]{2,}|mailto:" "$@"; }
if [ "$(field "$real" draft)" = true ]; then
  check "while it is a draft it holds its placeholder text" '[ "$(field "$real" blocks)" = "[{\"type\": \"p\", \"text\": \"Release text pending owner approval\"}]" ]'
  check "a draft is not built: there is no page and no /news/ folder" '[ ! -e "$t/real/news" ]'
  check "a draft is not listed: not in the sitemap, not in llms.txt as kept or as built" '! grep -q "/news/" "$t/real/sitemap.xml" "$t/real/llms.txt" "$here/site/llms.txt" "$here/site/sitemap.xml" && ! grep -q "^## News" "$t/real/llms.txt" "$here/site/llms.txt"'
  check "a draft is not announced: its file changing names nothing to IndexNow" '[ -z "$(now "$t/real" content/news/advisor-presence-index-launch.json)" ]'
  check "no page links to a release while none is published" '! grep -rl "href=\"/news/" "$t/real" --include=*.html | grep -q .'
  mkdir -p "$t/look" && cp "$t/real/sitemap.xml" "$t/real/llms.txt" "$t/look/"
  check "a draft can be looked at on request, without touching the site, and one with no day yet shows today" 'news "$t/look" "$here/content/news" --drafts && grep -q "<p>Release text pending owner approval</p>" "$t/look/news/advisor-presence-index-launch/index.html" && grep -q "utm_campaign=presence-index-launch\"" "$t/look/news/advisor-presence-index-launch/index.html" && grep -Eq "<time datetime=\"20[0-9]{2}-[0-9]{2}-[0-9]{2}\">" "$t/look/news/advisor-presence-index-launch/index.html" && [ ! -e "$here/site/news" ]'
else
  q="$t/real/news/advisor-presence-index-launch/index.html"
  check "published, it is built at its own address with the index that lists it, and no placeholder is left on either" '[ -s "$q" ] && [ -s "$t/real/news/index.html" ] && grep -q "href=\"/news/advisor-presence-index-launch/\"" "$t/real/news/index.html" && ! grep -rqi "pending owner approval" "$t/real/news"'
  check "published, it and the index are listed for search engines and for assistants, and the kept llms.txt still names no release" '[ "$(grep -c "<loc>$base/news/advisor-presence-index-launch/</loc>" "$t/real/sitemap.xml")" = 1 ] && [ "$(grep -c "<loc>$base/news/</loc>" "$t/real/sitemap.xml")" = 1 ] && grep -q "^## News$" "$t/real/llms.txt" && grep -q "($base/news/advisor-presence-index-launch/): " "$t/real/llms.txt" && ! grep -q "/news/" "$here/site/llms.txt"'
  check "published, its file changing names its page and then the index to IndexNow" '[ "$(now "$t/real" content/news/advisor-presence-index-launch.json | python3 -c "import json,sys; print(\" \".join(json.load(sys.stdin)[\"urlList\"]))")" = "$base/news/advisor-presence-index-launch/ $base/news/" ]'
  check "published, its links to the scorer carry its campaign, and no email address is spelled out on it or on the index" 'grep -q "utm_source=press&amp;utm_medium=newsroom&amp;utm_campaign=presence-index-launch\"" "$q" && plain "$q" "$t/real/news/index.html"'
fi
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
[ "$(field "$real" draft)" = true ] && check "the placeholder is not published by taking draft out: not without a day, and not while it still says it is pending approval" '! ready noday words && ! ready day placeholder && ! ready noday placeholder'
[ "$(field "$real" draft)" = true ] && check "with a day and the approved words in, taking draft out builds it" 'ready day words && grep -q "<h1>An approved headline</h1>" "$t/rdyout/news/advisor-presence-index-launch/index.html" && ! grep -qi "pending owner approval" "$t/rdyout/news/advisor-presence-index-launch/index.html"'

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
cat > "$t/src/older-release.json" <<'J'
{"title": "An older release",
 "date": "2026-11-03",
 "summary": "An older release used by the tests, so that the order of the index and the row of other releases can be read.",
 "campaign": "older-campaign",
 "blocks": [{"type": "p", "text": "The older release says this."}]}
J
python3 "$here/scripts/build_site.py" --site "$here/site" --out "$t/out" --news "$t/src" >/dev/null 2>&1; built=$?
x="$t/out/news/index.html"
check "the whole site builds with releases published, to its last step" '[ "$built" = 0 ] && [ -s "$t/out/index.html" ]'
p="$t/out/news/sample-release/index.html"
check "a published release is built at its own address, and a draft beside it is not" '[ -s "$p" ] && [ -s "$t/out/news/older-release/index.html" ] && [ ! -e "$t/out/news/held-release" ]'
check "it is the Insights post page: the same menu in the same order, the slim top, the article, the theme and the source scripts" '[ "$(grep -A6 "<div class=\"nav-links\">" "$p" | grep -o "href=\"[^\"]*\"" | tr "\n" " ")" = "href=\"/services/\" href=\"/approach/\" href=\"/tools/\" href=\"/about/\" href=\"/contact/\" " ] && grep -q "<html lang=\"en\" class=\"sa-scale\">" "$p" && grep -q "<section class=\"page-hero in-top\">" "$p" && grep -q "<section class=\"section-light in-body\">" "$p" && grep -q "<article class=\"in-post\">" "$p" && grep -q "sa_theme" "$p" && grep -q "/js/theme.js?v=" "$p" && grep -q "/js/source.js?v=" "$p" && grep -q "/css/insights.css?v=" "$p"'
check "it opens on its tag, which leads back to the index, its headline and the day it was released" 'grep -q "<div class=\"page-hero-tag\"><a href=\"/news/\">News</a> &middot; Press release</div>" "$p" && grep -q "<h1>A sample &lt;release&gt; &amp; more</h1>" "$p" && [ "$(grep -c "<h1" "$p")" = 1 ] && grep -q "<time datetime=\"2026-12-17\">December 17, 2026</time> &middot; Bala Cynwyd, PA</p>" "$p"'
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
# /news/: the releases that are published, newest first, on the Insights page's own layout
index() { python3 - "$x" <<'PY'
import html, re, sys
s = open(sys.argv[1], encoding="utf-8").read()
def need(ok, what):
    if not ok:
        sys.exit(what)
need(re.search(r"<title>Press Releases and News \| Spatacco Analytics</title>", s), "its title")
d = re.search(r'<meta name="description" content="([^"]*)"', s)
need(d and 80 <= len(html.unescape(d.group(1))) <= 160, "a description of 80 to 160 characters")
need('<link rel="canonical" href="https://spataccoanalytics.com/news/">' in s, "its own address as canonical")
need("noindex" not in s, "nothing keeping it out of search")
need(s.count("<h1") == 1 and "<h1>Press releases</h1>" in s, "one headline")
body = s[s.index('<div class="in-feed">'):s.index("</section>", s.index('<div class="in-feed">'))]
links = re.findall(r'href="(/news/[^"]+)"', body)
need(links == ["/news/sample-release/", "/news/sample-release/", "/news/older-release/"], "the newest whole across the top, then the older one, and no draft: %r" % (links,))
need("A sample &lt;release&gt; &amp; more" in body and "<release>" not in body, "a headline is text, never markup")
need('<time class="in-date" datetime="2026-12-17">December 17, 2026</time>' in body and "Read the release</a>" in body, "the newest with its day and its way in")
need("An older release" in body and 'datetime="2026-11-03"' in body and "An older release used by the tests" in body, "the older one with its day and summary")
need("held" not in body.lower(), "the draft is on it")
need(re.search(r'<div class="nav-links">', s) and "/js/theme.js" in s and "/js/source.js" in s, "the site's menu and scripts")
print("ok")
PY
}
check "/news/ lists the published releases newest first, each with its day and summary, and never a draft" '[ -s "$x" ] && [ "$(index 2>&1)" = ok ]'
# The media contact: the founder, the phone, and one link. The page holds no address: the link goes to the Contact
# page and carries the two classes the site's shared script fills in a visitor's browser.
printf 'write to a.person@example.com\n' > "$t/spelled.txt"; printf '<a href="mailto:">x</a>\n' > "$t/opens.txt"
check "a release ends on its media contact: the founder, the phone to call or text, and a link to the Contact page" 'grep -q "<strong>Media contact:</strong> <a class=\"in-link\" href=\"/about/\">Michael J. Spatacco</a>, Founder &amp; CEO. Call or text <a class=\"in-link\" href=\"tel:+14842781697\">484 278 1697</a>, or <a class=\"in-link sa-email-link sa-email-display\" href=\"/contact/?utm_source=press\">send a message</a>.</p>" "$p"'
check "no email address is spelled out on a release page or on the index, in view or in their code" 'plain "$p" "$t/out/news/older-release/index.html" "$x" && ! plain "$t/spelled.txt" && ! plain "$t/opens.txt"'
check "the address is put together in the browser by the shared script the page loads, from two parts held apart" 'grep -q "<script src=\"/js/shared.js\"></script>" "$p" && grep -q "querySelectorAll(.\.sa-email-link.)" "$here/site/js/shared.js" && grep -q "querySelectorAll(.\.sa-email-display.)" "$here/site/js/shared.js" && grep -qE "var u = .[^@ ]+., d = .[^@ ]+.;" "$here/site/js/shared.js" && ! grep -qiE "[A-Za-z0-9._+-]+@[A-Za-z0-9-]+\.[a-z]{2,}" "$here/site/js/shared.js"'
check "a release offers the other releases under it, and the way back to all of them" 'grep -q "<h2 class=\"in-h\">More releases</h2>" "$p" && grep -q "href=\"/news/older-release/\"" "$p" && ! grep -q "href=\"/news/sample-release/\"" "$p" && ! grep -q "held-release" "$p" && [ "$(grep -o "href=\"/news/\"" "$p" | wc -l)" -ge 2 ]'
if node -e "require('playwright')" 2>/dev/null; then
  seen=$(node -e '
    const { chromium } = require("playwright"); const http = require("http"), fs = require("fs"), path = require("path");
    const root = process.argv[1];
    const srv = http.createServer((q, r) => { let f = decodeURIComponent(q.url.split("?")[0]); if (f.endsWith("/")) f += "index.html";
      fs.readFile(path.join(root, f), (e, b) => { if (e) { r.writeHead(404); r.end(); return; } r.writeHead(200, { "content-type": f.endsWith(".js") ? "text/javascript" : f.endsWith(".css") ? "text/css" : "text/html" }); r.end(b); }); });
    srv.listen(0, "127.0.0.1", async () => {
      const base = "http://127.0.0.1:" + srv.address().port; const b = await chromium.launch(); const out = [];
      for (const js of [true, false]) {
        const c = await b.newContext({ javaScriptEnabled: js }); const p = await c.newPage();
        await p.goto(base + "/news/sample-release/", { waitUntil: "load" });
        const a = p.locator("a.sa-email-link"); const href = await a.getAttribute("href"), text = (await a.textContent()).trim();
        out.push(js ? (/^mailto:[^@\s]+@[^@\s]+\.[a-z]+$/.test(href) && href === "mailto:" + text ? "script:address" : "script:no") : (href === "/contact/?utm_source=press" && text === "send a message" ? "plain:contact" : "plain:no"));
        await c.close();
      }
      await b.close(); srv.close(); console.log(out.join(" "));
    });' "$t/out" 2>/dev/null | tail -1)
  check "in a browser the media contact reads as the firm's address and opens a message to it, and without script it is the way to the Contact page ($seen)" '[ "$seen" = "script:address plain:contact" ]'
fi
check "each release and the index are listed for search engines once, and the draft is not" '[ "$(grep -c "<loc>$base/news/sample-release/</loc>" "$t/out/sitemap.xml")" = 1 ] && [ "$(grep -c "<loc>$base/news/older-release/</loc>" "$t/out/sitemap.xml")" = 1 ] && [ "$(grep -c "<loc>$base/news/</loc>" "$t/out/sitemap.xml")" = 1 ] && ! grep -q "held-release" "$t/out/sitemap.xml"'
crumb() { python3 - "$1" <<'PY'
import json, re, sys
l = [json.loads(x) for x in re.findall(r'<script type="application/ld\+json">(.*?)</script>', open(sys.argv[1], encoding="utf-8").read(), re.S)]
b = [x for x in l if x.get("@type") == "BreadcrumbList"]
print(" > ".join(i["name"] + " " + i["item"].replace("https://spataccoanalytics.com", "") for i in b[0]["itemListElement"]) if len(b) == 1 else "no: %r" % (b,))
PY
}
check "a release has its breadcrumb, Home, News and then itself, and the index has Home and News" '[ "$(crumb "$p" 2>&1)" = "Home / > News /news/ > A sample <release> & more /news/sample-release/" ] && [ "$(crumb "$x" 2>&1)" = "Home / > News /news/" ]'
llms() { python3 - "$t/out/llms.txt" <<'PY'
import sys
s = open(sys.argv[1], encoding="utf-8").read()
a, b = s.index("## News\n"), s.index("## Contact\n")
rows = [l for l in s[a:b].split("\n") if l.startswith("- ")]
want = ["- [Press Releases and News](https://spataccoanalytics.com/news/): ",
        "- [A sample <release> & more](https://spataccoanalytics.com/news/sample-release/): A sample release used by the tests, long enough to be shown whole on a results page by a search engine.",
        "- [An older release](https://spataccoanalytics.com/news/older-release/): An older release used by the tests, so that the order of the index and the row of other releases can be read."]
ok = s.count("## News\n") == 1 and a < b and len(rows) == 3 and rows[0].startswith(want[0]) and 80 <= len(rows[0]) - len(want[0]) <= 160 and rows[1:] == want[1:] and "held" not in s
print("ok" if ok else "no: %r" % (rows,))
PY
}
check "the built llms.txt names the index and each release under News, above Contact, newest first; the draft is not there and the kept file names no release" '[ "$(llms 2>&1)" = ok ] && ! grep -q "/news/" "$here/site/llms.txt"'
check "a release's file changing names its page and then the index to IndexNow, and the draft's names nothing, not even the index" '[ "$(now "$t/out" content/news/sample-release.json | python3 -c "import json,sys; print(\" \".join(json.load(sys.stdin)[\"urlList\"]))")" = "$base/news/sample-release/ $base/news/" ] && [ -z "$(now "$t/out" content/news/held-release.json)" ]'
dated() { (cd "$here/scripts" && python3 - "$here" "$t/src" <<'PY'
import sys
from pathlib import Path
import sitemap_finish as s
here, src = Path(sys.argv[1]), Path(sys.argv[2])
site, posts = here / "site", here / "content" / "posts"
ok = s.sources("/news/advisor-presence-index-launch/", site, posts) == [here / "content" / "news" / "advisor-presence-index-launch.json"]
ok = ok and s.sources("/news/sample-release/", site, posts, src) == [src / "sample-release.json"]
ok = ok and s.sources("/news/no-such-release/", site, posts) == []
ok = ok and s.sources("/news/", site, posts, src) == [src / "older-release.json", src / "sample-release.json"]     # the draft beside them is not one
own = here / "content" / "news" / "advisor-presence-index-launch.json"
ok = ok and s.sources("/news/", site, posts) == ([] if s.draft(own) else [own])                                   # the repository's own: on the index once published
ok = ok and s.changed(here, src / "sample-release.json") is None                                                    # a file outside the repository has no history
print("ok" if ok else "no")
PY
) }
check "the sitemap dates a release by its own file and the index by the published releases, and a file outside the repository stops nothing" '[ "$(dated 2>&1)" = ok ]'

# --- a release whose words changed after it went out
mkdir -p "$t/upd" "$t/updout"
sed 's/"date": "2026-12-17"/"date": "2026-12-17", "updated": "2026-12-19"/' "$t/src/sample-release.json" > "$t/upd/sample-release.json"
check "a release changed after the day it went out says so, on the page and to search engines" 'news "$t/updout" "$t/upd" && grep -q "Bala Cynwyd, PA &middot; Updated <time datetime=\"2026-12-19\">December 19, 2026</time></p>" "$t/updout/news/sample-release/index.html" && [ "$(ld "$t/updout/news/sample-release/index.html" 2026-12-19 2>&1)" = ok ]'

# --- what does not build. `bad` changes the sample by one sed script and expects the builder to refuse it.
bad() { rm -rf "$t/bad" "$t/badout"; mkdir -p "$t/bad"; sed "$1" "$t/src/sample-release.json" > "$t/bad/${2:-sample-release}.json"; ! news "$t/badout" "$t/bad"; }
check "the sample itself builds by the same path, so a refusal below is for its own reason" '! bad "s/^$//"'
check "an em dash does not build" 'bad "s/A first paragraph\./A first paragraph \xe2\x80\x94 with a dash./"'
check "a plain email address does not build" 'bad "s/A first paragraph\./Write to someone@example.com./"'
check "a link that would open a message to an address does not build either" 'bad "s#\"url\": \"/services/\"#\"url\": \"mailto:someone\"#"'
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
