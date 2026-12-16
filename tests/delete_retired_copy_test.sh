#!/usr/bin/env bash
# Runs the one-time delete of the retired demo folder's private copy
# (scripts/delete_retired_copy.sh) against a throwaway HOME laid out like the
# hosting account, the way the workflow feeds it to the server, and the
# runner's side of it (scripts/delete_retired_copy_run.sh) with a stand-in for
# ssh. Checks what each may and may not do.
#   bash tests/delete_retired_copy_test.sh
# DELETE_SCRIPT=<path> runs it against another copy of the server script, and
# RUNNER_SCRIPT=<path in scripts/> against another copy of the runner's.
set -uo pipefail
here="$(cd "$(dirname "$0")/.." && pwd)"
fails=0; n=0
check() { n=$((n+1)); if eval "$2"; then :; else fails=$((fails+1)); echo "FAIL $1"; fi; }
del="${DELETE_SCRIPT:-$here/scripts/delete_retired_copy.sh}"
runner="${RUNNER_SCRIPT:-$here/scripts/delete_retired_copy_run.sh}"
flow="$here/.github/workflows/delete-retired-copy.yml"
cert="$here/scripts/delete_retired_copy.cert.pem"
COPY=$(sed -n 's/^COPY="\(.*\)"$/\1/p' "$del"); FILES=$(sed -n 's/^FILES=\([0-9]*\)$/\1/p' "$del")
web_rel=$(python3 -c 'import json, sys; print(json.load(open(sys.argv[1]))["paths"]["web_root"])' "$here/config/hosting.json")
priv_rel=$(python3 -c 'import json, sys; print(json.load(open(sys.argv[1]))["paths"]["private"])' "$here/config/hosting.json")
site_rel=${web_rel%/public_html}
tab=$(printf '\t'); zero=$(printf '%064d' 0)
check "the script names one copy, made with 12 files" 'printf "%s" "$COPY" | grep -Eq "^demo-[0-9]{8}T[0-9]{6}Z$" && [ "$FILES" = 12 ]'

# The copy in every account built here: 12 files, one of them empty, one with a
# space in its name, in 2 subfolders. Every name begins zq-, so a name that
# gets out is easy to see.
copy_files=(zq-alpha.html zq-bravo.js zq-charlie.css zq-media/zq-delta.png "zq-media/zq-echo one.png" zq-media/zq-foxtrot.svg zq-media/zq-golf.json zq-media/zq-hotel.txt zq-media/zq-deep/zq-india.js zq-media/zq-deep/zq-juliet.js zq-media/zq-deep/zq-kilo.woff zq-media/zq-deep/zq-lima.map)
home=$(mktemp -d); aux=$(mktemp -d); trap 'rm -rf "${home:?}" "${aux:?}"' EXIT
fresh() {  # fresh [linked]: a new account. "linked" keeps the sites behind a link at the top of the home folder, as the host does.
  rm -rf "${home:?}" "${aux:?}/sites" "${aux:?}/far"; home=$(mktemp -d)
  if [ "${1:-}" = linked ]; then mkdir -p "$aux/sites"; ln -s "$aux/sites" "$home/www"; fi
  web="$home/$web_rel"; site="$home/$site_rel"; priv="$home/$priv_rel"; copy="$priv/retired/$COPY"
  mkdir -p "$web/tools" "$site/sa-leads" "$priv/backups" "$copy/zq-media/zq-deep"
  echo "ours" > "$web/index.html"; echo "ours too" > "$web/tools/index.html"; echo "a lead" > "$site/sa-leads/leads.jsonl"
  printf '%s\n' "index.html" "tools/index.html" > "$priv/deployed.txt"
  local i=0 f
  for f in "${copy_files[@]}"; do i=$((i+1)); printf 'retired demo file %s: %s\n' "$i" "$f" > "$copy/$f"; done
  : > "$copy/zq-media/zq-hotel.txt"
}
# As the workflow does: the script on standard input, the mode and the two
# folders as arguments, then what the mode expects.
run() {  # run MODE [EXPECT] [WEB_ROOT] [PRIVATE_DIR]
  out=$(HOME="$home" bash -s -- "$1" "${3-$web_rel}" "${4-$priv_rel}" "${2-}" < "$del" 2> "$aux/err"); rc=$?
  errs=$(cat "$aux/err")
}
pub() { printf '%s\n' "$out" | grep '^PUBLIC ' || true; }              # what the workflow prints in the clear
named() { printf '%s\n' "$out" | grep -v '^PUBLIC ' | grep . || true; }  # what it prints encrypted only
has() { pub | grep -Eq -- "$1"; }
quiet() { ! pub | grep -q 'zq-' && ! printf '%s' "$errs" | grep -q 'zq-'; }
refused() { [ "$rc" -ne 0 ] && has '^PUBLIC REFUSING: '; }
snap() { (cd "$1" && { find . -printf '%y %p %l\n' | LC_ALL=C sort; find . -type f -exec sha256sum {} + | LC_ALL=C sort; }) | sha256sum | cut -d' ' -f1; }
world() { snap "$home"; [ ! -d "$aux/sites" ] || snap "$aux/sites"; [ ! -d "$aux/far" ] || snap "$aux/far"; }
rest() {  # everything in the account but the retired folder
  (cd "$home" && { find . -path "./$priv_rel/retired" -prune -o -printf '%y %p %l\n' | LC_ALL=C sort
                   find . -path "./$priv_rel/retired" -prune -o -type f -exec sha256sum {} + | LC_ALL=C sort; }) | sha256sum | cut -d' ' -f1
}
record() { run record; rec=$(pub | sed -n 's/^PUBLIC RECORD: the SHA-256 of the [0-9]* file lines is \([0-9a-f]\{64\}\)$/\1/p'); pairs=$(named | awk -F'\t' '{ printf "%s%s:%s", (NR > 1 ? " " : ""), $2, $1 }'); }

