# Prompt 01: Todo List View

## Context
The HTTP API from `backend/02-http-routes` serves `GET /todos`, `POST /todos`, `PATCH /todos/:id` and `DELETE /todos/:id` on `http://localhost:3000`. This task adds a single static page in `web/` that uses it. Complete `backend/02` first.

## Rules
- Work ONLY in `web/` and do NOT touch files outside it
- Stay on branch `main`
- Plain HTML, CSS and one ES module; add no build step and no dependencies
- No mocks, no stubs, no placeholder code, no TODOs
- Do not spawn subagents or delegate implementation
- Run the scoped verification below and fix failures at the root cause
- Commit only if the user asks

## File Ownership
- **Creates**: `web/index.html`, `web/app.js`, `web/style.css`
- **Modifies**: none
- **Does NOT touch**: anything under `server/`

## Task
1. Create `web/index.html` with a form (text input and Add button) and an empty `<ul id="todos">`.
2. Create `web/app.js` that loads `GET /todos` on page load and renders each todo as a checkbox, its title and a Delete button; submitting the form calls `POST /todos`; toggling calls `PATCH`; Delete calls `DELETE`. Re-render from the server response after each call.
3. Show an empty state ("Nothing to do. Add your first todo above.") when the list is empty and an inline error message when a request fails.
4. Create `web/style.css` with visible hover and focus states on the button and checkboxes.

## Verification
```bash
node --check web/app.js
```

## Success Criteria
- Opening `web/index.html` against the running API lists, adds, toggles and deletes todos
- The empty state and error message both render
- `node --check web/app.js` exits 0
