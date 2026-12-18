#!/usr/bin/env bash
# How a visitor arrived at the scorer, and what is kept of it.
#   /presence-index        the press address: forwards to the scorer with the release's tags (site/.htaccess,
#                          and site/presence-index/index.html should that rule not be applied)
#   site/js/source.js      the first outside source of a browser session, which a link inside the site never replaces
#   site/score/run.php     every load of the scorer's page, once, as an "arrive" line in sa-leads/scorer-arrivals.jsonl
#   site/score/feed.php    hands arrivals and the new fields to the CRM as they were kept
# Nothing leaves the machine: a stand-in for sendmail records what PHP hands it, and the relay is stood in for.
#   bash tests/arrive_test.sh
set -uo pipefail
here=$(cd "$(dirname "$0")/.." && pwd)
t=$(mktemp -d)
pid=; apid=
cleanup() { [ -n "$pid" ] && kill "$pid" 2>/dev/null; [ -n "$apid" ] && { kill "$(cat "$t/ap/pid" 2>/dev/null)" 2>/dev/null; kill "$apid" 2>/dev/null; }; rm -rf "$t"; }
trap cleanup EXIT

port=18751
base=http://127.0.0.1:$port
root="$t/home/public_html"
mkdir -p "$root" "$t/out"
cp -r "$here/site/." "$root/"
# the forwarding pages name the live host: here they go to this copy
sed -i "s#https://spataccoanalytics.com/#$base/#g" "$root/presence-index/index.html" "$root/score/index.html"
cat > "$t/fake-sendmail" <<EOF
#!/usr/bin/env bash
f=\$(mktemp "$t/out/msg.XXXXXX")
{ printf 'ARGS: %s\n' "\$*"; cat; } > "\$f"
EOF
chmod +x "$t/fake-sendmail"
printf '{"token":"%s"}' "feed-token-for-this-test-only-0001" > "$t/home/sa-scorer.json"
php -d sendmail_path="$t/fake-sendmail -t -i" -S 127.0.0.1:$port -t "$root" >/dev/null 2>&1 & pid=$!
url=$base/score/run.php
for i in $(seq 1 50); do curl -s -o /dev/null "$url" && break; sleep 0.1; done
kept="$t/home/sa-leads"
arr="$kept/scorer-arrivals.jsonl"; runs="$kept/scorer-runs.jsonl"; leads="$kept/scorer.jsonl"