# 1. The record: read-only, one line a file, and a checksum of those lines.
fresh; before=$(world); record
lines=$(named); n_lines=$(printf '%s\n' "$lines" | grep -c .)
good=$(printf '%s\n' "$lines" | awk -F'\t' 'NF == 4 && length($1) == 64 && $2 ~ /^[0-9]+$/ && $3 ~ /^20[0-9][0-9]-[01][0-9]-[0-3][0-9]T[0-9][0-9]:[0-9][0-9]:[0-9][0-9]Z$/' | wc -l)
wrong=0
while IFS="$tab" read -r h s t f; do
  [ "$(sha256sum < "$copy/$f" | cut -d' ' -f1)" = "$h" ] && [ "$(($(wc -c < "$copy/$f")))" = "$s" ] || wrong=$((wrong+1))
done <<< "$lines"
bytes=$(find "$copy" -type f -printf '%s\n' | awk '{ s += $1 } END { print s + 0 }')
check "the record is taken" '[ $rc -eq 0 ]'
check "taking it writes nothing on the host" '[ "$(world)" = "$before" ]'
check "it says what the copy holds" 'has "^PUBLIC BEFORE: $priv_rel/retired/$COPY holds 12 files in 2 subfolders \(entries that are neither: 0\), $bytes bytes$"'
check "one line a file: checksum, size, time, path" '[ "$n_lines" = 12 ] && [ "$good" = 12 ]'
check "each line is that file: its checksum and its size" '[ "$wrong" = 0 ]'
check "the record's checksum is the SHA-256 of those lines" '[ -n "$rec" ] && [ "$(printf "%s\n" "$lines" | sha256sum | cut -d" " -f1)" = "$rec" ]'
check "a file with a space in its name is one line" 'printf "%s\n" "$lines" | grep -q "${tab}zq-media/zq-echo one.png$"'
check "the lines the workflow prints name no file" 'quiet && [ -n "$(pub)" ]'
check "nothing is on standard error" '[ -z "$errs" ]'
run record; rec2=$(pub | sed -n 's/^PUBLIC RECORD: .* is \([0-9a-f]\{64\}\)$/\1/p')
check "a second record of the same copy is the same record" '[ "$rec2" = "$rec" ]'

# 2. The delete: the copy and nothing else.
fresh; mkdir -p "$priv/retired/demo-20260101T000000Z"; echo "another copy" > "$priv/retired/demo-20260101T000000Z/keep.txt"; echo "not an archive" > "$priv/backups/20261101T000000Z.tgz"
record; others=$(rest); run delete "$rec"
check "the delete succeeds" '[ $rc -eq 0 ]'
check "the copy is gone" '[ ! -e "$copy" ] && [ ! -L "$copy" ]'
check "it says so: the files, the bytes, the folders, the time" 'has "^PUBLIC DELETED at 20[0-9]{2}-[01][0-9]-[0-3][0-9]T[0-9:]{8}Z: 12 files \($bytes bytes\) and 3 folders\. $priv_rel/retired/$COPY is no longer on the host\.$"'
check "it says first that the copy matched the record" 'has "^PUBLIC BEFORE: .* holds 12 files in 2 subfolders, $bytes bytes, and matches the record \($rec\)$"'
check "another retired copy beside it stays, with its file" 'grep -q "another copy" "$priv/retired/demo-20260101T000000Z/keep.txt" && has "^PUBLIC RETIRED FOLDER: $priv_rel/retired is there\. Entries in it: 1\. Retired copies among them: 1\.$"'
check "everything else in the account is as it was" '[ "$(rest)" = "$others" ]'
check "no messages file is left after a clean delete" '[ -z "$(find "$priv/retired" -name "*errors*")" ]'
check "nothing it prints names a file" 'quiet'
after=$(world); run delete "$rec"
check "a second delete ends cleanly, says the copy is already gone, and changes nothing" '[ $rc -eq 0 ] && has "^PUBLIC ALREADY GONE: " && [ "$(world)" = "$after" ]'
run record
check "so does a record of a copy that is gone" '[ $rc -eq 0 ] && has "^PUBLIC ALREADY GONE: " && [ -z "$(named)" ] && [ "$(world)" = "$after" ]'
run names
check "and a look for its names" '[ $rc -eq 0 ] && has "^PUBLIC ALREADY GONE: " && [ "$(world)" = "$after" ]'
fresh; record; others=$(rest); run delete "$rec"
check "with nothing else in it, the retired folder goes too" '[ $rc -eq 0 ] && [ ! -e "$priv/retired" ] && has "^PUBLIC RETIRED FOLDER: $priv_rel/retired was left empty and was removed$"'
check "and nothing else does" '[ "$(rest)" = "$others" ] && [ -f "$priv/deployed.txt" ] && [ -d "$priv/backups" ]'

