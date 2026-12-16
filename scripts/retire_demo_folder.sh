#!/usr/bin/env bash
# Runs ON THE SERVER, fed over SSH by the one-time "Retire demo folder" workflow:
#   ssh ... bash -s -- WEB_ROOT PRIVATE_DIR NEVER_TOUCH < scripts/retire_demo_folder.sh
#
# Moves the retired demo folder out of the web root, whole, to
#   PRIVATE_DIR/retired/demo-<UTC stamp>
# It is a move and never a delete: nothing is removed, and the copy outside the
# web root must hold what the folder held.
#
# Which folder: the one entry of NEVER_TOUCH (config/hosting.json) whose SHA-256
# is PIN below. Its name is not written in this script, in the workflow or in
# anything printed here, because this repository and its run logs are public.
#
# What it guarantees:
#   - it moves that one folder and nothing else. No argument names a path to
#     move, and a list without the pinned entry is refused;
#   - the folder must be a real directory at WEB_ROOT/<entry>, with no symbolic
#     link on the way to it and no file a publish put there inside it;
#   - the destination is outside the web root and must not exist yet;
#   - when the folder is already gone it changes nothing and ends cleanly;
#   - it prints the number of files before and after, and fails if they differ.
#
# No process substitution and no here-document: the host's shell has no /dev/fd
# (see scripts/remote_deploy.sh).
set -euo pipefail
set -f
PIN="fbdf6a5c8205646224abcf9cbd797722aa9c3178e5364e86088865751d18ad9b"

refuse() { echo "REFUSING: $1" >&2; exit 1; }

web_rel="${1:-}"; priv_rel="${2:-}"; never="${3:-}"
[ -n "$web_rel" ] && [ -n "$priv_rel" ] && [ -n "$never" ] || refuse "expected WEB_ROOT PRIVATE_DIR NEVER_TOUCH"
case "$web_rel" in /*) web="$web_rel" ;; *) web="$HOME/$web_rel" ;; esac
case "$priv_rel" in /*) priv="$priv_rel" ;; *) priv="$HOME/$priv_rel" ;; esac

case "$web" in */public_html) ;; *) refuse "the web root does not end in public_html" ;; esac
[ -d "$web" ] || refuse "the web root does not exist"
[ -d "$priv" ] || refuse "the private folder does not exist"
[ -f "$priv/deployed.txt" ] || refuse "the private folder is not the one a publish uses (it has no deployed.txt)"
real_web=$(cd "$web" && pwd -P) || refuse "the web root cannot be entered"
real_priv=$(cd "$priv" && pwd -P) || refuse "the private folder cannot be entered"
case "$real_priv/" in "$real_web"/*) refuse "the private folder is inside the web root" ;; esac
case "$real_web/" in "$real_priv"/*) refuse "the web root is inside the private folder" ;; esac

sha() {  # SHA-256 of standard input, in hex, by whichever tool the host has
  if command -v sha256sum > /dev/null 2>&1; then sha256sum | cut -d' ' -f1
  elif command -v openssl > /dev/null 2>&1; then openssl dgst -sha256 -r | cut -d' ' -f1
  elif command -v php > /dev/null 2>&1; then php -r 'echo hash("sha256", stream_get_contents(STDIN));'
  else cat > /dev/null; echo "no-sha256-tool"; fi
}

# The one folder: the entry of the list whose checksum is the pin.
rel=""
for d in $never; do
  if [ "$(printf '%s' "$d" | sha)" = "$PIN" ]; then rel="$d"; fi
done
[ -n "$rel" ] || refuse "the folder this was written for is not in the list it was given"
case "$rel" in /*|*..*|-*|*/) refuse "the pinned entry is not a plain relative path" ;; esac
case "$rel" in *[!A-Za-z0-9._/-]*) refuse "the pinned entry has a character other than a letter, digit, dot, dash, underscore or slash" ;; esac

src="$web/$rel"
dstdir="$priv/retired"

copies() {  # one line for each copy already under PRIVATE_DIR/retired, with its number of files
  local list="" c n
  if [ -d "$dstdir" ]; then list=$(find "$dstdir" -mindepth 1 -maxdepth 1 -type d -name 'demo-*' | LC_ALL=C sort); fi
  if [ -z "$list" ]; then echo "RETIRED COPIES: none under $priv_rel/retired"; return 0; fi
  printf '%s\n' "$list" | while IFS= read -r c; do
    n=$(find "$c" -type f 2>/dev/null | wc -l) || true
    echo "RETIRED COPY: $priv_rel/retired/${c##*/} holds $((n)) files"
  done
}

