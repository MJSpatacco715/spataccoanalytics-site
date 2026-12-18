#!/usr/bin/env bash
# site/papers/get.php: a whitepaper is handed to a visitor who has said who
# they are, and to nobody else. The PDF sits outside the web root.
#   bash tests/paper_test.sh
set -uo pipefail
here=$(cd "$(dirname "$0")/.." && pwd)
t=$(mktemp -d)
pid=
cleanup() { [ -n "$pid" ] && kill "$pid" 2>/dev/null; rm -rf "$t"; }
trap cleanup EXIT

mkdir -p "$t/home/public_html/papers" "$t/home/public_html/lib" "$t/home/sa-papers"
cp "$here/site/papers/get.php" "$t/home/public_html/papers/get.php"
cp "$here/site/lib/leads.php" "$t/home/public_html/lib/leads.php"
id=who-does-ai-recommend-v1
pdf="$t/home/sa-papers/$id.pdf"
{ printf '%%PDF-1.4\n'; head -c 4000 /dev/urandom; } > "$pdf"
SA_LEADS_NO_MAIL=1 php -S 127.0.0.1:18747 -t "$t/home/public_html" >/dev/null 2>&1 & pid=$!
url=http://127.0.0.1:18747/papers/get.php
for i in $(seq 1 50); do curl -s -o /dev/null "$url" && break; sleep 0.1; done
file="$t/home/sa-leads/papers.jsonl"
jar="$t/jar"

