#!/usr/bin/env bash
# Runs the one-time move (scripts/retire_demo_folder.sh) and the read-only
# listing (scripts/list_unmanaged.sh) against a throwaway HOME laid out like
# the hosting account, the way the workflow feeds them to the server, and
# checks what each may and may not do.
#   bash tests/retire_demo_folder_test.sh
# The folder is never named here either: it is found in config/hosting.json by
# the script's own checksum.
set -uo pipefail
here="$(cd "$(dirname "$0")/.." && pwd)"
fails=0; n=0
check() { n=$((n+1)); if eval "$2"; then :; else fails=$((fails+1)); echo "FAIL $1"; fi; }
move="$here/scripts/retire_demo_folder.sh"; list="$here/scripts/list_unmanaged.sh"; flow="$here/.github/workflows/retire-demo-folder.yml"

pin=$(sed -n 's/^PIN="\([0-9a-f]\{64\}\)"$/\1/p' "$move")
never=$(python3 -c 'import json, sys; print(" ".join(json.load(open(sys.argv[1]))["never_touch"]))' "$here/config/hosting.json")
target=""; others=""
for d in $never; do
  if [ "$(printf '%s' "$d" | sha256sum | cut -d' ' -f1)" = "$pin" ]; then target="$d"; else others="$others $d"; fi
done
others="${others# }"
[ -n "$target" ] || { echo "FAIL the folder the script is pinned to is not in config/hosting.json"; exit 1; }
top="${target%%/*}"; leaf="${target##*/}"; sq="'"; real_mv=$(command -v mv)

home=$(mktemp -d); trap 'rm -rf "${home:?}"' EXIT
fresh() {  # a new account: the folder (5 files, a link, an empty subfolder), two published pages, another project
  rm -rf "${home:?}"; home=$(mktemp -d)
  web="$home/www/example.com/public_html"; priv="$home/private/spa-site"
  mkdir -p "$web/$target/assets/deep" "$web/$target/empty" "$web/$top/football" "$web/saratoga" "$priv"
  echo "ours" > "$web/$top/index.html"; echo "ours too" > "$web/$top/football/index.html"
  echo "someone else's" > "$web/saratoga/index.php"
  for f in index.html app.js assets/a.css assets/deep/b.png "assets/with space.txt"; do echo "demo $f" > "$web/$target/$f"; done
  ln -s index.html "$web/$target/link"
  printf '%s\n' "$top/index.html" "$top/football/index.html" > "$priv/deployed.txt"
}
# As the workflow does: the script on standard input, three arguments.
run() { out=$(HOME="$home" bash -s -- "${2:-www/example.com/public_html}" "${3:-private/spa-site}" "${1-$never}" < "$move" 2>&1); rc=$?; }
shape() { (cd "$1" && find . | LC_ALL=C sort | sha256sum); }
quiet() { ! printf '%s' "$out" | grep -qF "$target" && ! printf '%s' "$out" | grep -qF "$leaf"; }

# 1. The move.
fresh; before=$(shape "$web/$target"); run
check "the move succeeds" '[ $rc -eq 0 ]'
check "the folder is gone from the web root" '[ ! -e "$web/$target" ] && [ ! -L "$web/$target" ]'
copy=$(find "$priv/retired" -mindepth 1 -maxdepth 1 -type d 2>/dev/null | head -1)
check "one copy is under the private folder, named demo-<UTC stamp>" '[ "$(find "$priv/retired" -mindepth 1 -maxdepth 1 | wc -l)" = 1 ] && printf "%s" "${copy##*/}" | grep -Eq "^demo-[0-9]{8}T[0-9]{6}Z$"'
check "the copy holds the same entries: files, subfolders, the link" '[ "$(shape "$copy")" = "$before" ]'
check "the files came across whole" 'grep -q "demo assets/deep/b.png" "$copy/assets/deep/b.png" && grep -q "demo assets/with space.txt" "$copy/assets/with space.txt"'
check "it prints the number of files before and after, and they agree" 'printf "%s\n" "$out" | grep -q "^BEFORE: the folder in the web root holds 5 files in 3 subfolders (entries that are neither: 1)$" && printf "%s\n" "$out" | grep -q "^AFTER: .* holds 5 files in 3 subfolders (entries that are neither: 1)$" && printf "%s\n" "$out" | grep -q "^MOVED: 5 files before, 5 files after"'
check "what a publish put beside it is untouched" 'grep -q "ours" "$web/$top/index.html" && grep -q "ours too" "$web/$top/football/index.html"'
check "the other project is untouched" 'grep -q "someone else" "$web/saratoga/index.php"'
check "nothing it prints names the folder" 'quiet'
check "the retired folder is closed to everyone but the account" '[ "$(stat -c %a "$priv/retired")" = 700 ]'
check "no messages file is left after a clean move" '[ -z "$(find "$priv/retired" -name "*.errors.txt")" ]'