fails=0; n=0
check() { n=$((n+1)); if eval "$2"; then :; else fails=$((fails+1)); echo "FAIL $1"; fi; }
post() {  # post BODY [curl args] -> sets CODE, BODY
  local b="$1"; shift
  BODY=$(curl -s -o - -w '\n%{http_code}' -X POST -H 'Content-Type: application/json' "$@" --data-binary "$b" "${URL:-$url}")
  CODE=${BODY##*$'\n'}; BODY=${BODY%$'\n'*}
}
count() { [ -f "$1" ] && wc -l < "$1" | tr -d ' ' || echo 0; }
mails() { find "$t/out" -name 'msg.*' | wc -l | tr -d ' '; }
field() { php -r '$e = json_decode((string)(array_slice(file($argv[1]), -1)[0] ?? ""), true); $v = $e[$argv[2]] ?? "(none)"; echo is_string($v) ? $v : json_encode($v);' "$1" "$2"; }
forget() { rm -f "$kept"/runs-*.txt "$kept"/rate-*.txt "$kept"/arrive-*.txt "$kept"/feed-*.txt; }
run=0123456789abcdef01234567
chrome='Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0.0.0 Safari/537.36'
phone='Mozilla/5.0 (iPhone; CPU iPhone OS 18_1 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.1 Mobile/15E148 Safari/604.1'

# --- the press address
target='https://spataccoanalytics.com/tools/website-scorer/?utm_source=press&utm_medium=release&utm_campaign=presence-index-launch'
check "the forward is answered by the site's rules, with its three tags, and marked never to be kept" 'grep -qF "RewriteRule ^presence-index/?\$ $target [R=302,NE,L,E=SA_FORWARD:1]" "$here/site/.htaccess" && grep -qF "Header always set Cache-Control \"no-store\" env=SA_FORWARD" "$here/site/.htaccess"'
check "the page behind it forwards the same way, and is kept out of search" 'f="$here/site/presence-index/index.html"; grep -q "<meta name=\"robots\" content=\"noindex\">" "$f" && [ "$(grep -c "tools/website-scorer/?utm_source=press&amp;utm_medium=release&amp;utm_campaign=presence-index-launch\"" "$f")" = 2 ] && grep -q "location.replace" "$f"'
check "each tag is lower-case letters, digits and hyphens" 'for v in press release presence-index-launch; do [[ "$v" =~ ^[a-z0-9-]+$ ]] || exit 1; done'
check "the address is in no sitemap, no menu and no link on any page" '! grep -q "presence-index" "$here/site/sitemap.xml" && ! grep -q "presence-index" "$here/site/llms.txt" "$here/site/robots.txt" && ! grep -rlE "(href|url)=\"[^\"]*presence-index" "$here/site" "$here/scripts" --include=*.html --include=*.php --include=*.py | grep -v "site/presence-index/index.html" | grep -q .'
check "the scorer's own address is unchanged" 'grep -q "<link rel=\"canonical\" href=\"https://spataccoanalytics.com/tools/website-scorer/\">" "$here/site/tools/website-scorer/index.html"'

# With Apache at hand, the rule itself is asked: both spellings, the whole address back, never kept.
ap=$(command -v apache2 || command -v httpd || true)
mods=; for d in /usr/lib/apache2/modules /usr/lib64/httpd/modules /usr/lib/httpd/modules; do [ -f "$d/mod_rewrite.so" ] && mods=$d; done
if [ -n "$ap" ] && [ -n "$mods" ]; then
  mkdir -p "$t/ap"
  cat > "$t/ap/httpd.conf" <<EOF
ServerRoot "$t/ap"
PidFile "$t/ap/pid"
ErrorLog "$t/ap/error.log"
Listen 127.0.0.1:18752
ServerName localhost
LoadModule mpm_prefork_module $mods/mod_mpm_prefork.so
LoadModule authz_core_module $mods/mod_authz_core.so
LoadModule dir_module $mods/mod_dir.so
LoadModule mime_module $mods/mod_mime.so
LoadModule rewrite_module $mods/mod_rewrite.so
LoadModule headers_module $mods/mod_headers.so
TypesConfig /dev/null
DocumentRoot "$here/site"
<Directory "$here/site">
  AllowOverride All
  Require all granted
</Directory>
EOF
  # in a session of its own: when Apache stops it signals its whole process group, which would be this script
  setsid "$ap" -f "$t/ap/httpd.conf" -DFOREGROUND >/dev/null 2>&1 & apid=$!
  for i in $(seq 1 50); do curl -s -o /dev/null http://127.0.0.1:18752/ && break; sleep 0.1; done
  if curl -s -o /dev/null http://127.0.0.1:18752/; then
    for p in presence-index presence-index/ 'presence-index?x=1'; do
      h=$(curl -s -D - -o /dev/null "http://127.0.0.1:18752/$p" | tr -d '\r')
      check "/$p answers 302 to the tagged scorer address, whole" 'echo "$h" | grep -q "^HTTP/1.1 302" && echo "$h" | grep -qxF "Location: $target"'
      check "/$p is marked never to be kept, and kept out of search" 'echo "$h" | grep -qi "^Cache-Control: no-store" && echo "$h" | grep -qi "^X-Robots-Tag: noindex"'
    done
    h=$(curl -s -D - -o /dev/null "http://127.0.0.1:18752/tools/website-scorer/" | tr -d '\r')
    check "an ordinary page is not marked that way" 'echo "$h" | grep -q "^HTTP/1.1 200" && ! echo "$h" | grep -qi "no-store"'
  else
    echo "  (Apache would not start here: the rule is held by its text alone)"
  fi
  kill "$(cat "$t/ap/pid" 2>/dev/null)" 2>/dev/null; kill "$apid" 2>/dev/null; apid=
else
  echo "  (no Apache here: the rule is held by its text alone)"
fi

# --- an arrival
post '{"kind":"arrive","run":"'$run'","utm_source":"press","utm_medium":"release","utm_campaign":"presence-index-launch","via":"","referrer":"https://www.Advisor-News.example/2026/12/story?id=4#top","landing":"/tools/website-scorer/"}' -A "$chrome"
check "an arrival is accepted" '[ "$CODE" = 200 ] && [[ "$BODY" == *"\"ok\":true"* ]]'
check "and kept as one line, apart from the runs" '[ "$(count "$arr")" = 1 ] && [ "$(count "$runs")" = 0 ]'
check "with its run, its three tags and the first page" '[ "$(field "$arr" kind)" = arrive ] && [ "$(field "$arr" run)" = "'$run'" ] && [ "$(field "$arr" utm_source)" = press ] && [ "$(field "$arr" utm_medium)" = release ] && [ "$(field "$arr" utm_campaign)" = presence-index-launch ] && [ "$(field "$arr" landing)" = /tools/website-scorer/ ]'
check "the referring site is its host and nothing more" '[ "$(field "$arr" referrer)" = advisor-news.example ] && ! grep -q "story\|2026/12\|id=4" "$arr"'
check "the device is judged as the card's page judges it: a browser on a computer" '[ "$(field "$arr" ua_type)" = desktop ]'
check "it has an id and a time, as every line the feed hands over has" 'php -r '"'"'$e = json_decode((string)file($argv[1])[0], true); exit(preg_match("/^[a-f0-9]{16}$/", $e["id"]) && strtotime($e["at"]) ? 0 : 1);'"'"' "$arr"'
check "it mails nobody" '[ "$(mails)" = 0 ]'
check "no address of the visitor's is written down" '! grep -rq "127.0.0.1" "$arr"'
check "the record is outside the web root" '[ "$(curl -s -o /dev/null -w "%{http_code}" $base/sa-leads/scorer-arrivals.jsonl)" = 404 ]'

post '{"kind":"arrive","run":"'$run'","utm_source":"","via":"services","referrer":"127.0.0.1:'$port'","landing":"/services/"}' -A "$phone"
check "a phone is a phone, a link inside the site is \"via\", and this site is no referring site" '[ "$(field "$arr" ua_type)" = mobile ] && [ "$(field "$arr" via)" = services ] && [ "$(field "$arr" referrer)" = "" ] && [ "$(field "$arr" utm_source)" = "" ]'
post '{"kind":"arrive","run":"'$run'","referrer":"https://www.spataccoanalytics.com/services/"}'
check "the live site by either spelling is no referring site, and a script is told from a person" '[ "$(field "$arr" referrer)" = "" ] && [ "$(field "$arr" ua_type)" = bot ]'
post '{"kind":"arrive","run":"'$run'","via":"Not A Slug!","referrer":"<script>alert(1)</script>","landing":"/x?email=a@b.c"}' -A 'Mozilla/5.0 (compatible; HeadlessChrome/131.0.0.0)'
check "what is not a slug, a host or a plain path is kept blank, and a preview is told from a person" '[ "$(field "$arr" via)" = "" ] && [ "$(field "$arr" referrer)" = "" ] && [ "$(field "$arr" landing)" = "" ] && [ "$(field "$arr" ua_type)" = bot ]'
post '{"kind":"arrive","run":"nope"}'
check "an arrival with no run is refused" '[ "$CODE" = 422 ]'

# --- arrivals are counted apart from what a visitor does with the form
forget; before=$(count "$arr")
for i in $(seq 1 60); do post '{"kind":"arrive","run":"'$run'"}'; done
check "sixty loads from one address in an hour are kept" '[ "$CODE" = 200 ] && [ "$(count "$arr")" = $((before + 60)) ]'
post '{"kind":"arrive","run":"'$run'"}'
check "the next is turned away" '[ "$CODE" = 429 ] && [ "$(count "$arr")" = $((before + 60)) ]'
post '{"kind":"lookup","run":"'$run'","scope":"website","typed":"Smith Wealth","outcome":"none","utm_source":"press","utm_medium":"release","utm_campaign":"presence-index-launch","via":"services","referrer":"advisor-news.example","landing":"/tools/website-scorer/"}'
check "and a lookup from that address is still kept: loads do not use up a visitor's allowance" '[ "$CODE" = 200 ] && [ "$(count "$runs")" = 1 ]'
check "a run says how the visitor arrived: the outside tags, the link inside the site beside them, the referring host, the first page" '[ "$(field "$runs" utm_source)" = press ] && [ "$(field "$runs" via)" = services ] && [ "$(field "$runs" referrer)" = advisor-news.example ] && [ "$(field "$runs" landing)" = /tools/website-scorer/ ]'

# --- a score and a lead carry the same, and the notices say it
forget
post '{"kind":"score","run":"'$run'","scope":"website","typed":"smithwealth.example","website":"https://smithwealth.example","found":"typed","firm_scored":"Smith Wealth","score":52,"score_max":80,"tier":"Adequate","scores":{"visual_design":9},"utm_source":"press","utm_medium":"release","utm_campaign":"presence-index-launch","via":"services","referrer":"advisor-news.example","landing":"/tools/website-scorer/"}'
msg=$(grep -l "Website Scorer run" "$t"/out/msg.* 2>/dev/null | head -1)
check "the score's notice says where from, in one line" '[ -n "$msg" ] && grep -qF "Arrived:  press release presence-index-launch, via services, from advisor-news.example, landed on /tools/website-scorer/" "$msg"'
URL=$base/score/lead.php post '{"name":"Pat Visitor","email":"pat@example.com","firm":"Smith Wealth","run":"'$run'","website":"https://smithwealth.example","scope":"website","score":52,"score_max":80,"tier":"Adequate","scores":{"visual_design":9},"utm_source":"press","utm_medium":"release","utm_campaign":"presence-index-launch","via":"services","referrer":"advisor-news.example","landing":"/tools/website-scorer/"}'
check "a lead is kept with the same" '[ "$CODE" = 200 ] && [ "$(field "$leads" utm_source)" = press ] && [ "$(field "$leads" via)" = services ] && [ "$(field "$leads" referrer)" = advisor-news.example ] && [ "$(field "$leads" landing)" = /tools/website-scorer/ ] && [ "$(field "$leads" run)" = "'$run'" ]'
msg=$(grep -l "Website Scorer lead" "$t"/out/msg.* 2>/dev/null | head -1)
check "and its notice says so" '[ -n "$msg" ] && grep -qF "Arrived:  press release presence-index-launch, via services, from advisor-news.example, landed on /tools/website-scorer/" "$msg"'
URL=$base/score/lead.php post '{"name":"Sam Direct","email":"sam@example.com","run":"'$run'","website":"https://x.example","scope":"website","score":40,"score_max":80,"tier":"Needs Work","scores":{}}'
msg=$(grep -l "Sam Direct" "$t"/out/msg.* 2>/dev/null | head -1)
check "a visitor with no source at all still reads as direct" '[ -n "$msg" ] && grep -q "^Arrived:  direct$" "$msg" && [ "$(field "$leads" referrer)" = "" ] && [ "$(field "$leads" via)" = "" ]'

# --- the feed hands all of it to the CRM as it was kept
feed=$(curl -s -H 'X-Scorer-Token: feed-token-for-this-test-only-0001' "$base/score/feed.php")
echo "$feed" > "$t/feed.json"
check "the feed hands over arrivals under their own name, each line as kept" 'php -r '"'"'$d = json_decode(file_get_contents($argv[1]), true); $kept = array_map(fn($l) => json_decode($l, true), file($argv[2], FILE_IGNORE_NEW_LINES)); usort($kept, fn($a, $b) => strcmp($a["at"], $b["at"])); $by = []; foreach ($kept as $k) { $by[$k["id"]] = $k; } $ok = $d["ok"] === true && count($d["arrivals"]) === count($kept) && count($kept) > 60; foreach ($d["arrivals"] as $a) { $ok = $ok && $a === $by[$a["id"]] && $a["kind"] === "arrive"; } exit($ok ? 0 : 1);'"'"' "$t/feed.json" "$arr"'
check "the keys an arrival carries are these and no others" 'php -r '"'"'$d = json_decode(file_get_contents($argv[1]), true); exit(array_keys($d["arrivals"][0]) === ["id","at","kind","run","utm_source","utm_medium","utm_campaign","via","referrer","landing","ua_type"] ? 0 : 1);'"'"' "$t/feed.json"'
check "runs and leads come with the new fields, and no arrival is among the runs" 'php -r '"'"'$d = json_decode(file_get_contents($argv[1]), true); $ok = count($d["runs"]) === 2 && count($d["leads"]) === 2; foreach ($d["runs"] as $r) { $ok = $ok && $r["kind"] !== "arrive" && $r["via"] === "services" && $r["referrer"] === "advisor-news.example" && $r["landing"] === "/tools/website-scorer/"; } $ok = $ok && $d["leads"][0]["via"] === "services" && $d["leads"][0]["referrer"] === "advisor-news.example"; exit($ok ? 0 : 1);'"'"' "$t/feed.json"'
check "what the CRM reads today is where it was: runs, leads, the card's scans, where to ask from next" 'php -r '"'"'$d = json_decode(file_get_contents($argv[1]), true); exit(isset($d["runs"], $d["leads"], $d["qr"], $d["next"], $d["more"]) && $d["more"] === false && $d["next"] !== "" ? 0 : 1);'"'"' "$t/feed.json"'
check "without the token nothing is handed over" '[ "$(curl -s -o /dev/null -w "%{http_code}" "$base/score/feed.php")" = 401 ]'

# --- the same in a real browser, where Playwright is installed: the pages, the session and the forms
if node -e "require('playwright')" 2>/dev/null; then
  forget; rm -f "$arr" "$runs" "$leads" "$kept/contact.jsonl"
  out=$(node "$here/tests/source_browser.cjs" "$base" "$kept" 2>&1); code=$?
  echo "$out" | tail -25 | sed 's/^/  /'
  check "the browser checks pass (tests/source_browser.cjs)" '[ "$code" = 0 ]'
else
  echo "  (no Playwright here: the browser checks were not run)"
fi

[ $fails -eq 0 ] && echo "all $n arrival checks passed" || { echo "$fails of $n arrival checks failed"; exit 1; }
