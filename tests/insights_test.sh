#!/usr/bin/env bash
# scripts/build_insights.py: posts become pages, a feed and a homepage teaser;
# drafts stay out; what a post says is text, never markup; a number without a
# source does not build; and with no posts the site is left as it was.
#   bash tests/insights_test.sh
set -uo pipefail
here=$(cd "$(dirname "$0")/.." && pwd)
t=$(mktemp -d); trap 'rm -rf "$t"' EXIT
fails=0; n=0
check() { n=$((n+1)); if eval "$2"; then :; else fails=$((fails+1)); echo "FAIL $1"; fi; }

python3 "$here/scripts/build_site.py" --site "$here/site" --out "$t/none" --posts "$t/no-such-dir" >/dev/null
check "no posts: no insights pages" '[ ! -e "$t/none/insights" ]'
check "no posts: the homepage has no teaser" '! grep -q "in-home" "$t/none/index.html"'

python3 "$here/scripts/build_site.py" --site "$here/site" --out "$t/out" --posts "$here/tests/fixtures/posts" >/dev/null
i="$t/out/insights"
check "a page per published post" '[ -f "$i/sample-practice/index.html" ] && [ -f "$i/sample-sports/index.html" ]'
check "a draft is not published" '[ ! -e "$i/sample-draft" ] && ! grep -q "A draft" "$i/index.html"'
check "the feed lists both, newest first" 'grep -q "A sample sports piece" "$i/index.html" && [ "$(grep -o "sample-[a-z]*/" "$i/index.html" | head -1)" = "sample-sports/" ]'
check "the feed offers the categories in use" 'grep -q "data-show=\"practice\"" "$i/index.html" && grep -q "data-show=\"sports\"" "$i/index.html" && ! grep -q "data-show=\"markets\"" "$i/index.html"'
check "what a post says is text, never markup" 'grep -q "&lt;b&gt;markup&lt;/b&gt;" "$i/sample-practice/index.html" && ! grep -q "<b>markup</b>" "$i/sample-practice/index.html" && grep -q "A sample piece &lt;for&gt; advisors" "$i/sample-practice/index.html"'
check "a statistic carries its source card" 'grep -q "sa-cite-card" "$i/sample-practice/index.html" && grep -q "Source: Test Bureau, 2026" "$i/sample-practice/index.html" && grep -q "https://example.com/source" "$i/sample-practice/index.html"'
check "the homepage shows the advisor piece and not the sports one" 'grep -q "in-home" "$t/out/index.html" && grep -q "sample-practice/" "$t/out/index.html" && ! grep -q "sample-sports/" "$t/out/index.html"'
check "the RSS feed is well-formed and has both" 'python3 -c "import sys,xml.dom.minidom as m; d=m.parse(sys.argv[1]); assert len(d.getElementsByTagName(\"item\"))==2" "$i/feed.xml"'
check "the sitemap gains the section and its posts" 'grep -q "/insights/</loc>" "$t/out/sitemap.xml" && grep -q "/insights/sample-practice/</loc>" "$t/out/sitemap.xml"'
check "LinkedIn words: the custom ones when given, with the link" '[ "$(python3 "$here/scripts/build_insights.py" --posts "$here/tests/fixtures/posts" --linkedin sample-sports | head -1)" = "Custom words for LinkedIn." ] && python3 "$here/scripts/build_insights.py" --posts "$here/tests/fixtures/posts" --linkedin sample-sports | grep -q "https://spataccoanalytics.com/insights/sample-sports/"'
check "LinkedIn words: built from the post otherwise, statistics with their source" 'python3 "$here/scripts/build_insights.py" --posts "$here/tests/fixtures/posts" --linkedin sample-practice | grep -q "12% of made-up things (Test Bureau, 2026)"'

