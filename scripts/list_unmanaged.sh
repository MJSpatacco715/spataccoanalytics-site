#!/usr/bin/env bash
# Runs ON THE SERVER, fed over SSH by the one-time "Retire demo folder" workflow:
#   ssh ... bash -s -- WEB_ROOT PRIVATE_DIR PUBLIC_NAMES < scripts/list_unmanaged.sh
#
# Reads only: it writes nothing on the host. Lists what is in the web root that
# a publish from this repository did not put there (PRIVATE_DIR/deployed.txt is
# the list of what one did), and what sits beside the web root.
#
# Two kinds of line come out:
#   PUBLIC ...       counts, and the names in PUBLIC_NAMES (folders already
#                    named in config/hosting.json). The workflow prints these.
#   every other line names a folder or a file on the host. The run log of a
#                    public repository is public, so the workflow does not
#                    print those: it prints them encrypted.
#
# No process substitution and no here-document (see scripts/remote_deploy.sh).
set -euo pipefail
set -f
web_rel="${1:-}"; priv_rel="${2:-}"; names="${3:-}"
[ -n "$web_rel" ] && [ -n "$priv_rel" ] || { echo "expected WEB_ROOT PRIVATE_DIR [PUBLIC_NAMES]" >&2; exit 1; }
case "$web_rel" in /*) web="$web_rel" ;; *) web="$HOME/$web_rel" ;; esac
case "$priv_rel" in /*) priv="$priv_rel" ;; *) priv="$HOME/$priv_rel" ;; esac
case "$web" in */public_html) ;; *) echo "the web root does not end in public_html" >&2; exit 1 ;; esac
[ -d "$web" ] || { echo "the web root does not exist" >&2; exit 1; }
[ -f "$priv/deployed.txt" ] || { echo "no deployed.txt in the private folder" >&2; exit 1; }
cd "$web"

# Every file in the web root: path, size, the day it last changed.
if find . -maxdepth 0 -printf '' > /dev/null 2>&1; then
  all=$(find . -type f -printf '%P\t%s\t%TY-%Tm-%Td\n' 2>/dev/null) || true
else
  all=$(find . -type f 2>/dev/null | sed 's#^\./##' | awk '{ print $0 "\t0\t" }') || true
fi

# A file no publish put there belongs to the topmost folder on its path that
# holds nothing from a publish ("folder"), or, when every folder on its path
# does, stands for itself ("file").
group='
kind == "dep" {
  if ($0 == "") next
  dep[$0] = 1
  p = $0
  while (match(p, /\/[^\/]*$/)) { p = substr(p, 1, RSTART - 1); if (p in md) break; md[p] = 1 }
  next
}
$1 == "" { next }
{
  total++
  if ($1 in dep) { ours++; next }
  n = split($1, part, "/"); key = ""; acc = ""
  for (i = 1; i < n; i++) {
    acc = (i == 1 ? part[1] : acc "/" part[i])
    if (!(acc in md)) { key = acc; break }
  }
  if (key == "") { key = $1; type[key] = "file" } else type[key] = "folder"
  cnt[key]++; bytes[key] += $2
  if ($3 > newest[key]) newest[key] = $3
}
END {
  nn = split(names, nv, " ")
  for (k in cnt) {
    if (type[k] != "folder") { loose++; continue }
    folders++; inside += cnt[k]
    for (j = 1; j <= nn; j++) if (k == nv[j]) { named[k] = 1; nfolders++; ninside += cnt[k] }
  }
  if (want == "public") {
    printf "PUBLIC In the web root: %d files. A publish from this repository put %d of them there; %d are from somewhere else.\n", total, ours, total - ours
    printf "PUBLIC Folders that hold nothing from a publish: %d, with %d files in all.\n", folders, inside
    for (j = 1; j <= nn; j++) if (nv[j] in named)
      printf "PUBLIC   %s/ (named in config/hosting.json): %d files, newest %s\n", nv[j], cnt[nv[j]], newest[nv[j]]
    printf "PUBLIC   not named in config/hosting.json: %d folders, %d files\n", folders - nfolders, inside - ninside
    printf "PUBLIC Files no publish put there, in folders a publish does write to: %d\n", loose + 0
  } else {
    for (k in cnt) printf "%s\t%s%s\t%d files\t%.0f bytes\tnewest %s\n", type[k], k, (type[k] == "folder" ? "/" : ""), cnt[k], bytes[k], newest[k]
  }
}'

printf '%s\n' "$all" | awk -F'\t' -v names="$names" -v want=public "$group" kind=dep "$priv/deployed.txt" kind=all -
empty=$(find . -mindepth 1 -type d -empty 2>/dev/null | sed 's#^\./##' | LC_ALL=C sort) || true
if [ -n "$empty" ]; then n_empty=$(printf '%s\n' "$empty" | wc -l); else n_empty=0; fi
echo "PUBLIC Empty folders in the web root: $((n_empty))"
echo "PUBLIC The names behind these counts are in the encrypted part."

# The named part. Folders first, largest first; then single files; then empty folders.
printf '%s\n' "$all" | awk -F'\t' -v names="$names" -v want=detail "$group" kind=dep "$priv/deployed.txt" kind=all - \
  | LC_ALL=C sort -t "$(printf '\t')" -k1,1r -k3,3nr -k2,2 | awk 'NR <= 500 { print } END { if (NR > 500) print "more\t" NR - 500 " lines not shown" }'
if [ -n "$empty" ]; then printf '%s\n' "$empty" | awk 'NR <= 200 { print "empty\t" $0 "/" } END { if (NR > 200) print "more\t" NR - 200 " empty folders not shown" }'; fi

# Beside the web root: not served, and not written by a publish.
parent=$(dirname "$web")
find "$parent" -mindepth 1 -maxdepth 1 2>/dev/null | LC_ALL=C sort | while IFS= read -r e; do
  name=${e##*/}
  if [ -L "$e" ]; then printf 'beside\t%s\ta link\n' "$name"
  elif [ -d "$e" ]; then n=$(find "$e" -type f 2>/dev/null | wc -l) || true; printf 'beside\t%s/\t%d files\n' "$name" "$((n))"
  else printf 'beside\t%s\ta file\n' "$name"; fi
done
