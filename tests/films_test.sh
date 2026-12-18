#!/usr/bin/env bash
# scripts/build_films.py: the owner's own film lists become a public, read-only page; with no list there is no page;
# nothing but which films were watched is kept; and each tracker can export its list.
#   bash tests/films_test.sh
set -uo pipefail
here=$(cd "$(dirname "$0")/.." && pwd)
t=$(mktemp -d); trap 'rm -rf "$t"' EXIT
fails=0; n=0
check() { n=$((n+1)); if eval "$2"; then :; else fails=$((fails+1)); echo "FAIL $1"; fi; }

python3 "$here/scripts/build_site.py" --site "$here/site" --out "$t/none" --films "$t/no-such-dir" >/dev/null
check "with no list there is no page, and the sitemap does not name one" '[ ! -e "$t/none/films" ] && ! grep -q "/films/" "$t/none/sitemap.xml"'

python3 "$here/scripts/build_site.py" --site "$here/site" --out "$t/out" --films "$here/tests/fixtures/films" >/dev/null
p="$t/out/films/index.html"
check "the page is built at /films/, indexable, and off the sitemap that puts the firm forward (the owner, 2026-12-11)" '[ -s "$p" ] && ! grep -q "/films/" "$t/out/sitemap.xml" && ! grep -q "content=\"noindex" "$p"'
check "each list says how many of how many were watched, with a bar" 'grep -q "<b>5 of 100</b> watched" "$p" && grep -q "<b>2 of 97</b> watched" "$p" && [ "$(grep -o "role=\"progressbar\" aria-valuemin=\"0\" aria-valuemax=\"[0-9]*\" aria-valuenow=\"[0-9]*\" aria-label=\"[0-9]" "$p" | wc -l)" = 2 ] && grep -q "aria-valuenow=\"5\"" "$p"'
check "every film of each tracker is listed, watched or to watch, and the ones watched are the ones in the file" '[ "$(grep -o "<li[^>]*><span class=\"fl-n\">" "$p" | wc -l)" = 197 ] && [ "$(grep -o "<li class=\"w\" data-id=\"[0-9]*\">" "$p" | wc -l)" = 7 ] && grep -q "<li class=\"w\" data-id=\"1\"><span class=\"fl-n\">#1</span><span class=\"fl-t\">Citizen Kane</span>" "$p" && grep -q "<li data-id=\"4\"><span class=\"fl-n\">#4</span>" "$p"'
check "the filter offers All, Watched and Still to watch" 'grep -q "data-show=\"a\" aria-pressed=\"true\">All<" "$p" && grep -q ">Watched</button>" "$p" && grep -q ">Still to watch</button>" "$p"'
check "the owner's one line of introduction, and a way to each tracker to start a list of your own" 'grep -q "Mike&#x27;s running tally of the films he and his family have watched." "$p" && grep -q "href=\"/tools/afi-tracker/\">Start your own list" "$p" && grep -q "href=\"/tools/oscar-tracker/\">Start your own list" "$p"'
check "it is the site own page: its menu, its footer, its scale, with no address of anyone, no form and no em dash" 'grep -q "class=\"sa-scale\"" "$p" && grep -q "Spatacco Analytics LLC" "$p" && ! grep -qi "mailto:\|@[a-z0-9-]*\.[a-z]\|<form\|<input" "$p" && ! grep -q "—" "$p"'
check "the first screen carries the quiz beside the headline, hidden until the script runs, with no form" 'grep -q "<div class=\"fl-quiz\" id=\"fl-quiz\" hidden>" "$p" && grep -q "data-m=\"mix\" aria-pressed=\"true\">Ten at random</button>" "$p" && grep -q "data-a=\"1\">Seen it</button><button type=\"button\" data-a=\"0\">Not yet<" "$p" && grep -q "id=\"fl-q-more\" href=\"#afi-tracker\" hidden>See both lists<" "$p"'
check "the card offers a walkthrough of each list, the ranked one from its first film and the other from its newest winner, and ends on the pitch with a way to talk" 'grep -q "data-m=\"afi-tracker\" aria-pressed=\"false\"><span class=\"l\">AFI, from #1</span>" "$p" && grep -q "data-m=\"oscar-tracker\" aria-pressed=\"false\"><span class=\"l\">Best Picture, newest first</span>" "$p" && grep -q "id=\"fl-q-stop\" hidden>Stop here<" "$p" && grep -q "id=\"fl-q-pitch\" hidden>This is a small tool, built in-house. Your firm could have tools like this working for it too. <a href=\"/contact/\">" "$p"'
check "the first screen also offers each list to look through, with its count" 'grep -q "<a href=\"#afi-tracker\"><b>AFI 100</b><span>5 of 100 watched</span></a><a href=\"#oscar-tracker\"><b>Best Picture</b><span>2 of 97 watched</span></a>" "$p"'
check "nothing published says Just for fun" '! grep -rqi "just for fun" "$t/out" "$here/site" --include=*.html'
check "a poster the page names is a file of the site, and the credit line stands by for it" 'grep -q "Posters belong to their studios and are shown to identify each film.</p>" "$p" && for f in $(grep -o "/img/films/[a-z-]*[0-9]*\.webp" "$p" | sort -u); do [ -s "$here/site$f" ] || exit 1; done'
check "its description is a search description: 80 to 160 characters" 'd=$(grep -o "<meta name=\"description\" content=\"[^\"]*" "$p" | sed "s/.*content=\"//"); [ "${#d}" -ge 80 ] && [ "${#d}" -le 160 ]'