if [ ! -e "$src" ] && [ ! -L "$src" ]; then
  echo "ALREADY GONE: the retired demo folder is not in the web root. Nothing was moved."
  copies
  exit 0
fi

[ ! -L "$src" ] || refuse "a symbolic link is at the folder's place"
[ -d "$src" ] || refuse "what is at the folder's place is not a folder"
real_src=$(cd "$src" && pwd -P) || refuse "the folder cannot be entered"
[ "$real_src" = "$real_web/$rel" ] || refuse "the folder is reached through a symbolic link, or is not at its place in the web root"
inside=$(awk -v p="$rel/" 'index($0, p) == 1 { n++ } END { print n + 0 }' "$priv/deployed.txt")
[ "$inside" = 0 ] || refuse "a publish put $inside file(s) inside the folder, so it is not one this repository leaves alone"

tally() {  # tally <dir>: sets T_FILES, T_DIRS (subfolders), T_OTHER, T_PRINT (checksum of the sorted file list) and T_WARN
  local d="$1" n
  T_WARN=0
  T_FILES=$(find "$d" -type f 2>/dev/null | wc -l) || T_WARN=1
  n=$(find "$d" -type d 2>/dev/null | wc -l) || T_WARN=1
  T_OTHER=$(find "$d" ! -type f ! -type d 2>/dev/null | wc -l) || T_WARN=1
  T_PRINT=$( (cd "$d" && find . -type f 2>/dev/null | LC_ALL=C sort) | sha) || T_WARN=1
  T_FILES=$((T_FILES)); T_DIRS=$((n - 1)); T_OTHER=$((T_OTHER))
}

tally "$src"
b_files=$T_FILES; b_dirs=$T_DIRS; b_other=$T_OTHER; b_print=$T_PRINT
echo "BEFORE: the folder in the web root holds $b_files files in $b_dirs subfolders (entries that are neither: $b_other)"
[ "$T_WARN" = 0 ] || echo "NOTE: part of the folder could not be read, so the count before may be short"

stamp=$(date -u +%Y%m%dT%H%M%SZ)
dst="$dstdir/demo-$stamp"
mkdir -p "$dstdir"
chmod 700 "$dstdir"
[ ! -e "$dst" ] && [ ! -L "$dst" ] || refuse "the destination $priv_rel/retired/demo-$stamp already exists"

# The move. Anything it says names files, so that is kept on the host beside
# the destination and not printed.
rc=0
said=$(mv -- "$src" "$dst" < /dev/null 2>&1) || rc=$?
errs="$priv_rel/retired/demo-$stamp.errors.txt"
if [ -n "$said" ]; then printf '%s\n' "$said" > "$dstdir/demo-$stamp.errors.txt"; fi
if [ "$rc" != 0 ]; then
  if [ -n "$said" ]; then echo "FAILED: the move ended with status $rc. What it said is kept on the host in $errs and not printed here, since it names files." >&2
  else echo "FAILED: the move ended with status $rc and said nothing." >&2; fi
  if [ -d "$src" ]; then tally "$src"; echo "STATE: the folder is still in the web root, with $T_FILES files" >&2; else echo "STATE: the folder is no longer in the web root" >&2; fi
  if [ -d "$dst" ]; then tally "$dst"; echo "STATE: $priv_rel/retired/demo-$stamp exists, with $T_FILES files" >&2; else echo "STATE: nothing is at $priv_rel/retired/demo-$stamp" >&2; fi
  exit 1
fi
[ -z "$said" ] || echo "NOTE: the move said something; it is kept on the host in $errs"

if [ -e "$src" ] || [ -L "$src" ]; then echo "FAILED: the folder is still in the web root after the move" >&2; exit 1; fi
[ -d "$dst" ] || { echo "FAILED: nothing is at $priv_rel/retired/demo-$stamp after the move" >&2; exit 1; }
tally "$dst"
echo "AFTER: the folder is no longer in the web root; $priv_rel/retired/demo-$stamp holds $T_FILES files in $T_DIRS subfolders (entries that are neither: $T_OTHER)"
if [ "$T_FILES" != "$b_files" ] || [ "$T_DIRS" != "$b_dirs" ] || [ "$T_OTHER" != "$b_other" ] || [ "$T_PRINT" != "$b_print" ]; then
  echo "FAILED: the copy does not match what was in the web root (files $b_files before and $T_FILES after, subfolders $b_dirs and $T_DIRS, other entries $b_other and $T_OTHER, the same file names: $([ "$T_PRINT" = "$b_print" ] && echo yes || echo no))" >&2
  exit 1
fi
echo "MOVED: $b_files files before, $T_FILES files after, under the same names, to $priv_rel/retired/demo-$stamp"
copies