# 2. A second run: the folder is already gone.
snap=$(shape "$home"); run
check "a second run ends cleanly" '[ $rc -eq 0 ]'
check "it says the folder is already gone" 'printf "%s\n" "$out" | grep -q "^ALREADY GONE"'
check "it counts the files in the retired copy" 'printf "%s\n" "$out" | grep -Eq "^RETIRED COPY: private/spa-site/retired/demo-[0-9TZ]+ holds 5 files$"'
check "it changes nothing" '[ "$(shape "$home")" = "$snap" ]'
fresh; rm -rf "${web:?}/${target:?}"; run
check "gone with no copy kept: it ends cleanly, says so, and makes nothing" '[ $rc -eq 0 ] && printf "%s\n" "$out" | grep -q "^RETIRED COPIES: none" && [ ! -e "$priv/retired" ]'

# 3. It moves its one folder and refuses anything else.
fresh; snap=$(shape "$home"); run "$others"
check "a list without its folder is refused" '[ $rc -ne 0 ] && printf "%s\n" "$out" | grep -q "^REFUSING"'
check "and nothing moved" '[ "$(shape "$home")" = "$snap" ]'
run "saratoga"
check "another folder, given alone, is refused and stays" '[ $rc -ne 0 ] && [ "$(shape "$home")" = "$snap" ]'
mkdir -p "$web/${target}2" "$web/$top/x$leaf"; snap=$(shape "$home")
run "${target}2 $top/x$leaf $target/ ./$target /$target ../$target $leaf"
check "names near its own are refused" '[ $rc -ne 0 ] && [ "$(shape "$home")" = "$snap" ]'
run "$never ${target}2"
check "given its folder among others, only its folder moves" '[ $rc -eq 0 ] && [ ! -e "$web/$target" ] && [ -d "$web/${target}2" ] && [ -d "$web/$top/x$leaf" ] && [ -f "$web/saratoga/index.php" ]'
fresh; snap=$(shape "$home"); run "$never" "www/example.com" "private/spa-site"
check "a web root that is not a public_html is refused" '[ $rc -ne 0 ] && [ "$(shape "$home")" = "$snap" ]'
run ""
check "an empty list is refused" '[ $rc -ne 0 ] && [ "$(shape "$home")" = "$snap" ]'

# 4. What is at the folder's place has to be the folder itself.
fresh; mv "$web/$target" "$home/elsewhere"; ln -s "$home/elsewhere" "$web/$target"; snap=$(shape "$home"); run
check "a symbolic link at its place is refused" '[ $rc -ne 0 ] && [ "$(shape "$home")" = "$snap" ]'
fresh; mv "$web/$top" "$home/real"; ln -s "$home/real" "$web/$top"; snap=$(shape "$home"); run
check "a symbolic link on the way to it is refused" '[ $rc -ne 0 ] && [ "$(shape "$home")" = "$snap" ]'
fresh; rm -rf "${web:?}/${target:?}"; echo "a file" > "$web/$target"; snap=$(shape "$home"); run
check "a file at its place is refused" '[ $rc -ne 0 ] && [ "$(shape "$home")" = "$snap" ]'
fresh; echo "$target/index.html" >> "$priv/deployed.txt"; snap=$(shape "$home"); run
check "a folder a publish wrote into is refused" '[ $rc -ne 0 ] && [ "$(shape "$home")" = "$snap" ]'

# 5. The destination is the deploy's own private folder, outside the web root.
fresh; mkdir -p "$web/inside"; cp "$priv/deployed.txt" "$web/inside/"; snap=$(shape "$home"); run "$never" "www/example.com/public_html" "www/example.com/public_html/inside"
check "a private folder inside the web root is refused" '[ $rc -ne 0 ] && [ "$(shape "$home")" = "$snap" ]'
fresh; rm -f "${priv:?}/deployed.txt"; snap=$(shape "$home"); run
check "a private folder no publish uses is refused" '[ $rc -ne 0 ] && [ "$(shape "$home")" = "$snap" ]'
fresh; mkdir -p "$home/bin" "$priv/retired/demo-20260101T000000Z"
printf '#!/usr/bin/env bash\necho 20260101T000000Z\n' > "$home/bin/date"; chmod +x "$home/bin/date"
out=$(PATH="$home/bin:$PATH" HOME="$home" bash -s -- "www/example.com/public_html" "private/spa-site" "$never" < "$move" 2>&1); rc=$?
check "a destination that already exists is refused, and the folder stays" '[ $rc -ne 0 ] && [ -f "$web/$target/index.html" ] && [ -z "$(find "$priv/retired/demo-20260101T000000Z" -mindepth 1)" ]'