fails=0; n=0
check() { n=$((n+1)); if eval "$2"; then :; else fails=$((fails+1)); echo "FAIL $1"; fi; }
post() {  # post BODY [curl args] -> sets CODE, BODY
  local b="$1"; shift
  BODY=$(curl -s -o - -w '\n%{http_code}' -X POST -H 'Content-Type: application/json' "$@" --data-binary "$b" "$url")
  CODE=${BODY##*$'\n'}; BODY=${BODY%$'\n'*}
}
code() { curl -s -o /dev/null -w '%{http_code}' "$@"; }
lines() { [ -f "$file" ] && wc -l < "$file" | tr -d ' ' || echo 0; }
good="{\"paper\":\"$id\",\"name\":\"Pat Advisor\",\"email\":\"pat@example.com\",\"firm\":\"Example Wealth\",\"utm_source\":\"linkedin\"}"

check "the paper is refused to a browser that has not asked" '[ "$(code "$url?paper=$id")" = 403 ]'
check "an unknown paper is not found" '[ "$(code "$url?paper=other")" = 404 ] && [ "$(code "$url?paper=../../etc/passwd")" = 404 ]'
check "the PDF is not reachable on the web" '[ "$(code http://127.0.0.1:18747/sa-papers/$id.pdf)" = 404 ]'
W=$(curl -s "$url?paper=$id&who=1")
check "a new browser is not known" '[[ "$W" == *"\"known\":false"* ]] && [[ "$W" == *"\"ready\":true"* ]]'

post "$good" -c "$jar"
check "a request is accepted and says the paper is ready" '[ "$CODE" = 200 ] && [[ "$BODY" == *"\"ok\":true"* ]] && [[ "$BODY" == *"\"ready\":true"* ]] && [[ "$BODY" == *"Pat Advisor"* ]]'
check "and kept as one line, with which paper and how they arrived" '[ "$(lines)" = 1 ] && grep -q "\"paper\":\"$id\"" "$file" && grep -q "\"email\":\"pat@example.com\"" "$file" && grep -q "\"utm_source\":\"linkedin\"" "$file" && grep -q "\"given\":true" "$file"'
check "the browser is marked with a cookie scripts cannot read" 'grep -q "sa_paper" "$jar" && grep -q "#HttpOnly" "$jar"'
check "the cookie does not carry the email" '! grep -q "pat@example.com" "$jar" && ! awk "/sa_paper/{print \$NF}" "$jar" | cut -d. -f1 | tr "_-" "/+" | base64 -d 2>/dev/null | grep -q "example.com"'

curl -s -b "$jar" -D "$t/h" -o "$t/got.pdf" "$url?paper=$id"
check "a marked browser is given the paper, byte for byte" 'cmp -s "$t/got.pdf" "$pdf"'
check "as a PDF to save, never kept by a cache" 'grep -qi "^content-type: application/pdf" "$t/h" && grep -qi "^content-disposition: attachment" "$t/h" && grep -qi "^cache-control:.*no-store" "$t/h"'
W=$(curl -s -b "$jar" "$url?paper=$id&who=1")
check "and is known by name when it comes back" '[[ "$W" == *"\"known\":true"* ]] && [[ "$W" == *"Pat Advisor"* ]] && [[ "$W" == *"Example Wealth"* ]] && [[ "$W" != *"pat@example.com"* ]]'

c=$(awk '/sa_paper/{print $NF}' "$jar")
check "a cookie that was made up is refused" '[ "$(code -b "sa_paper=${c%.*}.0000" "$url?paper=$id")" = 403 ] && [ "$(code -b "sa_paper=abc.def" "$url?paper=$id")" = 403 ] && [ "$(code -b "sa_paper=x" "$url?paper=$id")" = 403 ]'
forged=$(printf '{"p":"%s","n":"Eve","f":"","t":%s}' "$id" "$(date +%s)" | base64 -w0 | tr '+/' '-_' | tr -d '=')
check "and so is one with another name under the old signature" '[ "$(code -b "sa_paper=$forged.${c##*.}" "$url?paper=$id")" = 403 ]'
check "the signing key is beside the leads, not on the web" '[ -s "$t/home/sa-leads/paper-key" ] && [ "$(code http://127.0.0.1:18747/sa-leads/paper-key)" = 404 ]'

post "$good" -H 'Origin: https://elsewhere.example'
check "another site is refused" '[ "$CODE" = 403 ] && [ "$(lines)" = 1 ]'
post "{\"paper\":\"$id\",\"name\":\"Bot\",\"email\":\"bot@example.com\",\"company\":\"Acme\"}" -c "$t/botjar"
check "a filled hidden field is told ok, kept nowhere and given nothing" '[ "$CODE" = 200 ] && [ "$(lines)" = 1 ] && ! grep -q sa_paper "$t/botjar"'
post "{\"paper\":\"$id\",\"name\":\"Pat\",\"email\":\"not-an-email\"}"
check "a bad email is refused" '[ "$CODE" = 422 ] && [ "$(lines)" = 1 ]'
post "{\"paper\":\"$id\",\"name\":\"\",\"email\":\"pat@example.com\"}"
check "a missing name is refused" '[ "$CODE" = 422 ] && [ "$(lines)" = 1 ]'
post '{"paper":"other","name":"Pat","email":"pat@example.com"}'
check "a request for an unknown paper is refused" '[ "$CODE" = 404 ] && [ "$(lines)" = 1 ]'
post "{\"paper\":\"$id\",\"name\":\"Pat\\r\\nBcc: x@example.com\",\"email\":\"pat@example.com\",\"firm\":\"<b>Firm</b>\\nline\"}" -c "$t/jar2"
check "nothing typed can leave its field" '[ "$CODE" = 200 ] && [ "$(lines)" = 2 ] && ! tail -1 "$file" | grep -q "\\\\r\|\\\\n"'

# with the PDF not on the host, the request is still kept and the page is told so
mv "$pdf" "$pdf.away"
post "$good" -c "$t/jar3"
check "with no PDF on the host the request is kept and the answer says not ready" '[ "$CODE" = 200 ] && [[ "$BODY" == *"\"ready\":false"* ]] && [ "$(lines)" = 3 ] && tail -1 "$file" | grep -q "\"given\":false"'
check "and nothing is handed over" '[ "$(code -b "$t/jar3" "$url?paper=$id")" = 503 ]'
mv "$pdf.away" "$pdf"

# what the page is built with
b=$(mktemp -d)
python3 "$here/scripts/build_answers.py" --out "$b" --drafts >/dev/null
pg="$b/insights/who-does-ai-recommend/index.html"
check "the findings page carries the gate: its form, its cover and its script by version" 'grep -q "class=\"an-paper\"" "$pg" && grep -q "data-paper=\"$id\"" "$pg" && grep -q "name=\"email\"" "$pg" && grep -Eq "/img/papers/$id\.webp\?v=[0-9a-f]{8}" "$pg" && grep -Eq "/js/paper\.js\?v=[0-9a-f]{8}" "$pg"'
check "the PDF library is the site's own file, fetched only when needed" '[ -s "$here/site/js/vendor/pdf-lib-1.17.1.min.js" ] && [ -s "$here/site/js/vendor/pdf-lib-LICENSE.txt" ] && ! grep -q "<script[^>]*pdf-lib" "$pg" && grep -q "data-lib=\"/js/vendor/pdf-lib-1.17.1.min.js\"" "$pg"'
check "no PDF of a paper is in the site or the repository" '[ -z "$(cd "$here" && git ls-files | grep -i "\.pdf$" | grep -iv "scorecard" | grep -i "recommend\|whitepaper\|papers/")" ]'
check "no plain email address and no em dash in the gate" '! grep -q "@spataccoanalytics" "$here/site/js/paper.js" "$pg" && ! grep -q "—" "$here/site/js/paper.js" "$here/site/papers/get.php"'
rm -rf "$b"

echo "$((n-fails))/$n checks passed"
[ "$fails" = 0 ]
