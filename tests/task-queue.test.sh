#!/usr/bin/env bash
# Behaviour tests for scripts/task-queue.sh.
#
# Every case builds a real directory of prompt files and manifests in a
# temporary location and runs the real script against it. Nothing is mocked.
#
# Usage: tests/task-queue.test.sh

set -u

REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TQ="$REPO/scripts/task-queue.sh"
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT

PASS=0
FAIL=0
OUT=""
ERR=""
RC=0

ok()  { PASS=$((PASS + 1)); echo "  ok   $1"; }
bad() {
  FAIL=$((FAIL + 1))
  echo "  FAIL $1"
  echo "       exit=$RC"
  echo "       stdout:"; printf '%s\n' "$OUT" | sed 's/^/         /'
  echo "       stderr:"; printf '%s\n' "$ERR" | sed 's/^/         /'
}

# check DESCRIPTION command...  (passes when the command succeeds)
check() {
  local desc="$1"
  shift
  if "$@"; then ok "$desc"; else bad "$desc"; fi
}

# tq ROOT args...  runs the script with ROOT as the repository root and
# captures stdout, stderr and the exit code
tq() {
  local root="$1"
  shift
  local errfile="$WORK/stderr"
  OUT=$(bash "$TQ" -C "$root" "$@" 2> "$errfile")
  RC=$?
  ERR=$(cat "$errfile")
}

rc_is()     { [[ "$RC" == "$1" ]]; }
out_is()    { [[ "$OUT" == "$1" ]]; }
out_has()   { grep -qF -- "$1" <<< "$OUT"; }
out_lacks() { ! out_has "$1"; }
err_has()   { grep -qF -- "$1" <<< "$ERR"; }
file_has()  { grep -qF -- "$2" "$1"; }

# new_root: a fresh empty project directory
new_root() {
  mktemp -d "$WORK/case.XXXXXX"
}