fresh; chmod 444 "$copy/zq-media/zq-deep/"*; chmod 555 "$copy/zq-media/zq-deep" "$copy/zq-media"; record; others=$(rest); run delete "$rec"
check "a copy whose folders are closed to writing is still deleted whole" '[ $rc -eq 0 ] && [ ! -e "$copy" ] && [ "$(rest)" = "$others" ]'

# 3. A delete needs the record, and a copy that still matches it.
fresh; record; before=$(world)
run delete ""
check "a delete without the record's checksum is refused" 'refused && [ "$(world)" = "$before" ]'
run delete "${rec%?}"
check "a checksum one character short is refused" 'refused && [ "$(world)" = "$before" ]'
run delete "$(printf '%s' "$rec" | tr 'a-f' 'A-F')X"
check "something that is not a checksum is refused" 'refused && [ "$(world)" = "$before" ]'
run delete "$zero"
check "another checksum is refused: the copy does not match it" 'refused && has "no longer matches the record" && [ "$(world)" = "$before" ]'
run delete "$rec $rec"
check "two checksums are refused" 'refused && [ "$(world)" = "$before" ]'
changed() {  # changed <what was done to the copy after the record>: the delete must refuse and leave everything
  before=$(world); run delete "$rec"
  check "$1: refused, and nothing is removed" 'refused && [ "$(world)" = "$before" ]'
}
fresh; record; printf 'retired demo file 2: zq-bravo.jS\n' > "$copy/zq-bravo.js"; changed "a file changed, same size"
fresh; record; echo "new" > "$copy/zq-media/zq-new.txt"; changed "a file added"
check "and it says the count is not the copy's" 'has "holds 13 files, not the 12"'
fresh; record; rm -f "${copy:?}/zq-charlie.css"; changed "a file removed"
fresh; record; mv "$copy/zq-charlie.css" "$copy/zq-renamed.css"; changed "a file renamed"
fresh; record; touch -d '2020-01-01 00:00:00 UTC' "$copy/zq-charlie.css"; changed "a file touched"
fresh; record; ln -s zq-alpha.html "$copy/zq-link"; changed "a symbolic link added"
check "and it says an entry is neither a file nor a folder" 'has "holds 1 entries that are neither files nor folders"'
fresh; record; mkdir -p "$aux/far"; mv "$copy" "$aux/far/real"; ln -s "$aux/far/real" "$copy"; changed "a symbolic link at the copy's place"
check "and what the link points to is whole" '[ "$(find "$aux/far/real" -type f | wc -l)" = 12 ]'
fresh; record; mkdir -p "$aux/far"; mv "$priv/retired" "$aux/far/retired"; ln -s "$aux/far/retired" "$priv/retired"; changed "a symbolic link at the retired folder's place"
check "and what that link points to is whole" '[ "$(find "$aux/far/retired/$COPY" -type f | wc -l)" = 12 ]'
fresh; record; rm -f "${copy:?}/zq-charlie.css"; mv "$copy/zq-bravo.js" "$copy/zq-bra${tab}vo.js"; echo x > "$copy/zq-charlie.css"; before=$(world); run delete "$rec"
check "a name with a control character: refused, and nothing is removed" 'refused && has "names with a control character" && [ "$(world)" = "$before" ]'
run record
check "such a copy is not recorded either" 'refused && [ -z "$(named)" ]'
fresh; mv "$copy" "$aux/kept"; echo "a file" > "$copy"; before=$(world); run delete "$rec"
check "a file at the copy's place is refused" 'refused && [ "$(world)" = "$before" ]'
rm -rf "${aux:?}/kept"

# 4. The two folders it is given have to be the deploy's own.
fresh; record; before=$(world)
run delete "$rec" "$site_rel" "$priv_rel"
check "a web root that is not a public_html is refused" 'refused && [ "$(world)" = "$before" ]'
run delete "$rec" "$web_rel" "$priv_rel/backups"
check "a private folder no publish uses is refused" 'refused && [ "$(world)" = "$before" ]'
run delete "$rec" "$web_rel" ""
check "a missing folder is refused" 'refused && [ "$(world)" = "$before" ]'
run erase "$rec"
check "a mode it does not have is refused" 'refused && [ "$(world)" = "$before" ]'
fresh; mkdir -p "$web/inside/retired"; cp "$priv/deployed.txt" "$web/inside/"; cp -r "$copy" "$web/inside/retired/"; record; before=$(world)
run delete "$rec" "$web_rel" "$web_rel/inside"
check "a private folder inside the web root is refused" 'refused && [ "$(world)" = "$before" ]'
fresh; mkdir -p "$priv/public_html"; record; before=$(world)
run delete "$rec" "$priv_rel/public_html" "$priv_rel"
check "a web root inside the private folder is refused" 'refused && [ "$(world)" = "$before" ]'