mkdir -p "$t/bad" && printf '%s' '{"title":"x","date":"2026-01-08","category":"practice","summary":"s","blocks":[{"type":"stat","value":"9%","label":"l"}]}' > "$t/bad/2026-01-08-no-source.json"
check "a number without a source does not build" '! python3 "$here/scripts/build_site.py" --site "$here/site" --out "$t/b" --posts "$t/bad" >/dev/null 2>&1'
printf '%s' '{"title":"x","date":"2026-01-08","category":"practice","summary":"s","blocks":[{"type":"link","text":"t","url":"javascript:alert(1)"}]}' > "$t/bad/2026-01-08-no-source.json"
check "a link that is not a web address does not build" '! python3 "$here/scripts/build_site.py" --site "$here/site" --out "$t/b" --posts "$t/bad" >/dev/null 2>&1'

# a post's own picture is its share image, and it has to be there
check "a post with no card shares the site's picture" 'grep -q "og:image\" content=\"https://spataccoanalytics.com/img/social-card.png" "$i/sample-practice/index.html"'
mkdir -p "$t/site" "$t/cardposts" && cp -r "$here/site/." "$t/site/" && mkdir -p "$t/site/img/insights" && cp "$here/site/img/logo-square.png" "$t/site/img/insights/with-card.png"
printf '%s' '{"title":"With a card","date":"2026-01-09","category":"practice","summary":"s","card":"/img/insights/with-card.png","blocks":[{"type":"p","text":"x"}]}' > "$t/cardposts/2026-01-09-with-card.json"
python3 "$here/scripts/build_site.py" --site "$t/site" --out "$t/c" --posts "$t/cardposts" >/dev/null
check "a post's card is its share image" 'grep -q "og:image\" content=\"https://spataccoanalytics.com/img/insights/with-card.png" "$t/c/insights/with-card/index.html"'
rm "$t/site/img/insights/with-card.png"
check "a card that is not there does not build" '! python3 "$here/scripts/build_site.py" --site "$t/site" --out "$t/c2" --posts "$t/cardposts" >/dev/null 2>&1'
printf '%s' '{"title":"x","date":"2026-01-09","category":"practice","summary":"s","card":"https://elsewhere.example/x.png","blocks":[{"type":"p","text":"x"}]}' > "$t/cardposts/2026-01-09-with-card.json"
check "a card from somewhere else does not build" '! python3 "$here/scripts/build_site.py" --site "$t/site" --out "$t/c3" --posts "$t/cardposts" >/dev/null 2>&1'