# 6. A move that fails, or comes out short, is reported as a failure.
fresh; mkdir -p "$home/bin"
printf '#!/usr/bin/env bash\necho "mv: cannot move: $*" >&2\nexit 1\n' > "$home/bin/mv"; chmod +x "$home/bin/mv"
out=$(PATH="$home/bin:$PATH" HOME="$home" bash -s -- "www/example.com/public_html" "private/spa-site" "$never" < "$move" 2>&1); rc=$?
check "a failed move ends in failure and says where things stand" '[ $rc -ne 0 ] && printf "%s\n" "$out" | grep -q "^FAILED: the move ended with status 1" && printf "%s\n" "$out" | grep -q "^STATE: the folder is still in the web root, with 5 files$" && printf "%s\n" "$out" | grep -q "^STATE: nothing is at "'
check "the folder stays where it was" '[ -f "$web/$target/index.html" ]'
check "what the move said is kept on the host and not printed" '[ -s "$(find "$priv/retired" -name "demo-*.errors.txt" | head -1)" ] && quiet'
# A stand-in for mv that moves, then does something to the copy.
after_mv() {
  fresh; mkdir -p "$home/bin"
  printf '#!/usr/bin/env bash\n"%s" "$@" || exit 1\nfor a in "$@"; do last="$a"; done\n%s\n' "$real_mv" "$1" > "$home/bin/mv"; chmod +x "$home/bin/mv"
  out=$(PATH="$home/bin:$PATH" HOME="$home" bash -s -- "www/example.com/public_html" "private/spa-site" "$never" < "$move" 2>&1); rc=$?
}
after_mv "\"$real_mv\" \"\${last:?}/app.js\" \"\${last:?}/../lost-on-the-way\""
check "a copy that came out one file short is a failure" '[ $rc -ne 0 ] && printf "%s\n" "$out" | grep -q "^FAILED: the copy does not match what was in the web root (files 5 before and 4 after"'
after_mv "\"$real_mv\" \"\${last:?}/app.js\" \"\${last:?}/renamed.js\""
check "so is a copy with as many files under other names" '[ $rc -ne 0 ] && printf "%s\n" "$out" | grep -q "^FAILED: the copy does not match what was in the web root (files 5 before and 5 after, .* the same file names: no)"'

# 7. The host's tools. Only these are needed, and the checksum comes from
#    whichever of three the host has; with none, nothing moves.
tools="bash find sort wc mv mkdir chmod date awk cut cat"
only() {  # only <checksum tool or none> : run with nothing else on the PATH
  fresh; mkdir -p "$home/min"
  for t in $tools $1; do [ "$t" = none ] || ln -s "$(command -v "$t")" "$home/min/$t"; done
  out=$(PATH="$home/min" HOME="$home" "$home/min/bash" -s -- "www/example.com/public_html" "private/spa-site" "$never" < "$move" 2>&1); rc=$?
}
only sha256sum
check "it needs no tool beyond: $tools, and one for the checksum" '[ $rc -eq 0 ] && [ ! -e "$web/$target" ] && printf "%s\n" "$out" | grep -q "^MOVED: 5 files before, 5 files after"'
only openssl
check "with openssl as the only checksum tool, it works" '[ $rc -eq 0 ] && [ ! -e "$web/$target" ] && printf "%s\n" "$out" | grep -q "^MOVED: 5 files before, 5 files after"'
if command -v php > /dev/null 2>&1; then
  only php
  check "with php as the only checksum tool, it works" '[ $rc -eq 0 ] && [ ! -e "$web/$target" ] && printf "%s\n" "$out" | grep -q "^MOVED: 5 files before, 5 files after"'
fi
only none
check "with no checksum tool it refuses, and nothing moves" '[ $rc -ne 0 ] && [ -f "$web/$target/index.html" ] && [ ! -e "$priv/retired" ]'

