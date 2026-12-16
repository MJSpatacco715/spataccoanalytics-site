#!/usr/bin/env bash
# Runs ON THE SERVER, fed over SSH by the one-time "Delete retired demo copy"
# workflow (scripts/delete_retired_copy_run.sh):
#   ssh ... bash -s -- MODE WEB_ROOT PRIVATE_DIR [EXPECT] < scripts/delete_retired_copy.sh
#
# Deletes the one copy of the retired demo folder that the earlier one-time move
# left at PRIVATE_DIR/retired/<COPY>, and nothing else. COPY is fixed below: no
# argument names a path to delete.
#
#   record   reads only. Says what the copy holds, then prints one line for
#            each file in it: SHA-256, size in bytes, the time it last changed,
#            its path inside the copy.
#   names    reads only. Says where else in the account something has the name
#            of a file or a folder of the copy.
#   delete   EXPECT is the SHA-256 of the file lines "record" printed. The copy
#            is read again and must give the same lines; only then are its
#            files, and then its emptied folders, removed.
#   check    reads only. Says whether the copy is still on the host.
#   scan     reads only. EXPECT is the deleted files as "bytes:sha256" pairs.
#            Looks through the account's files, and inside its zip and tar
#            archives, for anything with the same content.
#   gaps     reads only. Says what those looks could not list, and whether
#            anything in the account is named as the retired folder was.
#
# Two kinds of line come out, all on standard output:
#   PUBLIC ...       counts, checksums and reasons. The workflow prints these.
#   every other line names a file or a folder on the host. The run log of a
#                    public repository is public, so the workflow prints those
#                    encrypted only, and standard error with them.
#
# What it guarantees:
#   - the copy must be a real folder at PRIVATE_DIR/retired/<COPY>, with no
#     symbolic link at its place or on the way to it, in the private folder a
#     publish uses (it holds deployed.txt), outside the web root;
#   - it must hold exactly FILES files, nothing that is neither a file nor a
#     folder, and no name with a control character;
#   - it must still match the record taken of it, file for file, byte for byte;
#   - files are removed one by one and folders only once empty: there is no
#     recursive delete here;
#   - when the copy is already gone it changes nothing and ends cleanly;
#   - record, names, check, scan and gaps write nothing on the host.
#
# No process substitution and no here-document: the host's shell has no /dev/fd
# (see scripts/remote_deploy.sh).
set -euo pipefail
set -f
COPY="demo-20261216T161503Z"
FILES=12
# The retired folder's own name is not written in this repository: its length
# and the SHA-256 of it are, so that "gaps" can look for it.
PIN_NAME="ad2ae024adda51fe166af21257c9fba7acc9f3deb91182681ee8bbe8e087eb95"
PIN_LEN=7

nl='
'
tab=$(printf '\t')
old_ifs=$IFS
step="starting"; said=""
# A stop nobody explained (a tool missing, a folder that cannot be read) still
# says where it happened, without naming anything.
trap 'rc=$?; if [ "$rc" != 0 ] && [ -z "$said" ]; then echo "PUBLIC FAILED: the script stopped while $step (status $rc)"; fi' EXIT
refuse() { said=1; echo "PUBLIC REFUSING: $1"; exit 1; }

mode="${1:-}"; web_rel="${2:-}"; priv_rel="${3:-}"; expect="${4:-}"
case "$mode" in record|names|delete|check|scan|gaps) ;; *) refuse "expected MODE (record, names, delete, check, scan or gaps) WEB_ROOT PRIVATE_DIR [EXPECT]" ;; esac
[ -n "$web_rel" ] && [ -n "$priv_rel" ] || refuse "expected MODE WEB_ROOT PRIVATE_DIR [EXPECT]"
case "$COPY" in
  demo-[0-9][0-9][0-9][0-9][0-9][0-9][0-9][0-9]T[0-9][0-9][0-9][0-9][0-9][0-9]Z) ;;
  *) refuse "the copy's name is not a retired copy's name" ;;
