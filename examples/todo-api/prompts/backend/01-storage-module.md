# Prompt 01: Todo Storage Module

## Context
You are building a small todo service in `server/`. Nothing exists yet except `package.json` with `"type": "module"`. This task creates the storage layer that every later backend task imports. Tasks `backend/02` and `frontend/01` depend on the exports defined here.

## Rules
- Work ONLY in `server/` and do NOT touch files outside it
- Stay on branch `main`
- Use only Node.js built-ins; add no dependencies
- No mocks, no stubs, no placeholder code, no TODOs
- Do not spawn subagents or delegate implementation
- Run the scoped verification below and fix failures at the root cause
- Commit only if the user asks

## File Ownership
- **Creates**: `server/storage.js`, `server/storage.test.js`
- **Modifies**: none
- **Does NOT touch**: `server/routes.js`, anything under `web/`

## Task
1. Create `server/storage.js` exporting `createStorage(filePath)`, which returns an object with:
   ```js
   {
     list(): Promise<Todo[]>,
     add(title: string): Promise<Todo>,
     toggle(id: string): Promise<Todo>,   // throws if the id does not exist
     remove(id: string): Promise<void>
   }
   ```
   where `Todo` is `{ id: string, title: string, done: boolean, createdAt: string }` and `createdAt` is an ISO 8601 timestamp.
2. Persist to the JSON file at `filePath`, creating it with `[]` when missing. Write through a temporary file and `fs.rename` so a crash never leaves half a file.
3. Reject empty or whitespace-only titles with an `Error` whose message is `title is required`.
4. Create `server/storage.test.js` using `node:test` that runs against a real temporary directory and covers add, list, toggle, remove, the missing-id error and persistence across two `createStorage` calls on the same path.

## Verification
```bash
node --test server/
```

## Success Criteria
- `server/storage.js` exports `createStorage` with the four methods above
- The data file is replaced atomically on every write
- Empty titles and unknown ids fail with clear errors
- `node --test server/` passes