# 5. The second look: is the copy there.
fresh; mkdir -p "$site/retired-2026-12-16" "$site/retired-old/sub"; echo x > "$site/retired-old/sub/left.txt"; before=$(world); run check
check "while the copy is there, the look says so and fails" '[ $rc -ne 0 ] && has "^PUBLIC STILL THERE: $priv_rel/retired/$COPY holds 12 files in 2 subfolders, $bytes bytes$" && ! has "^PUBLIC GONE"'
check "it counts what is beside the web root under a retired name" 'has "^PUBLIC BESIDE THE WEB ROOT: folders named retired\*: 2\. Files in them: 1\.$"'
check "the look writes nothing and names nothing" '[ "$(world)" = "$before" ] && quiet'
record; run delete "$rec"; after=$(world); run check
check "after the delete, the look says the copy is gone and succeeds" '[ $rc -eq 0 ] && has "^PUBLIC GONE: $priv_rel/retired/$COPY is not on the host\.$" && ! has "STILL THERE" && has "^PUBLIC RETIRED FOLDER: there is no $priv_rel/retired$"'
check "and writes nothing" '[ "$(world)" = "$after" ]'

if [ "$(id -u)" != 0 ]; then  # a user who is not root can be shut out of a folder
  fresh; chmod 000 "$priv/retired"; run check
  check "a retired folder that cannot be read is not taken for a copy that is gone" 'refused && ! has "^PUBLIC GONE"'
  run record
  check "and nothing is recorded as already gone" 'refused && ! has "ALREADY GONE"'
  chmod 700 "$priv/retired"
fi

# 6. Where else the copy's names appear: read-only, and the names stay out of
#    the printed lines.
fresh linked; mkdir -p "$web/old/zq-media" "$home/notes"
echo "another file of that name" > "$web/old/zq-bravo.js"; echo x > "$home/notes/zq-kilo.woff"
i=0; while [ $i -lt 30 ]; do i=$((i+1)); mkdir -p "$web/p$i"; echo "page $i" > "$web/p$i/zq-alpha.html"; done
before=$(world); run names
check "the look for names runs" '[ $rc -eq 0 ]'
check "it writes nothing on the host" '[ "$(world)" = "$before" ]'
check "it counts the names, and how many are also elsewhere" 'has "^PUBLIC NAMES: distinct file and folder names in the copy: 14\. Names that something else in the account also has: 4\. Places with one of those names: 33\. "'
check "it looks behind the link at the top of the home folder" 'has "in the top folders of the account \(2\)\.$" && [ "$(named | grep -c "^looked in${tab}")" = 2 ]'
check "each name comes with how often it appears elsewhere" 'named | grep -qx "name${tab}30${tab}zq-alpha.html" && named | grep -qx "name${tab}1${tab}zq-media" && named | grep -qx "name${tab}1${tab}zq-kilo.woff" && named | grep -qx "name${tab}0${tab}zq-lima.map"'
check "and where, 25 places a name at most" '[ "$(named | grep -c "^also named so${tab}.*/zq-alpha.html$")" = 25 ] && named | grep -q "^also named so${tab}.*/notes/zq-kilo.woff$"'
check "the copy's own files are not among them" '! named | grep "^also named so" | grep -q "/retired/$COPY"'
check "the lines the workflow prints name nothing" 'quiet && [ -z "$errs" ]'

# 7. The look for the same content: plain files, and inside zip and tar
#    archives. Read-only.
fresh linked; record; run delete "$rec"
mkdir -p "$web/old" "$home/notes" "$aux/far"
printf 'retired demo file 2: zq-bravo.js\n' > "$web/old/renamed.txt"                 # the same content under another name
printf 'retired demo file 2: zq-bravo.jS\n' > "$web/old/near.txt"                    # the same size, other content
printf 'retired demo file 12: zq-media/zq-deep/zq-lima.map\n' > "$home/notes/kept.bin"
printf 'retired demo file 1: zq-alpha.html\n' > "$aux/far/far.bin"; ln -s "$aux/far" "$home/notes/link"   # behind a link lower down: not followed
mkdir -p "$aux/pack/a/b"; printf 'retired demo file 3: zq-charlie.css\n' > "$aux/pack/a/one.css"; printf 'retired demo file 9: zq-media/zq-deep/zq-india.js\n' > "$aux/pack/a/b/two.js"; echo "unrelated" > "$aux/pack/a/b/three.txt"
(cd "$aux/pack" && tar -czf "$priv/backups/20261101T000000Z.tgz" a && tar -cf "$web/old/plain.TAR" a/one.css)
have_zip=0
if command -v zip > /dev/null 2>&1 && php -r 'exit(class_exists("ZipArchive") ? 0 : 1);' 2> /dev/null; then
  have_zip=1; (cd "$aux/pack" && zip -q -r "$web/old/site.zip" a/b)