esac
case "$web_rel" in /*) web="$web_rel" ;; *) web="$HOME/$web_rel" ;; esac
case "$priv_rel" in /*) priv="$priv_rel" ;; *) priv="$HOME/$priv_rel" ;; esac

step="checking the two folders it was given"
case "$web" in */public_html) ;; *) refuse "the web root does not end in public_html" ;; esac
[ -d "$web" ] || refuse "the web root does not exist"
[ -d "$priv" ] || refuse "the private folder does not exist"
[ -f "$priv/deployed.txt" ] || refuse "the private folder is not the one a publish uses (it has no deployed.txt)"
real_web=$(cd "$web" 2> /dev/null && pwd -P) || refuse "the web root cannot be entered"
real_priv=$(cd "$priv" 2> /dev/null && pwd -P) || refuse "the private folder cannot be entered"
case "$real_priv/" in "$real_web"/*) refuse "the private folder is inside the web root" ;; esac
case "$real_web/" in "$real_priv"/*) refuse "the web root is inside the private folder" ;; esac

holder="$priv/retired"
dir="$holder/$COPY"
name="$priv_rel/retired/$COPY"

sha() {  # SHA-256 of standard input, in hex, by whichever tool the host has
  if command -v sha256sum > /dev/null 2>&1; then sha256sum | cut -d' ' -f1
  elif command -v openssl > /dev/null 2>&1; then openssl dgst -sha256 -r | cut -d' ' -f1
  elif command -v php > /dev/null 2>&1; then php -r 'echo hash("sha256", stream_get_contents(STDIN));'
  else cat > /dev/null; echo "no-sha256-tool"; fi
}
is_sha() { case "$1" in *[!0-9a-f]*|"") return 1 ;; esac; [ "${#1}" = 64 ]; }
count() { awk 'length($0) { n++ } END { print n + 0 }'; }  # lines that are not empty

others() {  # what is under PRIVATE_DIR/retired, in numbers only
  local n c
  if [ -d "$holder" ] && [ ! -L "$holder" ]; then
    n=$(find "$holder" -mindepth 1 -maxdepth 1 2> /dev/null | wc -l) || true
    c=$(find "$holder" -mindepth 1 -maxdepth 1 -type d -name 'demo-*' 2> /dev/null | wc -l) || true
    echo "PUBLIC RETIRED FOLDER: $priv_rel/retired is there. Entries in it: $((n)). Retired copies among them: $((c))."
  else
    echo "PUBLIC RETIRED FOLDER: there is no $priv_rel/retired"
  fi
}

read_copy() {  # checks the copy's place, then sets N_FILES, N_DIRS, N_OTHER, BYTES, LINES (one line a file) and PRINT (the SHA-256 of LINES)
  local odd bad n_lines probe
  step="reading the copy"
  probe=$(printf '' | sha) || true
  is_sha "$probe" || refuse "the host has no tool to make a SHA-256 with"
  [ ! -L "$holder" ] || refuse "a symbolic link is at the retired folder's place"
  [ ! -L "$dir" ] || refuse "a symbolic link is at the copy's place"
  [ -d "$dir" ] || refuse "what is at the copy's place is not a folder"
  real_dir=$(cd "$dir" 2> /dev/null && pwd -P) || refuse "the copy cannot be entered"
  [ "$real_dir" = "$real_priv/retired/$COPY" ] || refuse "the copy is reached through a symbolic link, or is not at its place in the private folder"
  odd=$(find "$real_dir" -name '*[[:cntrl:]]*' -print0 2> /dev/null | tr -cd '\000' | wc -c) || refuse "the copy cannot be listed"
  [ "$((odd))" = 0 ] || refuse "the copy holds $((odd)) names with a control character, which cannot be listed safely"
  N_FILES=$(find "$real_dir" -type f 2> /dev/null | wc -l) || refuse "the copy cannot be listed"
  N_DIRS=$(find "$real_dir" -mindepth 1 -type d 2> /dev/null | wc -l) || refuse "the copy cannot be listed"
  N_OTHER=$(find "$real_dir" ! -type f ! -type d 2> /dev/null | wc -l) || refuse "the copy cannot be listed"
  N_FILES=$((N_FILES)); N_DIRS=$((N_DIRS)); N_OTHER=$((N_OTHER))
  LINES=""; BYTES=0
  if [ "$N_FILES" != 0 ]; then
    LINES=$( (cd "$real_dir" && find . -type f 2> /dev/null | LC_ALL=C sort) | while IFS= read -r f; do
        f=${f#./}
        h=$( { sha < "$real_dir/$f"; } 2> /dev/null ) || h="unreadable"
        s=$( { wc -c < "$real_dir/$f"; } 2> /dev/null ) || s=-1
        t=$(date -u -r "$real_dir/$f" +%Y-%m-%dT%H:%M:%SZ 2> /dev/null) || t="-"
        printf '%s\t%s\t%s\t%s\n' "$h" "$((s))" "$t" "$f"
      done) || refuse "the copy's files cannot be listed"
    bad=$(printf '%s\n' "$LINES" | awk -F'\t' 'NF != 4 || length($1) != 64 || $1 ~ /[^0-9a-f]/ || $2 !~ /^[0-9]+$/ { b++ } END { print b + 0 }')
    n_lines=$(printf '%s\n' "$LINES" | count)
    [ "$bad" = 0 ] || refuse "$bad of the copy's files could not be read"
    [ "$n_lines" = "$N_FILES" ] || refuse "the list of the copy's files does not add up"
    BYTES=$(printf '%s\n' "$LINES" | awk -F'\t' '{ s += $2 } END { printf "%.0f", s }')
  fi
  PRINT=$(printf '%s\n' "$LINES" | sha)
  is_sha "$PRINT" || refuse "the record of the copy could not be made"
}

roots() {  # sets ROOTS, one folder a line: where the account's files are
  local all c t links
  step="finding the account's folders"
  real_home=$(cd "$HOME" 2> /dev/null && pwd -P) || refuse "the home folder cannot be entered"
  all="$real_home"
  # A link at the top of the home folder to a folder the account owns is
  # followed once: the host keeps the sites behind one. No other link is.
  links=$(find "$real_home" -mindepth 1 -maxdepth 1 -type l 2> /dev/null) || true
  IFS=$nl
  for c in $links; do
    if [ -d "$c" ] && [ -O "$c" ]; then
      t=$(cd "$c" 2> /dev/null && pwd -P) || continue
      all="$all$nl$t"
    fi
  done
  IFS=$old_ifs
  all="$all$nl$(dirname "$real_web")$nl$real_priv"
  # Without a folder that is inside another one, or there twice.
  ROOTS=$(printf '%s\n' "$all" | awk '
    { r[NR] = $0 }
    END {
      for (i = 1; i <= NR; i++) {
        keep = (r[i] != "" && r[i] != "/")
        for (j = 1; j <= NR && keep; j++) {
          if (i == j || r[j] == "" || r[j] == "/") continue
          if (r[i] == r[j]) { if (j < i) keep = 0 }
          else if (index(r[i] "/", r[j] "/") == 1) keep = 0
        }
        if (keep) print r[i]
      }
    }')
  [ -n "$ROOTS" ] || refuse "there is no folder to look through"
  N_ROOTS=$(printf '%s\n' "$ROOTS" | count)
}

# A retired folder that cannot be read would look the same as a copy that is gone.
if [ -d "$holder" ] && [ ! -L "$holder" ]; then
  [ -r "$holder" ] && [ -x "$holder" ] || refuse "the retired folder cannot be read, so it cannot be said whether the copy is there"
fi
present=1
if [ ! -e "$dir" ] && [ ! -L "$dir" ]; then present=0; fi

if [ "$present" = 0 ]; then
  case "$mode" in record|names|delete)
    echo "PUBLIC ALREADY GONE: $name is not on the host. Nothing was read or removed."
    others
    exit 0 ;;
  esac
fi

if [ "$mode" = record ]; then
  read_copy
  echo "PUBLIC BEFORE: $name holds $N_FILES files in $N_DIRS subfolders (entries that are neither: $N_OTHER), $BYTES bytes"
  echo "PUBLIC RECORD: the SHA-256 of the $N_FILES file lines is $PRINT"
  [ "$N_FILES" = "$FILES" ] || echo "PUBLIC NOTE: the copy was made with $FILES files, so a delete of this would be refused"
  [ "$N_OTHER" = 0 ] || echo "PUBLIC NOTE: an entry that is neither a file nor a folder is in the copy, so a delete of this would be refused"
  others
  [ -z "$LINES" ] || printf '%s\n' "$LINES"
  exit 0
fi

if [ "$mode" = names ]; then
  read_copy
  roots
  step="looking for the copy's names elsewhere"
  names=$( (cd "$real_dir" && find . -mindepth 1 \( -type f -o -type d \) 2> /dev/null) | awk -F/ '{ print $NF }' | LC_ALL=C sort -u) || refuse "the copy cannot be listed"
  n_names=$(printf '%s\n' "$names" | count)
  IFS=$nl; set -- $ROOTS; IFS=$old_ifs
  printf '%s\n' "$ROOTS" | awk 'length($0) { print "looked in\t" $0 }'
  find "$@" \( -type f -o -type d \) -print 2>&1 | SKIP="$real_dir" NAMES="$names" awk -v n_names="$n_names" -v n_roots="$N_ROOTS" -v cap=25 '
    BEGIN { n = split(ENVIRON["NAMES"], a, "\n"); for (i = 1; i <= n; i++) if (a[i] != "") want[a[i]] = 1; skip = ENVIRON["SKIP"] }
    substr($0, 1, 1) != "/" { err++; next }
    $0 == skip || index($0, skip "/") == 1 { next }
    {
      seen++
      m = split($0, part, "/"); base = part[m]
      if (base in want) { hit[base]++; places++; if (hit[base] <= cap) print "also named so\t" $0 }
    }
    END {
      for (b in want) { if (b in hit) shared++; print "name\t" (hit[b] + 0) "\t" b }
      print "PUBLIC NAMES: distinct file and folder names in the copy: " n_names ". Names that something else in the account also has: " (shared + 0) ". Places with one of those names: " (places + 0) ". Files and folders looked at: " (seen + 0) ", in the top folders of the account (" n_roots ")."
      if (err) print "PUBLIC NOTE: places that could not be listed: " err
      print "PUBLIC NOTE: a common name, such as a page index file, is expected to appear elsewhere. Which names, and where, is in the encrypted part: 25 places a name at most."
    }' || true
  exit 0
fi

if [ "$mode" = delete ]; then
  is_sha "$expect" || refuse "a delete needs the SHA-256 of the record, 64 hex characters"
  read_copy
  [ "$N_FILES" = "$FILES" ] || refuse "the copy holds $N_FILES files, not the $FILES it was made with"
  [ "$N_OTHER" = 0 ] || refuse "the copy holds $N_OTHER entries that are neither files nor folders"
  [ "$PRINT" = "$expect" ] || refuse "the copy no longer matches the record taken of it: a file was added, removed or changed"
  echo "PUBLIC BEFORE: $name holds $N_FILES files in $N_DIRS subfolders, $BYTES bytes, and matches the record ($PRINT)"
  step="removing the copy's files"
  # Files first, one by one; then folders, deepest first, and only once empty.
  # Anything the removal says names files, so it is kept on the host and not printed.
  # A folder of the copy that its owner may not write to would keep its files,
  # so the copy is opened to its owner first. It holds files and folders only.
  chmod -R u+rwX "$real_dir" 2> /dev/null || true
  rc=0
  out_f=$(find "$real_dir" -type f -delete 2>&1) || rc=$?
  out_d=$(find "$real_dir" -depth -type d -delete 2>&1) || rc=$?
  if [ -n "$out_f$out_d" ]; then
    printf '%s\n%s\n' "$out_f" "$out_d" > "$holder/$COPY.delete-errors.txt" || true
    echo "PUBLIC NOTE: the removal said something. It names files, so it is kept on the host in $priv_rel/retired/$COPY.delete-errors.txt and not printed here."
  fi
  if [ -e "$dir" ] || [ -L "$dir" ]; then
    left=$(find "$dir" -type f 2> /dev/null | wc -l) || true
    said=1
    echo "PUBLIC FAILED: $name is still on the host, with $((left)) files (the removal ended with status $rc)"
    exit 1
  fi
  echo "PUBLIC DELETED at $(date -u +%Y-%m-%dT%H:%M:%SZ): $N_FILES files ($BYTES bytes) and $((N_DIRS + 1)) folders. $name is no longer on the host."
  # The folder the copy was kept in goes too, when nothing else is in it.
  if rmdir "$holder" 2> /dev/null; then
    echo "PUBLIC RETIRED FOLDER: $priv_rel/retired was left empty and was removed"
  else
    others
  fi
  exit 0
fi

if [ "$mode" = check ]; then
  step="looking for the copy"
  still=0
  if [ "$present" = 0 ]; then
    echo "PUBLIC GONE: $name is not on the host."
  else
    read_copy
    echo "PUBLIC STILL THERE: $name holds $N_FILES files in $N_DIRS subfolders, $BYTES bytes"
    still=1
  fi
  others
  parent=$(dirname "$real_web")
  b_dirs=$(find "$parent" -mindepth 1 -maxdepth 1 -type d -name 'retired*' 2> /dev/null | wc -l) || true
  b_files=$(find "$parent" -mindepth 2 -path "$parent/retired*" -type f 2> /dev/null | wc -l) || true
  echo "PUBLIC BESIDE THE WEB ROOT: folders named retired*: $((b_dirs)). Files in them: $((b_files))."
  if [ "$still" = 1 ]; then said=1; exit 1; fi
  exit 0
fi

if [ "$mode" = gaps ]; then
  roots
  step="looking for what the looks could not list"
  IFS=$nl; set -- $ROOTS; IFS=$old_ifs
  printf '%s\n' "$ROOTS" | awk 'length($0) { print "looked in\t" $0 }'
  # What find itself says it could not list.
  by_find=$(find "$@" \( -type f -o -type d \) -print 2>&1 > /dev/null) || true
  # Listed lines that are not a path: the rest of a name with a line break in it.
  not_path=$(find "$@" \( -type f -o -type d \) -print 2> /dev/null | awk 'substr($0, 1, 1) != "/"') || true
  # Folders the account may not read or enter: owner, mode, path.
  closed=$(find "$@" -type d \( ! -readable -o ! -executable \) -printf '%u\t%m\t%p\n' 2> /dev/null) || true
  echo "PUBLIC GAPS: places find said it could not list: $(printf '%s\n' "$by_find" | count). Listed lines that are not a path: $(printf '%s\n' "$not_path" | count). Folders the account may not read or enter: $(printf '%s\n' "$closed" | count)."
  printf '%s\n' "$by_find" | awk 'length($0) { print "find said\t" $0 }'
  printf '%s\n' "$not_path" | awk 'length($0) { print "not a path\t" $0 }'
  printf '%s\n' "$closed" | awk 'length($0) { print "closed folder\t" $0 }'
  # Anything in the account named as the retired folder was: a name of the
  # same length is compared by its SHA-256.
  step="looking for the retired folder's name"
  same_len=$(find "$@" -print 2> /dev/null | awk -F/ -v n="$PIN_LEN" 'length($NF) == n { print $NF "\t" $0 }') || true
  as_named=$(printf '%s\n' "$same_len" | while IFS="$tab" read -r base path; do
      [ -n "$base" ] || continue
      [ "$(printf '%s' "$base" | sha)" = "$PIN_NAME" ] || continue
      printf '%s\n' "$path"
    done) || true
  echo "PUBLIC FOLDER NAME: files and folders in the account with a name as long as the retired folder's: $(printf '%s\n' "$same_len" | count). Of those, named as it was: $(printf '%s\n' "$as_named" | count)."
  printf '%s\n' "$as_named" | awk 'length($0) { print "named as the folder\t" $0 }'
  exit 0
fi

# scan: any other file in the account with the content of a deleted file. Only
# a file of the same size can be one, so only those are read.
step="reading what to look for"
pairs=""; empties=0
for p in $expect; do
  s=${p%%:*}; h=${p#*:}
  case "$s" in *[!0-9]*|"") refuse "EXPECT for a scan is a list of bytes:sha256 pairs" ;; esac
  is_sha "$h" || refuse "EXPECT for a scan is a list of bytes:sha256 pairs"
  if [ "$s" = 0 ]; then empties=$((empties + 1)); else pairs="$pairs $s:$h"; fi
done
pairs=${pairs# }
[ -n "$pairs" ] || refuse "a scan needs the deleted files as bytes:sha256 pairs"
[ "$present" = 0 ] || echo "PUBLIC NOTE: the copy is still on the host, so its own files are among what is found"
[ "$empties" = 0 ] || echo "PUBLIC NOTE: empty files among the deleted: $empties. An empty file has no content to look for, so it is left out."
find "$real_priv" -maxdepth 0 -printf '' > /dev/null 2>&1 || refuse "this host's find cannot print sizes, so the look was not made"
roots
sizes=$(printf '%s\n' $pairs | cut -d: -f1 | LC_ALL=C sort -u | tr '\n' ' ')
hashes=$(printf '%s\n' $pairs | cut -d: -f2 | LC_ALL=C sort -u | tr '\n' ' ')
IFS=$nl; set -- $ROOTS; IFS=$old_ifs
printf '%s\n' "$ROOTS" | awk 'length($0) { print "looked in\t" $0 }'

step="listing the account's files"
picked=$(find "$@" -type f -printf '%s\t%p\n' 2>&1 | awk -v sizes="$sizes" '
  BEGIN { n = split(sizes, s, " "); for (i = 1; i <= n; i++) if (s[i] != "") want[s[i]] = 1 }
  {
    t = index($0, "\t"); size = substr($0, 1, t - 1); path = substr($0, t + 1)
    if (t < 2 || size ~ /[^0-9]/ || substr(path, 1, 1) != "/") { err++; next }
    total++
    if (size in want) print "cand\t" path
    low = tolower(path)
    if (low ~ /\.(zip|tar|tgz|tbz|tbz2|txz|rar|7z)$/ || low ~ /\.tar\.(gz|bz2|xz)$/) print "arch\t" path
  }
  END { print "total\t" total + 0; print "err\t" err + 0 }') || true
total=$(printf '%s\n' "$picked" | awk -F'\t' '$1 == "total" { print $2 }')
err=$(printf '%s\n' "$picked" | awk -F'\t' '$1 == "err" { print $2 }')
cands=$(printf '%s\n' "$picked" | awk -F'\t' '$1 == "cand" { print substr($0, 6) }')
archs=$(printf '%s\n' "$picked" | awk -F'\t' '$1 == "arch" { print substr($0, 6) }')
n_cands=$(printf '%s\n' "$cands" | count)
n_archs=$(printf '%s\n' "$archs" | count)
# Each part is said as it finishes, so a look that is cut short still says how far it got.
echo "PUBLIC SCAN 1 of 3, the files of the account: looked at $((total)), in its top folders ($N_ROOTS). With the size of a deleted file: $n_cands. Places that could not be listed: $((err))."

step="reading the files of the same size"
found=$(printf '%s\n' "$cands" | while IFS= read -r f; do
    [ -n "$f" ] || continue
    h=$( { sha < "$f"; } 2> /dev/null ) || { printf 'unread\t%s\n' "$f"; continue; }
    s=$( { wc -c < "$f"; } 2> /dev/null ) || { printf 'unread\t%s\n' "$f"; continue; }
    printf '%s:%s\t%s\n' "$((s))" "$h" "$f"
  done) || true
same=$(printf '%s\n' "$found" | PAIRS="$pairs" awk -F'\t' 'BEGIN { n = split(ENVIRON["PAIRS"], w, " "); for (i = 1; i <= n; i++) ok[w[i]] = 1 } ($1 in ok) { print substr($0, length($1) + 2) }')
unread=$(printf '%s\n' "$found" | awk -F'\t' '$1 == "unread" { print substr($0, 8) }')
n_same=$(printf '%s\n' "$same" | count)
n_unread=$(printf '%s\n' "$unread" | count)
echo "PUBLIC SCAN 2 of 3, those files read: with the same content as a deleted file: $n_same. Could not be read: $n_unread."
printf '%s\n' "$same" | awk 'length($0) { print "same content\t" $0 }'
printf '%s\n' "$unread" | awk 'length($0) { print "not read\t" $0 }'

step="opening the archives"
# A tar archive hands each member to sha256sum, from a folder where nothing can
# be written; a zip archive is read member by member by PHP. Neither is unpacked.
looked=$(printf '%s\n' "$archs" | while IFS= read -r a; do
    [ -n "$a" ] || continue
    low=$(printf '%s' "$a" | tr 'A-Z' 'a-z')
    case "$low" in
      *.zip)
        res=$(WANT_PAIRS="$pairs" php -r '
          $want = array();
          foreach (preg_split("/ +/", trim((string) getenv("WANT_PAIRS"))) as $p) { if ($p !== "") { $want[$p] = 1; } }
          $sizes = array();
          foreach ($want as $p => $one) { $sizes[substr($p, 0, strpos($p, ":"))] = 1; }
          if (!class_exists("ZipArchive")) { exit(3); }
          $z = new ZipArchive();
          if ($z->open($argv[1]) !== true) { exit(4); }
          $same = 0;
          for ($i = 0; $i < $z->numFiles; $i++) {
            $st = $z->statIndex($i);
            if ($st === false) { exit(5); }
            if (!isset($sizes[(string) $st["size"]])) { continue; }
            $fp = $z->getStream($st["name"]);
            if (!$fp) { exit(6); }
            $c = hash_init("sha256"); hash_update_stream($c, $fp); fclose($fp);
            if (isset($want[$st["size"] . ":" . hash_final($c)])) { $same++; }
          }
          echo $same;
        ' -- "$a" 2> /dev/null < /dev/null) || { printf 'shut\t%s\n' "$a"; continue; }
        case "$res" in *[!0-9]*|"") printf 'shut\t%s\n' "$a" ;; *) printf 'opened\t%s\t%s\n' "$res" "$a" ;; esac
        ;;
      *.tar|*.tgz|*.tbz|*.tbz2|*.txz|*.tar.gz|*.tar.bz2|*.tar.xz)
        got=$( (cd / && tar -xf "$a" --to-command=sha256sum) 2> /dev/null < /dev/null) || { printf 'shut\t%s\n' "$a"; continue; }
        m=$(printf '%s\n' "$got" | HASHES="$hashes" awk 'BEGIN { n = split(ENVIRON["HASHES"], w, " "); for (i = 1; i <= n; i++) ok[w[i]] = 1 } ($1 in ok) { m++ } END { print m + 0 }')
        printf 'opened\t%s\t%s\n' "$m" "$a"
        ;;
      *) printf 'shut\t%s\n' "$a" ;;
    esac
  done) || true
n_opened=$(printf '%s\n' "$looked" | awk -F'\t' '$1 == "opened" { n++ } END { print n + 0 }')
n_inside=$(printf '%s\n' "$looked" | awk -F'\t' '$1 == "opened" { n += $2 } END { print n + 0 }')
n_shut=$(printf '%s\n' "$looked" | awk -F'\t' '$1 == "shut" { n++ } END { print n + 0 }')

echo "PUBLIC SCAN 3 of 3, archives: found $n_archs (zip, tar and the like). Opened and read member by member: $n_opened. Members with the content of a deleted file: $n_inside. Not opened: $n_shut."
echo "PUBLIC NOTE: a file counts as the same when its size and its SHA-256 both match. An archive inside an archive is not opened, and neither is a file compressed alone."
printf '%s\n' "$looked" | awk -F'\t' '$1 == "opened" && $2 > 0 { print "same content inside\t" $2 "\t" substr($0, length($1) + length($2) + 3) }'
printf '%s\n' "$looked" | awk -F'\t' '$1 == "opened" && $2 == 0 { print "opened, nothing the same\t" substr($0, length($1) + length($2) + 3) }'
printf '%s\n' "$looked" | awk -F'\t' '$1 == "shut" { print "not opened\t" substr($0, 6) }'
exit 0