# the firm's LinkedIn posts (site/data/posts.json): each has a page of its own with its words in full, and the
# Insights page shows the newest piece on its first screen and the rest as cards
python3 "$here/scripts/build_site.py" --site "$here/site" --out "$t/live" >/dev/null
L="$t/live/insights/index.html"
U="$t/live/insights/spatacco-analytics-is-now-on-linkedin/index.html"
check "the Insights page opens on the line that closes the firm's posts, under a slim top" 'grep -q "<h1>Making advisor technology <em>fit the practice.</em></h1>" "$L" && ! grep -rq "What the data says. <em>" "$t/live/insights" && grep -q "<section class=\"page-hero in-top\">" "$L"'
check "the first LinkedIn update has its own page, its words in full and its opening line not said twice" '[ -s "$U" ] && grep -q "<h1>Spatacco Analytics is now on LinkedIn</h1>" "$U" && grep -q "<p>More here soon on what we&#x27;re building and what we&#x27;re seeing in the field.</p>" "$U" && grep -q "<time datetime=\"2026-11-24\">November 24, 2026</time>" "$U" && ! grep -q "<p>Spatacco Analytics is now on LinkedIn.</p>" "$U"'
check "every update is word for word on its own page, has a title, a description that fits, its own address and its picture to share, and is listed for search engines; one that repeats an article gives the article as its address and is not listed" 'python3 - "$here/site/data/posts.json" "$t/live" <<'"'"'PY'"'"'
import html, json, re, sys
rows = json.load(open(sys.argv[1], encoding="utf-8")); d = sys.argv[2]; bad = []
sm = open(d + "/sitemap.xml", encoding="utf-8").read()
for r in rows:
    u = "/insights/" + r["slug"] + "/"
    try: s = open(d + u + "index.html", encoding="utf-8").read()
    except OSError: bad.append(u + " is not built"); continue
    body = re.search(r"<div class=\"in-upd-words\">(.*?)<div class=\"in-end\">", s, re.S).group(1)
    said = [html.unescape(re.sub(r"<br>", "\n", x)) for x in re.findall(r"<p>(.*?)</p>", body, re.S) if "in-link" not in x]
    want = [x.strip() for x in re.split(r"\n\s*\n", r["body"]) if x.strip()]
    tidy = lambda x: re.sub(r"[\s.:!?]+$", "", x).lower()
    if tidy(want[0]) == tidy(r["title"]): want = want[1:]            # that line is the page heading
    if said != want: bad.append(u + " does not say what the post says")
    if "<h1>" + html.escape(r["title"]) + "</h1>" not in s: bad.append(u + " heading")
    desc = html.unescape(re.search(r"<meta name=\"description\" content=\"([^\"]*)\"", s).group(1))
    if not 80 <= len(desc) <= 160: bad.append(u + " description is %d characters" % len(desc))
    twin = "/insights/" + r["article"] + "/" if r.get("article") else ""
    if "<link rel=\"canonical\" href=\"https://spataccoanalytics.com" + (twin or u) + "\">" not in s or "<meta property=\"og:url\" content=\"https://spataccoanalytics.com" + (twin or u) + "\">" not in s: bad.append(u + " canonical")
    if "<title>" + html.escape(r["title"]) + " | Spatacco Analytics</title>" not in s: bad.append(u + " title")
    share = "https://spataccoanalytics.com" + (r["image"] or "/img/social-card.png")
    if "<meta property=\"og:image\" content=\"" + share not in s: bad.append(u + " share picture")
    links = re.findall(r"<a class=\"in-link\" href=\"([^\"]+)\" target=\"_blank\" rel=\"noopener\">View on LinkedIn", s)
    if links != ([r["linkedin_url"]] if r["linkedin_url"] else []): bad.append(u + " LinkedIn link")
    ld = [json.loads(x) for x in re.findall(r"<script type=\"application/ld\+json\">(.*?)</script>", s, re.S)]
    post = [j for j in ld if j.get("@type") == "BlogPosting"]
    listed = "<loc>https://spataccoanalytics.com" + u + "</loc>" in sm
    if "noindex" in s or "posts.json" in s: bad.append(u + " noindex or a fetch")
    if twin:
        # the same words as an article: one address for search engines, which is the article
        if ld or listed or not open(d + twin + "index.html", encoding="utf-8").read().count("\"@type\":\"Article\"") == 1: bad.append(u + " repeats " + twin + " and must leave search engines to it")
        continue
    if len(post) != 1 or post[0]["headline"] != r["title"] or post[0]["datePublished"] != r["date"] or post[0].get("sameAs", "") != r["linkedin_url"] or post[0]["publisher"]["@id"] != "https://spataccoanalytics.com/#organization": bad.append(u + " structured data")
    if not listed: bad.append(u + " is not in the sitemap")