fi
echo "not really an archive" > "$web/old/thing.rar"; echo "not really a tar" > "$web/old/broken.tgz"
rm -rf "${aux:?}/pack"
all_files=$(find "$home" "$aux/sites" -type f | wc -l)
sizes=" $(printf '%s\n' $pairs | cut -d: -f1 | grep -vx 0 | sort -u | tr '\n' ' ')"
cands=$(find "$home" "$aux/sites" -type f -printf '%s\n' | while read -r s; do case "$sizes" in *" $s "*) echo x ;; esac; done | wc -l)
before=$(world); run scan "$pairs"
check "the look for the same content runs" '[ $rc -eq 0 ]'
check "it writes nothing on the host" '[ "$(world)" = "$before" ]'
check "it says how many files it looked at, and how many have a deleted file's size" 'has "^PUBLIC SCAN 1 of 3, the files of the account: looked at $((all_files)), in its top folders \(2\)\. With the size of a deleted file: $((cands))\. Places that could not be listed: 0\.$"'
check "it finds the two plain files with the same content, and not the one behind a lower link" 'has "^PUBLIC SCAN 2 of 3, those files read: with the same content as a deleted file: 2\. Could not be read: 0\.$"'
check "where they are is in the lines printed encrypted only" 'named | grep -qx "same content${tab}.*/old/renamed.txt" && named | grep -qx "same content${tab}.*/notes/kept.bin" && ! named | grep -q "near.txt" && ! named | grep -q "far.bin"'
if [ "$have_zip" = 1 ]; then
  check "it opens the tar and zip archives and counts the members with the same content" 'has "^PUBLIC SCAN 3 of 3, archives: found 5 \(zip, tar and the like\)\. Opened and read member by member: 3\. Members with the content of a deleted file: 4\. Not opened: 2\.$"'
  check "which archives is in the encrypted lines" 'named | grep -qx "same content inside${tab}2${tab}.*/backups/20261101T000000Z.tgz" && named | grep -qx "same content inside${tab}1${tab}.*/old/plain.TAR" && named | grep -qx "same content inside${tab}1${tab}.*/old/site.zip" && named | grep -qx "not opened${tab}.*/old/thing.rar" && named | grep -qx "not opened${tab}.*/old/broken.tgz"'
else
  check "it opens the tar archives and counts the members with the same content" 'has "^PUBLIC SCAN 3 of 3, archives: found 4 \(zip, tar and the like\)\. Opened and read member by member: 2\. Members with the content of a deleted file: 3\. Not opened: 2\.$"'
fi
check "the empty file is left out, and it says so" 'has "^PUBLIC NOTE: empty files among the deleted: 1\. "'
check "it says what counts as the same, and what it does not open" 'has "^PUBLIC NOTE: a file counts as the same when its size and its SHA-256 both match\. "'
check "the lines the workflow prints name nothing" 'quiet && [ -z "$errs" ]'
check "no archive was unpacked beside the script" '[ ! -e "$home/a" ] && [ ! -e "$here/a" ] && [ ! -e "/a" ]'
before=$(world)
run scan ""
check "a look with nothing to look for is refused" 'refused && [ "$(world)" = "$before" ]'
run scan "12:nothex 14:$zero"
check "a look given something that is not sizes and checksums is refused" 'refused && [ "$(world)" = "$before" ]'
run scan "x$pairs"
check "and so is a size that is not a number" 'refused && [ "$(world)" = "$before" ]'
fresh; record; before=$(world); run scan "$pairs"
check "run while the copy is still there, it says so and finds the copy's own files" '[ $rc -eq 0 ] && has "^PUBLIC NOTE: the copy is still on the host" && has "with the same content as a deleted file: 11\." && [ "$(world)" = "$before" ]'

# 7b. What those looks could not list, and whether anything is named as the
#     retired folder was. Its name is not written anywhere here: the script
#     holds a checksum of it, and this runs a copy that holds another name's.
tpin=$(printf '%s' "zq-gone" | sha256sum | cut -d' ' -f1)
sed "s/^PIN_NAME=.*/PIN_NAME=\"$tpin\"/; s/^PIN_LEN=.*/PIN_LEN=7/" "$del" > "$aux/gaps.sh"
fresh linked; mkdir -p "$web/old/zq-gone" "$home/notes" "$home/shut/inside"
echo x > "$home/notes/zq-gone"; echo x > "$home/notes/zq-gon"; echo x > "$home/shut/inside/f.txt"
printf x > "$home/notes/zq-two
lines"
before=$(world); shut=0
[ "$(id -u)" = 0 ] || { chmod 000 "$home/shut"; shut=1; }   # a user who is not root can be shut out of a folder
real=$del; del="$aux/gaps.sh"; run gaps; del=$real
[ "$shut" = 0 ] || chmod 700 "$home/shut"
check "the look for gaps runs, and writes nothing on the host" '[ $rc -eq 0 ] && [ "$(world)" = "$before" ]'
check "it counts what could not be listed" 'has "^PUBLIC GAPS: places find said it could not list: $shut\. Listed lines that are not a path: 1\. Folders the account may not read or enter: $shut\.$"'
check "what, and where, is in the lines printed encrypted only" 'named | grep -qx "not a path${tab}lines" && { [ "$shut" = 0 ] || { named | grep -q "^find said${tab}.*shut" && named | grep -q "^closed folder${tab}.*/shut$"; }; }'
check "it counts what is named as the retired folder was, by a checksum of the name" 'has "^PUBLIC FOLDER NAME: .* Of those, named as it was: 2\.$" && named | grep -qx "named as the folder${tab}.*/old/zq-gone" && named | grep -qx "named as the folder${tab}.*/notes/zq-gone" && ! named | grep -q "zq-gon$"'
check "the lines the workflow prints name nothing" 'quiet && [ -z "$errs" ]'
run gaps
check "with the script's own checksum, nothing in this account is named so" '[ $rc -eq 0 ] && has "Of those, named as it was: 0\.$" && [ "$(world)" = "$before" ]'

