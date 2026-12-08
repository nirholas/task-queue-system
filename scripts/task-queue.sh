#!/usr/bin/env bash
# task-queue.sh: build, query and check the numbered TASK-MANIFEST.md that
# `@task-runner N` resolves task numbers against.
#
#   task-queue.sh generate    print a fresh manifest, numbering prompt files from 1
#   task-queue.sh sync        update the manifest, keeping numbers already handed out
#   task-queue.sh list        print every manifest row
#   task-queue.sh lookup N    print the prompt file path for task N
#   task-queue.sh validate    check the manifest and every prompt against PROMPT-SPEC.md
#
# Run `task-queue.sh help` for options.

set -euo pipefail

PROG="task-queue.sh"
ROOT="."
MANIFEST="TASK-MANIFEST.md"
WRITE=0
DIRS=()

# shellcheck disable=SC2016
DEFAULT_HEADER='# Task Manifest

> Open a chat, type `@task-runner 42` (any number below). Agent reads the file and executes it.

| # | Category | File |
|---|----------|------|'

usage() {
  cat <<USAGE
Usage: $PROG [options] <command> [args]

Commands:
  generate    Print a fresh manifest: every prompt file, sorted by path, numbered from 1.
              Renumbers everything, so use it only before any number has been handed out.
  sync        Print the manifest with existing numbers kept, files that no longer exist
              dropped, and new prompt files appended with the next free numbers.
  list        Print each manifest row as: number, category, file.
  lookup N    Print the prompt file path for task number N. Fails if N is missing,
              listed twice, or its file does not exist.
  validate    Check the manifest (unique numbers, files exist, every prompt listed) and
              each prompt file against the structure PROMPT-SPEC.md requires.
  help        Show this text.

Options:
  -C DIR          Treat DIR as the repository root (default: current directory).
  --dir DIR       Prompt directory to scan, relative to the root. Repeat for several.
                  Default: prompts
  --manifest FILE Manifest path relative to the root (default: TASK-MANIFEST.md).
  --write         For generate and sync, write the manifest file instead of printing it.

Files named README.md and anything under an archived/ directory are not tasks.
USAGE
}

die() { echo "$PROG: $*" >&2; exit 2; }

# ---- discovery ----

# Print the prompt files under one scan directory, relative to the root.
discover_dir() {
  local d="${1%/}"
  [[ -d "$ROOT/$d" ]] || die "prompt directory not found: $d (root: $ROOT)"
  (cd "$ROOT" && find "$d" -type f -name '*.md' ! -name 'README.md' ! -path '*/archived/*' | LC_ALL=C sort)
}

discover_all() {
  local d
  for d in "${DIRS[@]}"; do discover_dir "$d"; done
}

# Category of a prompt file: the first directory below its scan directory, or
# the scan directory's own name for files sitting directly in it.
category_of() {
  local path="$1" d rel
  for d in "${DIRS[@]}"; do
    d="${d%/}"
    if [[ "$path" == "$d"/* ]]; then
      rel="${path#"$d"/}"
      if [[ "$rel" == */* ]]; then echo "${rel%%/*}"; else basename "$d"; fi
      return
    fi
  done
  local parent="${path%/*}"
  basename "$parent"
}

# ---- manifest reading ----

manifest_path() { echo "$ROOT/$MANIFEST"; }

# Rows as: number<TAB>category<TAB>file
manifest_rows() {
  local m
  m="$(manifest_path)"
  [[ -f "$m" ]] || return 0
  awk -F'|' '
    /^\|[[:space:]]*[0-9]+[[:space:]]*\|/ {
      for (i = 2; i <= 4; i++) { gsub(/^[[:space:]]+|[[:space:]]+$/, "", $i) }
      print $2 "\t" $3 "\t" $4
    }' "$m"
}

# Everything up to and including the table separator row of the existing
# manifest, or the default header when there is none.
manifest_header() {
  local m
  m="$(manifest_path)"
  if [[ -f "$m" ]] && grep -qE '^\|[-| ]+\|[[:space:]]*$' "$m"; then
    awk '{ print } /^\|[-| ]+\|[[:space:]]*$/ { exit }' "$m"
  else
    printf '%s\n' "$DEFAULT_HEADER"
  fi
}