if not any(r.get("article") for r in rows): bad.append("no update names the article that repeats it")
print("\n".join("  " + b for b in bad), end="")
sys.exit(1 if bad else 0)
PY'
check "the Insights page shows the newest piece first, whole, and every other piece as a card that leads to its page; it prints no post in full and fetches nothing" 'python3 - "$here/site/data/posts.json" "$L" <<'"'"'PY'"'"'
import html, json, re, sys
rows = sorted(json.load(open(sys.argv[1], encoding="utf-8")), key=lambda r: r["date"], reverse=True)
s = open(sys.argv[2], encoding="utf-8").read()
lead = re.search(r"<article class=\"in-lead[^\"]*\">(.*?)</article>", s, re.S).group(1)
first = rows[0]; url = "/insights/" + first["slug"] + "/"
ok = "<h2><a href=\"" + url + "\">" + html.escape(first["title"]) + "</a></h2>" in lead and "<a class=\"btn-primary\" href=\"" + url + "\">Read the post</a>" in lead
ok = ok and (not first["image"] or "<img src=\"" + first["image"] + "\"" in lead) and (not first["linkedin_url"] or "href=\"" + first["linkedin_url"] + "\"" in lead)
grid = s[s.index("<div class=\"in-grid\">"):]
tiles = re.findall(r"<a class=\"in-tile\" href=\"(/insights/[a-z0-9-]+/)\" data-category=\"([a-z]+)\">", grid)
ok = ok and [t[0] for t in tiles if t[1] == "update"] == ["/insights/" + r["slug"] + "/" for r in rows[1:]]
ok = ok and ("/insights/most-firms-dont-need-more-software/", "business") in tiles and s.index("class=\"in-lead") < s.index("class=\"in-grid\"")
# a piece with no picture has its title drawn where the picture would be, on the navy of the pictures in both versions
ok = ok and len(re.findall(r"<div class=\"in-tile-cover sa-dark\">", grid)) == sum(1 for r in rows[1:] if not r["image"]) + 1
ok = ok and len(re.findall(r"<img class=\"in-tile-pic\" src=\"/img/posts/[^\"]+\" alt=\"\" width=\"\d+\" height=\"\d+\" loading=\"lazy\">", grid)) == sum(1 for r in rows[1:] if r["image"])
# the opening lines only: the close of a post is on its own page
ok = ok and "More here soon on what we" not in s and "Follow Spatacco Analytics for more" not in s and "posts.json" not in s and "id=\"updates\"" not in s
sys.exit(0 if ok else 1)
PY'
check "the posts file is published where the brief put it, and it is valid JSON, newest first, each row with its slug" 'python3 -c "import json,re,sys; d=json.load(open(sys.argv[1])); assert d and all(set(x)-{\"article\",\"description\"}=={\"date\",\"slug\",\"title\",\"body\",\"image\",\"linkedin_url\"} for x in d) and [x[\"date\"] for x in d]==sorted((x[\"date\"] for x in d), reverse=True) and all(re.fullmatch(r\"[a-z0-9]+(-[a-z0-9]+)*\", x[\"slug\"]) for x in d) and len({x[\"slug\"] for x in d})==len(d)" "$t/live/data/posts.json"'
check "no em dash in the posts file" '! grep -q "—" "$here/site/data/posts.json"'
check "an article page has the slim top and the other pieces under it, and its own words are unchanged" 'A="$t/live/insights/most-firms-dont-need-more-software/index.html"; grep -q "<section class=\"page-hero in-top\">" "$A" && grep -q "<h2 class=\"in-h\">Keep reading</h2>" "$A" && grep -q "<a class=\"in-link\" href=\"/insights/\">All insights" "$A" && ! grep -q "href=\"/insights/most-firms-dont-need-more-software/\" data-category" "$A" && grep -q "<h2 class=\"in-h\">Keep reading</h2>" "$U" && ! grep -q "href=\"/insights/spatacco-analytics-is-now-on-linkedin/\" data-category" "$U"'
up() { rm -rf "$t/us" && mkdir -p "$t/us" && cp -r "$here/site/." "$t/us/" && printf '%s' "$1" > "$t/us/data/posts.json" && python3 "$here/scripts/build_site.py" --site "$t/us" --out "$t/uo" >/dev/null 2>&1; }
check "an update with its LinkedIn address links to it in a new tab, and what it says is text, never markup" 'up "[{\"date\":\"2026-12-02\",\"slug\":\"a-title\",\"title\":\"A <b>title</b>\",\"body\":\"One.\\n\\nTwo <i>x</i>.\",\"image\":\"\",\"linkedin_url\":\"https://www.linkedin.com/posts/example-1\"}]" && P="$t/uo/insights/a-title/index.html" && grep -q "<a class=\"in-link\" href=\"https://www.linkedin.com/posts/example-1\" target=\"_blank\" rel=\"noopener\">View on LinkedIn" "$P" && grep -q "<h1>A &lt;b&gt;title&lt;/b&gt;</h1>" "$P" && grep -q "<p>One.</p><p>Two &lt;i&gt;x&lt;/i&gt;.</p>" "$P" && grep -q "A &lt;b&gt;title&lt;/b&gt;" "$t/uo/insights/index.html" && ! grep -rq "<b>title</b>\|<i>x</i>" "$t/uo/insights"'
check "an em dash, a plain email address, a link that is not LinkedIn, or a picture that is not in /img/posts/ does not build" '! up "[{\"date\":\"2026-12-02\",\"slug\":\"t\",\"title\":\"t\",\"body\":\"a — b\",\"image\":\"\",\"linkedin_url\":\"\"}]" && ! up "[{\"date\":\"2026-12-02\",\"slug\":\"t\",\"title\":\"t\",\"body\":\"write to someone@example.com\",\"image\":\"\",\"linkedin_url\":\"\"}]" && ! up "[{\"date\":\"2026-12-02\",\"slug\":\"t\",\"title\":\"t\",\"body\":\"b\",\"image\":\"\",\"linkedin_url\":\"https://elsewhere.example/x\"}]" && ! up "[{\"date\":\"2026-12-02\",\"slug\":\"t\",\"title\":\"t\",\"body\":\"b\",\"image\":\"/img/posts/not-there.png\",\"linkedin_url\":\"\"}]" && ! up "[{\"date\":\"2026-12-02\",\"slug\":\"t\",\"title\":\"t\",\"body\":\"b\",\"image\":\"https://elsewhere.example/x.png\",\"linkedin_url\":\"\"}]" && up "[{\"date\":\"2026-12-02\",\"slug\":\"t\",\"title\":\"t\",\"body\":\"b\",\"image\":\"\",\"linkedin_url\":\"\"}]"'
check "an update with no slug, a slug that is not an address, another update's slug or an article's does not build: the slug is its address" '! up "[{\"date\":\"2026-12-02\",\"title\":\"t\",\"body\":\"b\",\"image\":\"\",\"linkedin_url\":\"\"}]" && ! up "[{\"date\":\"2026-12-02\",\"slug\":\"Not An Address\",\"title\":\"t\",\"body\":\"b\",\"image\":\"\",\"linkedin_url\":\"\"}]" && ! up "[{\"date\":\"2026-12-02\",\"slug\":\"one\",\"title\":\"t\",\"body\":\"b\",\"image\":\"\",\"linkedin_url\":\"\"},{\"date\":\"2026-12-01\",\"slug\":\"one\",\"title\":\"u\",\"body\":\"b\",\"image\":\"\",\"linkedin_url\":\"\"}]" && ! up "[{\"date\":\"2026-12-02\",\"slug\":\"most-firms-dont-need-more-software\",\"title\":\"t\",\"body\":\"b\",\"image\":\"\",\"linkedin_url\":\"\"}]" && ! up "[{\"date\":\"2026-12-02\",\"slug\":\"feed\",\"title\":\"t\",\"body\":\"b\",\"image\":\"\",\"linkedin_url\":\"\"}]"'
check "an update may name its own description: it is the page's search and share description, and one outside 80 to 160 characters or with an em dash does not build" 'D="An update that names its own description, which is what a search result shows under its title on the page of its own."; up "[{\"date\":\"2026-12-02\",\"slug\":\"described\",\"title\":\"t\",\"body\":\"b\",\"image\":\"\",\"linkedin_url\":\"\",\"description\":\"$D\"}]" && grep -q "<meta name=\"description\" content=\"$D\">" "$t/uo/insights/described/index.html" && grep -q "<meta property=\"og:description\" content=\"$D\">" "$t/uo/insights/described/index.html" && ! up "[{\"date\":\"2026-12-02\",\"slug\":\"described\",\"title\":\"t\",\"body\":\"b\",\"image\":\"\",\"linkedin_url\":\"\",\"description\":\"Too short.\"}]" && ! up "[{\"date\":\"2026-12-02\",\"slug\":\"described\",\"title\":\"t\",\"body\":\"b\",\"image\":\"\",\"linkedin_url\":\"\",\"description\":\"${D%.} — with a dash.\"}]"'
check "an update may name the article that carries the same words: while that article is published its page gives the article as its address and is not listed; otherwise it stands for itself" 'up "[{\"date\":\"2026-12-02\",\"slug\":\"twin\",\"title\":\"t\",\"body\":\"b\",\"image\":\"\",\"linkedin_url\":\"\",\"article\":\"most-firms-dont-need-more-software\"}]" && grep -q "<link rel=\"canonical\" href=\"https://spataccoanalytics.com/insights/most-firms-dont-need-more-software/\">" "$t/uo/insights/twin/index.html" && ! grep -q "/insights/twin/</loc>" "$t/uo/sitemap.xml" && grep -q "href=\"/insights/twin/\"" "$t/uo/insights/index.html" && up "[{\"date\":\"2026-12-02\",\"slug\":\"twin\",\"title\":\"t\",\"body\":\"b\",\"image\":\"\",\"linkedin_url\":\"\",\"article\":\"no-such-article\"}]" && grep -q "<link rel=\"canonical\" href=\"https://spataccoanalytics.com/insights/twin/\">" "$t/uo/insights/twin/index.html" && grep -q "/insights/twin/</loc>" "$t/uo/sitemap.xml" && ! up "[{\"date\":\"2026-12-02\",\"slug\":\"twin\",\"title\":\"t\",\"body\":\"b\",\"image\":\"\",\"linkedin_url\":\"\",\"article\":\"/insights/most-firms-dont-need-more-software/\"}]"'
check "a picture in /img/posts/ is shown on the Insights page and on the post's page, and is what the post shares" 'mkdir -p "$t/us/img/posts" && cp "$here/site/img/logo-square.png" "$t/us/img/posts/p.png" && printf "%s" "[{\"date\":\"2026-12-02\",\"slug\":\"pictured\",\"title\":\"t\",\"body\":\"b\",\"image\":\"/img/posts/p.png\",\"linkedin_url\":\"\"}]" > "$t/us/data/posts.json" && python3 "$here/scripts/build_site.py" --site "$t/us" --out "$t/uo2" >/dev/null && grep -q "<figure class=\"in-upd-pic\"><img src=\"/img/posts/p.png\" alt=\"\" width=\"512\" height=\"512\"></figure>" "$t/uo2/insights/pictured/index.html" && grep -q "og:image\" content=\"https://spataccoanalytics.com/img/posts/p.png\"" "$t/uo2/insights/pictured/index.html" && grep -q "<a class=\"in-lead-pic sa-dark\" href=\"/insights/pictured/\" tabindex=\"-1\" aria-hidden=\"true\"><img src=\"/img/posts/p.png\" alt=\"\" width=\"512\" height=\"512\" fetchpriority=\"high\"></a>" "$t/uo2/insights/index.html"'
check "the opening shown on a card is whole sentences, stops before a list, and a long first sentence is cut at a word" 'python3 - "$here/scripts" <<'"'"'PY'"'"'
import sys
sys.path.insert(0, sys.argv[1])
import build_insights as b
ok = b.opening(["One two. Three four. Five six."], 20) == "One two. Three four."
ok = ok and b.opening(["First.", "Then a list:", "• a\n• b", "After."], 200) == "First."
ok = ok and b.opening(["word " * 60], 40) == ("word " * 7).strip() + "..."
ok = ok and b.same_line("A check:", "A check") and b.same_line("What if?", "what if") and not b.same_line("A check of it", "A check")
ok = ok and b.slug_of("Most firms don\x27t need more software") == "most-firms-dont-need-more-software" and b.slug_of("What if your CRM understood your business?") == "what-if-your-crm-understood-your-business"
sys.exit(0 if ok else 1)
PY'

