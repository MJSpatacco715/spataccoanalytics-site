#!/usr/bin/env bash
# Runs ON THE RUNNER: one step of the one-time "Delete retired demo copy"
# workflow.
#   bash scripts/delete_retired_copy_run.sh MODE     (record, names, delete, check, scan or gaps)
#
# Feeds scripts/delete_retired_copy.sh to the host over SSH, with the deploy key
# a publish uses (scripts/ssh_key.sh, config/hosting.json), and deals with what
# comes back:
#   - lines that begin "PUBLIC " are counts, checksums and reasons: printed;
#   - every other line names a file or a folder on the host, and so may
#     anything on standard error. The run log of a public repository is public,
#     so those are printed encrypted only (CMS, AES-256) to the one-time
#     certificate beside this script. Its key is held by whoever started the
#     run and is discarded once the record has been read.
#
# What passes from one step to the next is kept in RUNNER_TEMP/retired-copy and
# never printed:
#   record   checks that the record arrived whole (its file lines hash to the
#            SHA-256 the host printed, and there are as many as the copy was
#            made with), then keeps that SHA-256 and the files' sizes and
#            checksums;
#   delete   hands the host that SHA-256, so the host deletes only a copy that
#            still matches it;
#   scan     hands the host the sizes and checksums to look for.
set -euo pipefail
mode="${1:-}"
case "$mode" in record|names|delete|check|scan|gaps) ;; *) echo "::error::Expected a mode: record, names, delete, check, scan or gaps."; exit 1 ;; esac
here="$(cd "$(dirname "$0")/.." && pwd)"
cfg="$here/config/hosting.json"
script="${RETIRED_COPY_SCRIPT:-$here/scripts/delete_retired_copy.sh}"
cert="${RETIRED_COPY_CERT:-$here/scripts/delete_retired_copy.cert.pem}"
work="${RUNNER_TEMP:-${TMPDIR:-/tmp}}/retired-copy"
outputs="${GITHUB_OUTPUT:-/dev/null}"
umask 077
mkdir -p "$work"

host=$(jq -r .ssh.host "$cfg"); user=$(jq -r .ssh.user "$cfg"); port=$(jq -r .ssh.port "$cfg")
web=$(jq -r .paths.web_root "$cfg"); priv=$(jq -r .paths.private "$cfg")
files=$(sed -n 's/^FILES=\([0-9][0-9]*\)$/\1/p' "$script")
[ -n "$files" ] || { echo "::error::The server script does not say how many files the copy was made with."; exit 1; }
grep -q 'BEGIN CERTIFICATE' "$cert" || { echo "::error::The one-time certificate is missing."; exit 1; }

expect=""; limit=300
case "$mode" in
  delete)
    [ -s "$work/record.sha" ] || { echo "::error::There is no record of the copy to delete against. Nothing is deleted."; exit 1; }
    expect=$(cat "$work/record.sha") ;;
  names) limit=420 ;;
  scan)
    [ -s "$work/pairs" ] || { echo "::error::There is no record of the deleted files to look for."; exit 1; }
    expect=$(cat "$work/pairs"); limit=600 ;;
esac
case "$expect" in *[!0-9a-f:\ ]*) echo "::error::What was kept from the record is not sizes and checksums."; exit 1 ;; esac

out="$work/$mode.out"; err="$work/$mode.err"; named="$work/$mode.named"; lines="$work/$mode.lines"
# What came back names files: none of it outlives this step.
trap 'rm -f "$out" "$err" "$named" "$lines" "$work/$mode.part" "$work/$mode.cms"' EXIT
rc=0
timeout "$limit" ssh -o BatchMode=yes -o ConnectionAttempts=8 -o ConnectTimeout=25 -o ServerAliveInterval=30 \
  -i "$HOME/.ssh/deploy_key" -p "$port" "$user@$host" \
  bash -s -- "$mode" "$web" "$priv" "'$expect'" < "$script" > "$out" 2> "$err" || rc=$?

# Counts, checksums and reasons, in the clear.
grep '^PUBLIC ' "$out" | sed 's/^PUBLIC //' || true
# Everything else, encrypted.
grep -v '^PUBLIC ' "$out" > "$named" || true
n_named=$(wc -l < "$named"); n_err=$(wc -l < "$err")
if [ "$((n_named))" != 0 ] || [ -s "$err" ]; then
  {
    printf '== %s: lines that name files or folders (%s) ==\n' "$mode" "$((n_named))"
    cat "$named"
    printf '== %s: standard error (%s lines) ==\n' "$mode" "$((n_err))"
    cat "$err"
  } > "$work/$mode.part"
  openssl cms -encrypt -binary -aes-256-cbc -outform PEM -in "$work/$mode.part" -out "$work/$mode.cms" "$cert"
  echo "The rest of what this step read names files, so it is printed encrypted: $((n_named)) lines, and $((n_err)) lines of standard error."
  cat "$work/$mode.cms"
fi
[ "$rc" != 124 ] || echo "::warning::This step was stopped after $limit seconds."

case "$mode" in
  record)
    [ "$rc" = 0 ] || { echo "::error::The record could not be taken (status $rc). Nothing is deleted."; exit 1; }
    if grep -q '^PUBLIC ALREADY GONE' "$out"; then
      echo "present=0" >> "$outputs"
      echo "The copy is not on the host: there is nothing to delete."
      exit 0
    fi
    # The record's lines: a checksum, a size, a time and a path. Anything else
    # that came back is in the encrypted part and takes no part in the record.
    awk -F'\t' 'NF == 4 && length($1) == 64 && $1 !~ /[^0-9a-f]/ && $2 ~ /^[0-9]+$/' "$named" > "$lines"
    extra=$(( $(wc -l < "$named") - $(wc -l < "$lines") ))
    [ "$extra" = 0 ] || echo "Lines that came back and are not part of the record: $extra (in the encrypted part)."
    want=$(sed -n 's/^PUBLIC RECORD: the SHA-256 of the [0-9][0-9]* file lines is \([0-9a-f]\{64\}\)$/\1/p' "$out")
    got=$(sha256sum < "$lines" | cut -d' ' -f1)
    [ -n "$want" ] && [ "$want" = "$got" ] || { echo "::error::The record did not arrive whole: its file lines do not hash to the SHA-256 the host printed. Nothing is deleted."; exit 1; }
    n=$(wc -l < "$lines")
    [ "$((n))" = "$files" ] || { echo "::error::The copy holds $((n)) files, not the $files it was made with. Nothing is deleted."; exit 1; }
    printf '%s\n' "$want" > "$work/record.sha"
    awk -F'\t' '{ printf "%s%s:%s", (NR > 1 ? " " : ""), $2, $1 } END { print "" }' "$lines" > "$work/pairs"
    echo "present=1" >> "$outputs"
    echo "The record arrived whole: $files file lines, SHA-256 $want."
    ;;
  delete)
    if [ "$rc" != 0 ] || ! grep -q '^PUBLIC DELETED ' "$out"; then
      echo "::error::The copy was not deleted (status $rc)."; exit 1
    fi
    ;;
  check)
    if [ "$rc" != 0 ] || ! grep -q '^PUBLIC GONE' "$out"; then
      echo "::error::The copy is still on the host, or the look could not be made (status $rc)."; exit 1
    fi
    ;;
  names|scan|gaps)
    [ "$rc" = 0 ] || { echo "::error::This look was not finished (status $rc). It is extra to the delete, which does not depend on it."; exit 1; }
    ;;
esac