emit_manifest() {
  # stdin: number<TAB>file lines, already in output order
  manifest_header
  local num path
  while IFS=$'\t' read -r num path; do
    [[ -n "$num" ]] || continue
    echo "| $num | $(category_of "$path") | $path |"
  done
}

deliver() {
  # stdin: manifest text
  if [[ "$WRITE" == "1" ]]; then
    local m tmp
    m="$(manifest_path)"
    tmp="$(mktemp "$m.XXXXXX")"
    cat > "$tmp"
    mv "$tmp" "$m"
    echo "$PROG: wrote $MANIFEST ($(manifest_rows | wc -l | tr -d ' ') tasks)" >&2
  else
    cat
  fi
}

# ---- commands ----

cmd_generate() {
  local n=0 path
  discover_all | while IFS= read -r path; do
    n=$((n + 1))
    printf '%s\t%s\n' "$n" "$path"
  done | emit_manifest | deliver
}

cmd_sync() {
  local found existing max=0 num path
  found="$(discover_all)"
  existing="$(manifest_rows)"

  local kept="" known=""
  while IFS=$'\t' read -r num _ path; do
    [[ -n "$num" ]] || continue
    (( num > max )) && max=$num
    if grep -qxF -- "$path" <<< "$found"; then
      kept+="$num"$'\t'"$path"$'\n'
      known+="$path"$'\n'
    else
      echo "$PROG: dropped task $num, file no longer exists: $path" >&2
    fi
  done <<< "$existing"

  local added=""
  while IFS= read -r path; do
    [[ -n "$path" ]] || continue
    if ! grep -qxF -- "$path" <<< "$known"; then
      max=$((max + 1))
      added+="$max"$'\t'"$path"$'\n'
      echo "$PROG: added task $max: $path" >&2
    fi
  done <<< "$found"

  { printf '%s' "$kept"; printf '%s' "$added"; } | sort -n -k1,1 | emit_manifest | deliver
}

cmd_list() {
  [[ -f "$(manifest_path)" ]] || die "$MANIFEST not found (root: $ROOT). Create it with: $PROG --write generate"
  manifest_rows
}