# A visitor's own list beside his, with no login (the owner, 2026-12-03: "Can we make it so people could compare their
# afi/oscar lists? Add a button on there"). It is kept in the visitor's browser under the tracker's own key.
check "nothing of the comparison shows, and no form or address is on the page, until it is asked for" 'grep -q "<div class=\"fl-go\" id=\"fl-go\" hidden><button type=\"button\">How many have you seen?</button>" "$p" && [ "$(grep -o "class=\"fl-me\" aria-pressed=\"false\" hidden>Seen it<" "$p" | wc -l)" = 197 ] && grep -q "data-key=\"afi-tracker-local-v1\"" "$p" && grep -q "data-key=\"best-picture-oscar-tracker-v4\"" "$p" && ! grep -q "fetch(\|XMLHttpRequest\|sendBeacon" "$p"'
if node -e "require('playwright')" 2>/dev/null; then
  out=$(node "$here/tests/films_browser.cjs" "$t/out" 2>&1); echo "$out" | grep "^FAIL" || true
  check "in a browser a visitor ticks films, sees both lists compared, and finds the same list in the tracker: $(echo "$out" | tail -1)" 'echo "$out" | tail -1 | grep -q "^all "'
fi

mkdir -p "$t/one" && cp "$here/tests/fixtures/films/afi-tracker.json" "$t/one/"
python3 "$here/scripts/build_site.py" --site "$here/site" --out "$t/o1" --films "$t/one" >/dev/null
check "a tracker with no file is left off the page" 'grep -q "id=\"afi-tracker\"" "$t/o1/films/index.html" && ! grep -q "id=\"oscar-tracker\"" "$t/o1/films/index.html"'

bad() { rm -rf "$t/b" && mkdir -p "$t/b" && printf '%s' "$1" > "$t/b/afi-tracker.json" && ! python3 "$here/scripts/build_site.py" --site "$here/site" --out "$t/bo" --films "$t/b" >/dev/null 2>&1; }
check "a file that carries anything but which films were watched (a review, an address) does not build" 'bad "{\"tracker\":\"afi-tracker\",\"exported\":\"2026-12-01\",\"watched\":[1],\"email\":\"someone@example.com\"}" && bad "{\"tracker\":\"afi-tracker\",\"exported\":\"2026-12-01\",\"watched\":[1],\"reviews\":{\"1\":\"x\"}}"'
check "a film that is not on the list, the file of another tracker, or no date does not build" 'bad "{\"tracker\":\"afi-tracker\",\"exported\":\"2026-12-01\",\"watched\":[1,999]}" && bad "{\"tracker\":\"oscar-tracker\",\"exported\":\"2026-12-01\",\"watched\":[1]}" && bad "{\"tracker\":\"afi-tracker\",\"watched\":[1]}"'

for k in afi-tracker oscar-tracker; do
  f="$here/site/tools/$k/index.html"
  wrote="tracker: '$k', exported: new Date().toISOString().slice(0, 10), watched: films.filter"
  named="a.download = '$k.json'"
  check "$k has an Export my list button, and what it writes is which films are watched and nothing else" 'grep -q "id=\"exportList\"" "$f" && grep -qF "$wrote" "$f" && grep -qF "$named" "$f" && ! grep -A8 "getElementById(.exportList.)" "$f" | grep -q "review\|rating\|notes\|email"'
  check "$k still saves in the browser of the visitor and sends nothing anywhere" '! grep -q "fetch(\|XMLHttpRequest\|tracker-api" "$f" && grep -q "localStorage.setItem(STORAGE_KEY" "$f"'
done

echo "$((n - fails))/$n films checks passed"
[ "$fails" = 0 ]