# 8. The listing reads and never writes. Names it was not given stay out of
#    the lines the workflow prints.
fresh
mkdir -p "$web/old-stuff/a" "$web/hollow" "$home/www/example.com/sa-leads"
echo x > "$web/old-stuff/a/b.txt"; echo x > "$web/old-stuff/c.txt"; echo "<?php" > "$web/$top/leftover.php"; echo x > "$web/notes.txt"
echo x > "$home/www/example.com/sa-leads/leads.jsonl"; echo x > "$home/www/example.com/backup.zip"
snap=$(shape "$home")
lst=$(HOME="$home" bash -s -- "www/example.com/public_html" "private/spa-site" "$others" < "$list" 2>&1); rc=$?
pub=$(printf '%s\n' "$lst" | grep '^PUBLIC '); named=$(printf '%s\n' "$lst" | grep -v '^PUBLIC ')
tab=$(printf '\t')
check "the listing runs" '[ $rc -eq 0 ]'
check "it writes nothing on the host" '[ "$(shape "$home")" = "$snap" ]'
check "the printed lines count what is there" 'printf "%s\n" "$pub" | grep -q "^PUBLIC In the web root: 12 files. A publish from this repository put 2 of them there; 10 are from somewhere else.$" && printf "%s\n" "$pub" | grep -q "^PUBLIC Folders that hold nothing from a publish: 3, with 8 files in all.$" && printf "%s\n" "$pub" | grep -q "^PUBLIC Files no publish put there, in folders a publish does write to: 2$" && printf "%s\n" "$pub" | grep -q "^PUBLIC Empty folders in the web root: 2$"'
check "they name a folder only when the name is already in the configuration" 'printf "%s\n" "$pub" | grep -q "^PUBLIC   saratoga/ (named in config/hosting.json): 1 files, newest 20[0-9-]*$" && printf "%s\n" "$pub" | grep -q "^PUBLIC   not named in config/hosting.json: 2 folders, 7 files$"'
check "and no other name: not the retired folder, not a stray folder, not a stray file" '! printf "%s" "$pub" | grep -qF "$leaf" && ! printf "%s" "$pub" | grep -q "old-stuff\|leftover\|notes\|hollow\|sa-leads\|backup"'
check "the named part has each folder no publish wrote to, with its files" 'printf "%s\n" "$named" | grep -q "^folder${tab}old-stuff/${tab}2 files${tab}" && printf "%s\n" "$named" | grep -q "^folder${tab}$target/${tab}5 files${tab}" && printf "%s\n" "$named" | grep -q "^folder${tab}saratoga/${tab}1 files${tab}"'
check "and each file left beside published ones" 'printf "%s\n" "$named" | grep -q "^file${tab}$top/leftover.php${tab}1 files${tab}" && printf "%s\n" "$named" | grep -q "^file${tab}notes.txt${tab}1 files${tab}"'
check "and the empty folders, and what is beside the web root" 'printf "%s\n" "$named" | grep -q "^empty${tab}hollow/$" && printf "%s\n" "$named" | grep -q "^beside${tab}sa-leads/${tab}1 files$" && printf "%s\n" "$named" | grep -q "^beside${tab}backup.zip${tab}a file$" && printf "%s\n" "$named" | grep -q "^beside${tab}public_html/${tab}12 files$"'
check "a published file is never listed" '! printf "%s\n" "$named" | grep -q "${tab}$top/index.html${tab}\|${tab}$top/football"'

# 9. What the files themselves say.
check "no process substitution and no here-document in what runs on the host" '! grep -nE "<\(|<<" "$move" "$list"'
check "neither script, nor the workflow, nor this test writes the folder's name" '! grep -qF "$leaf" "$move" "$list" "$flow" "$0"'
check "the workflow starts by hand and by nothing else" '[ "$(awk "/^on:/ { f = 1; next } /^[a-z]/ { f = 0 } f && NF" "$flow" | tr -d " ")" = "workflow_dispatch:" ]'
check "and runs from main only" 'grep -q "^    if: github.ref == .refs/heads/main.$" "$flow"'
check "it sets up the key the way a publish does" 'grep -q "run: bash scripts/ssh_key.sh" "$flow" && grep -q "DEPLOY_SSH_KEY: \${{ secrets.DEPLOY_SSH_KEY }}" "$flow"'
check "it feeds the move to the server with the configuration's own paths and list" '[ "$(grep -cF "bash -s -- \"\$web\" \"\$priv\" \"${sq}\$never${sq}\" < scripts/retire_demo_folder.sh" "$flow")" = 2 ]'
check "the listing is the one step that may fail without failing the run" '[ "$(grep -c "continue-on-error: true" "$flow")" = 1 ]'

[ $fails -eq 0 ] && echo "all $n checks passed" || echo "$fails of $n checks failed"
exit $fails
