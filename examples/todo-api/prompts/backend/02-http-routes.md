# Prompt 02: Todo HTTP Routes

## Context
`server/storage.js` from `backend/01-storage-module` exists and exports `createStorage`. This task exposes it over HTTP using only `node:http`. Complete `backend/01` first.

## Rules
- Work ONLY in `server/` and do NOT touch files outside it
- Stay on branch `main`
- Use only Node.js built-ins; add no dependencies
- No mocks, no stubs, no placeholder code, no TODOs
- Do not spawn subagents or delegate implementation
- Run the scoped verification below and fix failures at the root cause
- Commit only if the user asks

## File Ownership
- **Creates**: `server/routes.js`, `server/index.js`, `server/routes.test.js`
- **Modifies**: none
- **Does NOT touch**: `server/storage.js`, anything under `web/`

## Task
1. Create `server/routes.js` exporting `createServer(storage)`, which returns an unstarted `http.Server` handling:
   - `GET /todos` returns `200` with the JSON array from `storage.list()`
   - `POST /todos` with body `{"title": "..."}` returns `201` with the new todo, or `400` with `{"error": "title is required"}`
   - `PATCH /todos/:id` toggles the todo and returns `200`, or `404` with `{"error": "not found"}`
   - `DELETE /todos/:id` returns `204`
   - every other path returns `404` with a JSON error body
2. Create `server/index.js` that reads `PORT` (default `3000`) and `TODO_FILE` (default `todos.json`), builds the storage and listens.
3. Create `server/routes.test.js` using `node:test` that starts the server on port `0`, calls it with the built-in `fetch`, and asserts every status code above.

## Verification
```bash
node --test server/
PORT=3456 node server/index.js & PID=$!; sleep 1; curl -s localhost:3456/todos; kill $PID
```

## Success Criteria
- All five routes behave as specified, including the error statuses
- `node --test server/` passes
- The server starts with `node server/index.js` and answers `GET /todos`