# write_prompt ROOT PATH NUMBER [TITLE]: a prompt file that satisfies PROMPT-SPEC.md
write_prompt() {
  local root="$1" path="$2" num="$3" title="${4:-A task}"
  mkdir -p "$root/$(dirname "$path")"
  cat > "$root/$path" <<PROMPT
# Prompt $num: $title

## Context
Work happens in \`src/\`.

## Rules
- Work ONLY in \`src/\`

## File Ownership
- **Creates**: \`src/file.txt\`

## Task
1. Create \`src/file.txt\`.

## Verification
\`\`\`bash
cat src/file.txt
\`\`\`

## Success Criteria
- \`src/file.txt\` exists
PROMPT
}

echo "generate"
R=$(new_root)
write_prompt "$R" prompts/frontend/01-dashboard.md 01
write_prompt "$R" prompts/backend/02-schema.md 02
write_prompt "$R" prompts/backend/01-routes.md 01
tq "$R" generate
check "generate exits 0" rc_is 0
check "generate numbers files in path order, one row each" out_has "| 1 | backend | prompts/backend/01-routes.md |"
check "second file is task 2" out_has "| 2 | backend | prompts/backend/02-schema.md |"
check "third file is task 3 in the next category" out_has "| 3 | frontend | prompts/frontend/01-dashboard.md |"
check "generate prints the table header" out_has "| # | Category | File |"
check "generate does not write a file without --write" test ! -e "$R/TASK-MANIFEST.md"

R=$(new_root)
write_prompt "$R" prompts/api/01-a.md 01
write_prompt "$R" prompts/api/README.md 01
write_prompt "$R" prompts/api/archived/01-old.md 01
tq "$R" generate
check "README.md files are not tasks" out_lacks "README.md"
check "archived prompts are not tasks" out_lacks "archived"

R=$(new_root)
write_prompt "$R" docs/tasks/01-b.md 01
write_prompt "$R" missions/01-a.md 01
write_prompt "$R" missions/ops/01-c.md 01
tq "$R" --dir docs/tasks --dir missions generate
check "files directly in a scan directory use that directory name as category" out_has "| 1 | tasks | docs/tasks/01-b.md |"
check "a flat directory is not mistaken for a category (the file name is never the category)" out_has "| 2 | missions | missions/01-a.md |"
check "subdirectories are categories" out_has "| 3 | ops | missions/ops/01-c.md |"

R=$(new_root)
write_prompt "$R" prompts/x/01-a.md 01
tq "$R" --write generate
check "--write exits 0" rc_is 0
check "--write creates the manifest" file_has "$R/TASK-MANIFEST.md" "| 1 | x | prompts/x/01-a.md |"
check "--write reports on stderr, not stdout" out_is ""

tq "$WORK/does-not-exist" generate
check "a missing root is a usage error (exit 2)" rc_is 2
tq "$R" --dir nope generate
check "a missing prompt directory is a usage error (exit 2)" rc_is 2
check "the missing directory is named" err_has "nope"

tq "$REPO" generate
check "generate reproduces this repository's own TASK-MANIFEST.md" out_is "$(cat "$REPO/TASK-MANIFEST.md")"

echo "sync"
R=$(new_root)
write_prompt "$R" prompts/b/01-keep.md 01
write_prompt "$R" prompts/b/02-drop.md 02
tq "$R" --write generate
write_prompt "$R" prompts/a/01-early.md 01
rm "$R/prompts/b/02-drop.md"
tq "$R" sync
check "sync exits 0" rc_is 0
check "an existing task keeps its number even though a new file sorts before it" out_has "| 1 | b | prompts/b/01-keep.md |"
check "a new file takes the next free number" out_has "| 3 | a | prompts/a/01-early.md |"
check "a removed file leaves the manifest" out_lacks "02-drop.md"
check "dropping is reported" err_has "dropped task 2"
check "adding is reported" err_has "added task 3"

R=$(new_root)
write_prompt "$R" prompts/a/01-x.md 01
printf '# My Queue\n\n> custom intro\n\n| # | Category | File |\n|---|----------|------|\n| 7 | a | prompts/a/01-x.md |\n' > "$R/TASK-MANIFEST.md"
tq "$R" sync
check "sync keeps a hand-edited header" out_has "> custom intro"
check "sync keeps a non-contiguous number" out_has "| 7 | a | prompts/a/01-x.md |"
write_prompt "$R" prompts/a/02-y.md 02
tq "$R" --write sync
check "sync --write: a new task follows the highest existing number" file_has "$R/TASK-MANIFEST.md" "| 8 | a | prompts/a/02-y.md |"
tq "$R" sync
check "sync is idempotent when nothing changed" out_is "$(cat "$R/TASK-MANIFEST.md")"

echo "list and lookup"
tq "$REPO" list
check "list prints number, category and file" out_is "$(printf '1\texample\tprompts/example/01-sample-task.md')"
tq "$REPO" lookup 1
check "lookup prints the file path" out_is "prompts/example/01-sample-task.md"
tq "$REPO" lookup 01
check "lookup accepts a zero-padded number" out_is "prompts/example/01-sample-task.md"
tq "$REPO" lookup 99
check "lookup of a missing number exits 1" rc_is 1
check "lookup names the numbers that exist" err_has "numbers present: 1"
tq "$REPO" lookup abc
check "lookup of a non-number is a usage error" rc_is 2

R=$(new_root)
write_prompt "$R" prompts/a/01-x.md 01
printf '| # | Category | File |\n|---|---|---|\n| 1 | a | prompts/a/01-x.md |\n| 1 | a | prompts/a/01-x.md |\n| 2 | a | prompts/a/gone.md |\n' > "$R/TASK-MANIFEST.md"
tq "$R" lookup 1
check "lookup of a duplicated number exits 1" rc_is 1
check "the duplicate is explained" err_has "listed 2 times"
tq "$R" lookup 2
check "lookup whose file is gone exits 1" rc_is 1
check "the missing file is named" err_has "prompts/a/gone.md"

echo "validate"
tq "$REPO" validate
check "this repository's manifest and prompts are valid" rc_is 0
tq "$REPO/examples/todo-api" validate
check "the todo-api example is valid" rc_is 0

R=$(new_root)
write_prompt "$R" prompts/a/01-x.md 01
tq "$R" validate
check "validate without a manifest is a usage error" rc_is 2
tq "$R" --write generate
tq "$R" validate
check "a freshly generated manifest validates" rc_is 0

R=$(new_root)
write_prompt "$R" prompts/a/01-x.md 01
tq "$R" --write generate
write_prompt "$R" prompts/a/02-new.md 02
tq "$R" validate
check "a prompt missing from the manifest fails validation" rc_is 1
check "the unlisted file is named" out_has "prompts/a/02-new.md: prompt file is not listed"

R=$(new_root)
write_prompt "$R" prompts/a/01-x.md 01
tq "$R" --write generate
sed -i '/^## File Ownership$/,/^$/d' "$R/prompts/a/01-x.md"
tq "$R" validate
check "a missing required section fails validation" rc_is 1
check "the missing section is named" out_has 'missing section "## File Ownership"'

R=$(new_root)
write_prompt "$R" prompts/a/01-x.md 01
tq "$R" --write generate
# shellcheck disable=SC2016
printf '# Prompt 01: Out of order\n\n## Rules\n- r\n\n## Context\nc\n\n## File Ownership\n- f\n\n## Task\n1. t\n\n## Verification\n```bash\ntrue\n```\n\n## Success Criteria\n- s\n' > "$R/prompts/a/01-x.md"
tq "$R" validate
check "sections in the wrong order fail validation" rc_is 1
check "the ordering problem is reported" out_has "sections out of order"

R=$(new_root)
write_prompt "$R" prompts/a/01-x.md 01
tq "$R" --write generate
sed -i 's/^# Prompt 01: A task$/# Prompt 05: A task/' "$R/prompts/a/01-x.md"
tq "$R" validate
check "a heading number that disagrees with the file name fails validation" rc_is 1
check "the number mismatch is reported" out_has "heading says Prompt 05 but the file name starts with 01"

R=$(new_root)
write_prompt "$R" prompts/a/01-x.md 01
tq "$R" --write generate
sed -i '1s/.*/Not a prompt heading/' "$R/prompts/a/01-x.md"
tq "$R" validate
check "a missing title heading fails validation" rc_is 1

R=$(new_root)
write_prompt "$R" prompts/a/1_Bad.md 01
tq "$R" --write generate
tq "$R" validate
check "a file name that breaks the NN-slug convention fails validation" rc_is 1
check "the naming rule is reported" out_has "file name must look like NN-kebab-slug.md"

R=$(new_root)
write_prompt "$R" prompts/a/01-x.md 01
tq "$R" --write generate
sed -i '/^```/d' "$R/prompts/a/01-x.md"
tq "$R" validate
check "a Verification section with no command block fails validation" rc_is 1
check "the missing command block is reported" out_has "has no fenced command block"

R=$(new_root)
write_prompt "$R" prompts/a/01-x.md 01
tq "$R" --write generate
awk '/^## Context$/ { print "```md"; print; getline; print; print "```"; next } { print }' "$R/prompts/a/01-x.md" > "$WORK/fenced.md"
cp "$WORK/fenced.md" "$R/prompts/a/01-x.md"
tq "$R" validate
check "a heading that only appears inside a code fence does not count" rc_is 1
check "so the section is reported missing" out_has 'missing section "## Context"'

R=$(new_root)
write_prompt "$R" prompts/a/01-x.md 01
printf '| # | Category | File |\n|---|---|---|\n| 1 | a | prompts/a/01-x.md |\n| 1 | a | prompts/a/01-x.md |\n| 2 | a | prompts/a/gone.md |\n' > "$R/TASK-MANIFEST.md"
tq "$R" validate
check "duplicate numbers and missing files fail validation" rc_is 1
check "the duplicate number is reported" out_has "task number 1 is listed more than once"
check "the missing file is reported" out_has "task 2 points at prompts/a/gone.md, which does not exist"

echo "usage"
tq "$REPO" help
check "help exits 0" rc_is 0
check "help documents sync" out_has "sync"
tq "$REPO" frobnicate
check "an unknown command exits 2" rc_is 2
tq "$REPO" --bogus list
check "an unknown option exits 2" rc_is 2

echo "example"
OUT=$(bash "$REPO/examples/demo.sh" 2>&1)
RC=$?
ERR=""
check "examples/demo.sh runs end to end" rc_is 0
check "the demo shows numbers surviving a new prompt" out_has "| 4 | backend | prompts/backend/03-auth.md |"
check "the demo ends with a valid queue" out_has "ok (4 tasks"

echo
echo "$PASS passed, $FAIL failed"
[[ "$FAIL" == 0 ]]