# 8. The runner's side: counts in the clear, names encrypted, and a delete
#    only against a record that arrived whole.
mkdir -p "$aux/bin" "$aux/rh"
cat > "$aux/bin/ssh" <<'STUB'
#!/usr/bin/env bash
# A stand-in for ssh: its options, the destination, then a command line that
# the far shell parses, as sshd hands it over.
while [ $# -gt 0 ]; do case "$1" in -o|-i|-p) shift 2 ;; -*) shift ;; *) break ;; esac; done
shift
[ -z "${FAKE_SSH_DOWN:-}" ] || { echo "ssh: connect to host zq-host.example port 22: Connection refused" >&2; exit 255; }
[ -z "${FAKE_SSH_BANNER:-}" ] || echo "Welcome to zq-host"
if [ -n "${FAKE_SSH_TAMPER:-}" ]; then
  HOME="$FAKE_HOME" bash -c "$*" | sed 's/zq-bravo\.js$/zq-bravo.jx/'
else
  HOME="$FAKE_HOME" bash -c "$*"
fi
STUB
chmod +x "$aux/bin/ssh"
openssl req -x509 -newkey rsa:2048 -nodes -keyout "$aux/t.key" -out "$aux/t.pem" -days 2 -subj "/CN=test" > /dev/null 2>&1
step() {  # step MODE: one step of the workflow, against the throwaway account
  sout=$(RUNNER_TEMP="$aux/rt" GITHUB_OUTPUT="$aux/gh" FAKE_HOME="$home" HOME="$aux/rh" PATH="$aux/bin:$PATH" \
         RETIRED_COPY_CERT="$aux/t.pem" RETIRED_COPY_SCRIPT="$del" bash "$runner" "$1" 2>&1); src=$?
}
newrun() { rm -rf "${aux:?}/rt" "${aux:?}/gh"; }
shown() { printf '%s\n' "$sout" | sed '/^-----BEGIN CMS-----$/,/^-----END CMS-----$/d'; }     # what a reader of the log sees
opened() {  # the encrypted part, read with the key
  printf '%s\n' "$sout" | sed -n '/^-----BEGIN CMS-----$/,/^-----END CMS-----$/p' > "$aux/part.cms"
  openssl cms -decrypt -inform PEM -in "$aux/part.cms" -inkey "$aux/t.key" 2> /dev/null
}
kept="$aux/rt/retired-copy"

fresh linked; mkdir -p "$web/old"; echo x > "$web/old/zq-bravo.js"; newrun; step record
check "runner: the record step succeeds" '[ $src -eq 0 ]'
check "runner: it prints the counts and the record's checksum" 'shown | grep -q "holds 12 files in 2 subfolders" && shown | grep -Eq "^The record arrived whole: 12 file lines, SHA-256 [0-9a-f]{64}\.$"'
check "runner: it keeps that checksum, and a size and a checksum for each file" 'grep -Eqx "[0-9a-f]{64}" "$kept/record.sha" && [ "$(wc -w < "$kept/pairs")" = 12 ] && ! grep -q "[^0-9a-f: ]" "$kept/pairs"'
check "runner: it tells the later steps the copy is there" 'grep -qx "present=1" "$aux/gh"'
check "runner: what a reader of the log sees names no file" '! shown | grep -q "zq-"'
check "runner: the file lines are there encrypted, and open with the key" '[ "$(opened | grep -c "${tab}zq-")" = 12 ]'
check "runner: nothing that names a file is kept for the next step" '! grep -rq "zq-" "$aux/rt"'
step names
check "runner: the look for names prints its count, and where is encrypted" '[ $src -eq 0 ] && shown | grep -q "^NAMES: distinct file and folder names in the copy: 14\." && ! shown | grep -q "zq-" && opened | grep -q "^also named so${tab}.*/old/zq-bravo.js$"'
step delete
check "runner: the delete step deletes the copy" '[ $src -eq 0 ] && [ ! -e "$copy" ] && shown | grep -q "^DELETED at 20"'
step check
check "runner: the second look sees it gone" '[ $src -eq 0 ] && shown | grep -q "^GONE: "'
step scan
check "runner: the look for the same content runs from what the record kept" '[ $src -eq 0 ] && shown | grep -q "^SCAN 3 of 3, archives: " && ! shown | grep -q "zq-"'
step gaps
check "runner: the look for gaps prints its counts" '[ $src -eq 0 ] && shown | grep -q "^GAPS: places find said it could not list: " && shown | grep -q "^FOLDER NAME: " && ! shown | grep -q "zq-"'
step delete
check "runner: a second delete step does not call that a delete" '[ $src -ne 0 ]'

fresh; newrun; step delete
check "runner: with no record, the delete step refuses and the copy stays" '[ $src -ne 0 ] && shown | grep -q "There is no record of the copy" && [ "$(find "$copy" -type f | wc -l)" = 12 ]'
step scan
check "runner: with no record, there is nothing to look for" '[ $src -ne 0 ]'
fresh; newrun; FAKE_SSH_TAMPER=1 step record
check "runner: a record changed on the way is not accepted" '[ $src -ne 0 ] && shown | grep -q "did not arrive whole" && [ ! -e "$kept/record.sha" ] && [ ! -e "$kept/pairs" ]'
step delete
check "runner: and nothing is deleted after it" '[ $src -ne 0 ] && [ "$(find "$copy" -type f | wc -l)" = 12 ]'
fresh; rm -f "${copy:?}/zq-charlie.css"; newrun; step record
check "runner: a copy with a file missing is not accepted" '[ $src -ne 0 ] && shown | grep -q "holds 11 files, not the 12" && [ ! -e "$kept/record.sha" ]'
fresh; newrun; FAKE_SSH_BANNER=1 step record
check "runner: a line the host adds takes no part in the record" '[ $src -eq 0 ] && shown | grep -q "not part of the record: 1 " && ! shown | grep -q "zq-" && opened | grep -q "Welcome to zq-host"'
FAKE_SSH_BANNER=1 step delete
check "runner: and the delete still goes through" '[ $src -eq 0 ] && [ ! -e "$copy" ]'
fresh; newrun; FAKE_SSH_DOWN=1 step record
check "runner: a host that cannot be reached fails the step, and what ssh said is encrypted" '[ $src -ne 0 ] && ! shown | grep -q "zq-host" && opened | grep -q "Connection refused" && [ ! -e "$kept/record.sha" ]'
fresh; newrun; step record; printf 'retired demo file 2: zq-bravo.jS\n' > "$copy/zq-bravo.js"; before=$(world); step delete
check "runner: a copy that changed after the record is not deleted" '[ $src -ne 0 ] && shown | grep -q "REFUSING: the copy no longer matches the record" && [ "$(world)" = "$before" ]'
step check
check "runner: and the second look fails, saying it is still there" '[ $src -ne 0 ] && shown | grep -q "^STILL THERE: "'
fresh; mv "$copy" "$aux/kept"; newrun; step record
check "runner: a copy already gone is said so, and the delete is not asked for" '[ $src -eq 0 ] && grep -qx "present=0" "$aux/gh" && [ ! -e "$kept/record.sha" ]'
step check
check "runner: the second look agrees" '[ $src -eq 0 ]'
rm -rf "${aux:?}/kept"
sout=$(bash "$runner" erase 2>&1); src=$?
check "runner: a mode it does not have is refused" '[ $src -ne 0 ]'

# 9. The host's tools. The record and the delete need only these, and the
#    checksum comes from whichever of three the host has; with none, nothing
#    is deleted.
tools="bash find sort wc awk cut cat date tr dirname rmdir chmod"
only() {  # only <checksum tool or none>: record, then delete, with nothing else on the PATH
  fresh; mkdir -p "$home/min"
  for t in $tools $1; do [ "$t" = none ] || ln -s "$(command -v "$t")" "$home/min/$t"; done
  out=$(PATH="$home/min" HOME="$home" "$home/min/bash" -s -- record "$web_rel" "$priv_rel" < "$del" 2> "$aux/err"); rc=$?; errs=$(cat "$aux/err")
  rec=$(pub | sed -n 's/^PUBLIC RECORD: .* is \([0-9a-f]\{64\}\)$/\1/p'); rec_rc=$rc
  out=$(PATH="$home/min" HOME="$home" "$home/min/bash" -s -- delete "$web_rel" "$priv_rel" "${rec:-$zero}" < "$del" 2> "$aux/err"); rc=$?; errs=$(cat "$aux/err")
}
fresh; record; plain=$rec
only sha256sum
check "it needs no tool beyond: $tools, and one for the checksum" '[ $rec_rc -eq 0 ] && [ $rc -eq 0 ] && [ ! -e "$copy" ] && [ -z "$errs" ]'
only openssl
check "with openssl as the only checksum tool, it works" '[ $rec_rc -eq 0 ] && [ $rc -eq 0 ] && [ ! -e "$copy" ] && [ ${#rec} = 64 ]'
if command -v php > /dev/null 2>&1; then
  only php
  check "with php as the only checksum tool, it works" '[ $rec_rc -eq 0 ] && [ $rc -eq 0 ] && [ ! -e "$copy" ] && [ ${#rec} = 64 ]'
fi
only none
check "with no checksum tool it refuses, and nothing is deleted" '[ $rec_rc -ne 0 ] && [ $rc -ne 0 ] && [ "$(find "$copy" -type f | wc -l)" = 12 ] && has "no tool to make a SHA-256"'
if command -v mawk > /dev/null 2>&1; then  # the same with another awk
  fresh linked; mkdir -p "$home/shim" "$web/old"; ln -s "$(command -v mawk)" "$home/shim/awk"; printf 'retired demo file 2: zq-bravo.js\n' > "$web/old/zq-bravo.js"
  m() { out=$(PATH="$home/shim:$PATH" HOME="$home" bash -s -- "$1" "$web_rel" "$priv_rel" "${2-}" < "$del" 2> "$aux/err"); rc=$?; errs=$(cat "$aux/err"); }
  m record; mrec=$(pub | sed -n 's/^PUBLIC RECORD: .* is \([0-9a-f]\{64\}\)$/\1/p'); mpairs=$(named | awk -F'\t' '{ printf "%s%s:%s", (NR > 1 ? " " : ""), $2, $1 }'); mlines=$(named)
  check "another awk: the record is the same shape" '[ $rc -eq 0 ] && [ "$(printf "%s\n" "$mlines" | sha256sum | cut -d" " -f1)" = "$mrec" ] && [ "$(printf "%s\n" "$mlines" | grep -c .)" = 12 ]'
  m names
  check "another awk: the look for names counts the same" '[ $rc -eq 0 ] && has "^PUBLIC NAMES: distinct file and folder names in the copy: 14\. Names that something else in the account also has: 1\. Places with one of those names: 1\. "'
  m delete "$mrec"
  check "another awk: the delete goes through" '[ $rc -eq 0 ] && [ ! -e "$copy" ]'
  m scan "$mpairs"
  check "another awk: the look for the same content finds the one file" '[ $rc -eq 0 ] && has "with the same content as a deleted file: 1\." && named | grep -qx "same content${tab}.*/old/zq-bravo.js"'
  m gaps
  check "another awk: the look for gaps counts the same" '[ $rc -eq 0 ] && has "^PUBLIC GAPS: places find said it could not list: 0\. Listed lines that are not a path: 0\. " && has "named as it was: 0\.$"'
fi

# 10. What the files themselves say.
code=$(grep -v '^ *#' "$del")
check "the server script has no recursive delete, and removes only by find, in the copy" '! printf "%s\n" "$code" | grep -Eq "(^|[^a-z])rm( |$)" && [ "$(printf "%s\n" "$code" | grep -c -- "-delete")" = 2 ] && [ "$(printf "%s\n" "$code" | grep -- "-delete" | grep -c "find \"\$real_dir\" ")" = 2 ]'
check "it moves and copies nothing, and runs nothing it was handed" '! printf "%s\n" "$code" | grep -Eq "(^|[^a-z])(mv|cp|eval|xargs|source) |-exec |-execdir|-ok |-okdir"'
check "it has no process substitution and no here-document" '! printf "%s\n" "$code" | grep -Eq "<\(|>\(|<<"'
check "its find never follows links" '! printf "%s\n" "$code" | grep -Eq "find (-L|-H)|-follow"'
check "the one place it writes outside a delete is a messages file beside the copy" '[ "$(printf "%s\n" "$code" | grep -c " > \"")" = 1 ] && printf "%s\n" "$code" | grep " > \"" | grep -q "delete-errors.txt"'
check "the workflow starts by hand only, from main only, and reads the repository only" 'grep -q "^  workflow_dispatch:$" "$flow" && ! grep -Eq "^  (push|pull_request|schedule):" "$flow" && grep -q "if: github.ref == .refs/heads/main." "$flow" && grep -A1 "^permissions:" "$flow" | grep -q "contents: read"'
order=$(grep -o 'delete_retired_copy_run.sh [a-z]*' "$flow" | cut -d' ' -f2 | tr '\n' ' ')
check "its steps run in order: record, names, delete, check, scan, gaps" '[ "$order" = "record names delete check scan gaps " ]'
check "the delete step runs only when the record found the copy" 'grep -B2 "delete_retired_copy_run.sh delete" "$flow" | grep -q "if: steps.record.outputs.present == .1."'
check "the three extra looks cannot fail the run" '[ "$(grep -c "continue-on-error: true" "$flow")" = 3 ] && grep -B4 "delete_retired_copy_run.sh names" "$flow" | grep -q "continue-on-error: true" && grep -B4 "delete_retired_copy_run.sh scan" "$flow" | grep -q "continue-on-error: true" && grep -B4 "delete_retired_copy_run.sh gaps" "$flow" | grep -q "continue-on-error: true"'
check "the deploy key is removed whatever happens" 'grep -A4 "name: Clean up" "$flow" | grep -q "if: always()" && grep -q "rm -f ~/.ssh/deploy_key" "$flow"'
check "the secrets go to the key step only" '[ "$(grep -c "secrets\." "$flow")" = 2 ]'
check "the certificate is a certificate, and no key is in the repository beside it" 'grep -q "BEGIN CERTIFICATE" "$cert" && ! grep -l "PRIVATE KEY" "$cert" "$del" "$runner" "$flow" > /dev/null'
check "the runner prints named lines only encrypted" '[ "$(grep -c "cat \"\$named\"\|cat \"\$err\"" "$runner")" = 2 ] && grep -q "openssl cms -encrypt -binary -aes-256-cbc" "$runner" && ! grep -Eq "set -[a-z]*x" "$runner" "$del" "$flow"'

if [ "$fails" -ne 0 ]; then echo "$fails of $n checks failed"; exit 1; fi
echo "all $n checks passed"
