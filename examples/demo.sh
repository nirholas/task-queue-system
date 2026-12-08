#!/usr/bin/env bash
# Walk through the task queue workflow on a throwaway copy of examples/todo-api.
#
# Shows how to validate a queue, resolve a task number, add a prompt later and
# keep every number that is already in use. Nothing in the repository is changed.
#
# Usage: examples/demo.sh

set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TQ="$HERE/../scripts/task-queue.sh"
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT
cp -r "$HERE/todo-api/." "$WORK/"

step() { printf '\n=== %s\n' "$1"; }

step "1. The queue: three prompts in two categories"
bash "$TQ" -C "$WORK" list

step "2. Resolve a number the way @task-runner does"
echo "task 2 -> $(bash "$TQ" -C "$WORK" lookup 2)"

step "3. Check the manifest and every prompt against PROMPT-SPEC.md"
bash "$TQ" -C "$WORK" validate

step "4. Someone adds a prompt that sorts between existing ones"
cat > "$WORK/prompts/backend/03-auth.md" <<'PROMPT'
# Prompt 03: Bearer Token Auth

## Context
`server/routes.js` from `backend/02-http-routes` exists. This task rejects requests that lack a valid token.

## Rules
- Work ONLY in `server/` and do NOT touch files outside it
- Stay on branch `main`
- Use only Node.js built-ins; add no dependencies
- No mocks, no stubs, no placeholder code, no TODOs

## File Ownership
- **Creates**: `server/auth.js`, `server/auth.test.js`
- **Modifies**: `server/routes.js`
- **Does NOT touch**: anything under `web/`

## Task
1. Create `server/auth.js` exporting `requireToken(token)`, which returns a function that answers `401` with `{"error": "unauthorized"}` unless the request carries `Authorization: Bearer <token>`.
2. Wrap every route in `server/routes.js` with it, reading the token from `TODO_TOKEN`.
3. Add `server/auth.test.js` covering a missing header, a wrong token and a correct token.

## Verification
```bash
node --test server/
```

## Success Criteria
- Requests without the right token get `401`
- `node --test server/` passes
PROMPT
echo "added prompts/backend/03-auth.md"

step "5. 'generate' renumbers from scratch: frontend/01 would move from 3 to 4"
bash "$TQ" -C "$WORK" generate | tail -n 4

step "6. 'sync' keeps 1-3 exactly where they are and gives the new prompt number 4"
bash "$TQ" -C "$WORK" --write sync
bash "$TQ" -C "$WORK" list | sed 's/\t/ | /g'
sed -n '/^| 4 /p' "$WORK/TASK-MANIFEST.md"

step "7. The queue is valid again"
bash "$TQ" -C "$WORK" validate