# Bing is told the page of each update a publish added or changed, then the Insights page; and the sitemap dates
# an update by the last commit that changed what it says, not by the last time the shared file changed
g="$t/hist"; mkdir -p "$g/site/data" "$g/scripts" && cp "$here/scripts/sitemap_finish.py" "$here/scripts/build_insights.py" "$here/scripts/indexnow.py" "$g/scripts/" && cp "$here"/site/*.txt "$g/site/" 2>/dev/null
row() { printf '{"date":"%s","slug":"%s","title":"%s","body":"%s","image":"","linkedin_url":""}' "$1" "$2" "$3" "$4"; }
( cd "$g" && git init -q && git config user.email t@example.com && git config user.name t \
  && printf '[{"date":"2026-01-01","title":"First post","body":"One.","image":"","linkedin_url":""}]' > site/data/posts.json && git add -A && GIT_COMMITTER_DATE="2026-01-01T12:00:00Z" git commit -q -m one --date "2026-01-01T12:00:00Z" \
  && printf '[%s,%s]' "$(row 2026-01-05 second-post "Second post" "Two.")" "$(row 2026-01-01 first-post "First post" "One.")" > site/data/posts.json && git add -A && GIT_COMMITTER_DATE="2026-01-05T12:00:00Z" git commit -q -m two --date "2026-01-05T12:00:00Z" \
  && printf '[%s,%s]' "$(row 2026-01-05 second-post "Second post" "Two, said better.")" "$(row 2026-01-01 first-post "First post" "One.")" > site/data/posts.json && git add -A && GIT_COMMITTER_DATE="2026-01-09T12:00:00Z" git commit -q -m three --date "2026-01-09T12:00:00Z" ) >/dev/null 2>&1
check "an update is dated by the last commit that changed its own words: naming its slug, or another post arriving, does not move it" '[ "$(cd "$g" && python3 -c "
import sys; sys.path.insert(0, \"scripts\")
from pathlib import Path
import sitemap_finish as s
print(s.update_changed(Path(\"site\"), \"first-post\"), s.update_changed(Path(\"site\"), \"second-post\"), s.update_changed(Path(\"site\"), \"no-such-post\"))")" = "2026-01-01 2026-01-09 None" ]'
printf '<urlset><url><loc>https://spataccoanalytics.com/insights/</loc></url><url><loc>https://spataccoanalytics.com/insights/first-post/</loc></url><url><loc>https://spataccoanalytics.com/insights/second-post/</loc></url></urlset>' > "$g/sitemap.xml" && mkdir -p "$g/dist" && mv "$g/sitemap.xml" "$g/dist/"
tell() { (cd "$g" && echo site/data/posts.json | BEFORE="$1" python3 scripts/indexnow.py --site site --dist dist | python3 -c "import json,sys; print(\" \".join(u.replace(\"https://spataccoanalytics.com\", \"\") for u in json.load(sys.stdin)[\"urlList\"]))"); }
check "Bing is told the update a publish changed and then the Insights page; every update when they are all new; the newest when the start is not known" '[ "$(tell "$(cd "$g" && git rev-parse HEAD~1)")" = "/insights/second-post/ /insights/" ] && [ "$(tell "$(cd "$g" && git rev-parse HEAD~2)")" = "/insights/second-post/ /insights/first-post/ /insights/" ] && [ "$(tell "")" = "/insights/second-post/ /insights/" ] && [ "$(tell 0000000000000000000000000000000000000000)" = "/insights/second-post/ /insights/" ] && [[ "$(echo site/data/posts.json | python3 "$here/scripts/indexnow.py" --site "$here/site" --dist "$t/live")" == *"/insights/\"]"* ]]'

echo "$((n - fails))/$n insights checks passed"
[ "$fails" = 0 ]