cmd_lookup() {
  local want="${1:-}"
  [[ "$want" =~ ^[0-9]+$ ]] || die "lookup needs a task number, got '${want}'"
  [[ -f "$(manifest_path)" ]] || die "$MANIFEST not found (root: $ROOT)"
  want=$((10#$want))

  local matches=() num path
  while IFS=$'\t' read -r num _ path; do
    [[ -n "$num" ]] || continue
    (( 10#$num == want )) && matches+=("$path")
  done < <(manifest_rows)

  if (( ${#matches[@]} == 0 )); then
    local have
    have="$(manifest_rows | cut -f1 | paste -sd, -)"
    echo "$PROG: no task $want in $MANIFEST (numbers present: ${have:-none})" >&2
    exit 1
  fi
  if (( ${#matches[@]} > 1 )); then
    echo "$PROG: task $want is listed ${#matches[@]} times in $MANIFEST" >&2
    exit 1
  fi
  if [[ ! -f "$ROOT/${matches[0]}" ]]; then
    echo "$PROG: task $want points at ${matches[0]}, which does not exist" >&2
    exit 1
  fi
  echo "${matches[0]}"
}

# Print one problem per line for a prompt file's structure.
check_prompt() {
  local file="$1" base num_from_name
  base="$(basename "$file")"
  if [[ ! "$base" =~ ^([0-9]{2,})-[a-z0-9]+(-[a-z0-9]+)*\.md$ ]]; then
    echo "file name must look like NN-kebab-slug.md"
    num_from_name=""
  else
    num_from_name="${BASH_REMATCH[1]}"
  fi

  awk -v fnum="$num_from_name" '
    BEGIN {
      n = split("Context|Rules|File Ownership|Task|Verification|Success Criteria", req, "|")
      for (i = 1; i <= n; i++) idx[req[i]] = i
      infence = 0; seen_h1 = 0; last = 0; ordered = 1; section = ""
    }
    /^[[:space:]]*(```|~~~)/ {
      if (section == "Verification" && !infence) fence_in_verification = 1
      infence = !infence; next
    }
    infence { next }
    /^# / {
      if (!seen_h1) {
        seen_h1 = 1
        if (match($0, /^# Prompt [0-9]+: ./)) {
          h = $0; sub(/^# Prompt /, "", h); sub(/:.*/, "", h)
          if (fnum != "" && (h + 0) != (fnum + 0)) {
            printf "heading says Prompt %s but the file name starts with %s\n", h, fnum
          }
        } else {
          print "first line heading must be \"# Prompt NN: Title\""
        }
      }
      next
    }
    /^## / {
      t = substr($0, 4); sub(/[[:space:]]+$/, "", t)
      section = t
      if (t in idx) {
        seen[t] = 1
        if (idx[t] < last) ordered = 0
        last = idx[t]
      }
    }
    END {
      if (!seen_h1) print "no \"# Prompt NN: Title\" heading"
      for (i = 1; i <= n; i++) if (!(req[i] in seen)) printf "missing section \"## %s\"\n", req[i]
      if (!ordered) print "sections out of order (expected Context, Rules, File Ownership, Task, Verification, Success Criteria)"
      if (("Verification" in seen) && !fence_in_verification) print "\"## Verification\" has no fenced command block"
    }' "$ROOT/$file"
}

cmd_validate() {
  local problems=0
  report() { echo "$1: $2"; problems=$((problems + 1)); }

  local m
  m="$(manifest_path)"
  [[ -f "$m" ]] || die "$MANIFEST not found (root: $ROOT). Create it with: $PROG --write generate"

  local rows
  rows="$(manifest_rows)"
  [[ -n "$rows" ]] || report "$MANIFEST" "no task rows found"

  local num path listed="" seen_nums=" "
  while IFS=$'\t' read -r num _ path; do
    [[ -n "$num" ]] || continue
    if [[ "$seen_nums" == *" $((10#$num)) "* ]]; then
      report "$MANIFEST" "task number $((10#$num)) is listed more than once"
    fi
    seen_nums+="$((10#$num)) "
    listed+="$path"$'\n'
    if [[ ! -f "$ROOT/$path" ]]; then
      report "$MANIFEST" "task $((10#$num)) points at $path, which does not exist"
      continue
    fi
    local msg
    while IFS= read -r msg; do
      [[ -n "$msg" ]] && report "$path" "$msg"
    done < <(check_prompt "$path")
  done <<< "$rows"

  local f
  while IFS= read -r f; do
    [[ -n "$f" ]] || continue
    if ! grep -qxF -- "$f" <<< "$listed"; then
      report "$f" "prompt file is not listed in $MANIFEST (run: $PROG --write sync)"
    fi
  done < <(discover_all)

  if (( problems > 0 )); then
    echo "$PROG: $problems problem(s) found" >&2
    exit 1
  fi
  echo "$PROG: ok ($(grep -c . <<< "$rows") tasks, manifest and prompts valid)"
}

# ---- main ----

while [[ $# -gt 0 ]]; do
  case "$1" in
    -C)         [[ $# -ge 2 ]] || die "-C needs a directory"; ROOT="$2"; shift 2 ;;
    --dir)      [[ $# -ge 2 ]] || die "--dir needs a directory"; DIRS+=("$2"); shift 2 ;;
    --manifest) [[ $# -ge 2 ]] || die "--manifest needs a file"; MANIFEST="$2"; shift 2 ;;
    --write)    WRITE=1; shift ;;
    -h|--help)  usage; exit 0 ;;
    -*)         die "unknown option: $1 (try: $PROG help)" ;;
    *)          break ;;
  esac
done

[[ -d "$ROOT" ]] || die "root directory not found: $ROOT"
(( ${#DIRS[@]} > 0 )) || DIRS=("prompts")

command="${1:-help}"
[[ $# -gt 0 ]] && shift

case "$command" in
  generate) cmd_generate ;;
  sync)     cmd_sync ;;
  list)     cmd_list ;;
  lookup)   cmd_lookup "${1:-}" ;;
  validate) cmd_validate ;;
  help)     usage ;;
  *)        usage >&2; exit 2 ;;
esac
