# AGENTS.md

Operating notes for AI coding agents (Claude Code, Codex, Cursor, Copilot and others) working in this repository. Everything here is derived from the files actually in the tree, so trust it over guesses, and update it when the facts change.

## What this repository is

A portable system for splitting work into numbered task prompt files (`prompts/<category>/NN-slug.md`), indexed in `TASK-MANIFEST.md`, so many parallel agent chats can each run one task by number. See `README.md` for the full guide.

- Source: https://github.com/nirholas/task-queue-system
- License: Other (see the LICENSE file)

## Repository layout

- `.github/agents/`: `task-runner` and `prompt-writer` agent definitions
- `PROMPT-SPEC.md`: required format of every prompt file
- `TASK-MANIFEST.md`: numbered index that `@task-runner N` resolves against
- `prompts/`: task files; `prompts/example/` is the smallest valid one
- `scripts/task-queue.sh`: bash tool to generate, sync, list, look up and validate the manifest
- `tests/task-queue.test.sh`: tests for the tool
- `examples/`: `demo.sh` walkthrough and `todo-api/`, a model three-task queue
- `plugins/task-queue/`: Claude Code skills for running and writing tasks
- `README.md`, `llms.txt`, `llms-full.txt`, `LICENSE`

## Setup

There is no package manifest and nothing to install. The tool needs bash, `find`, `awk` and `sort`.

## Commands

- Test: `tests/task-queue.test.sh`
- Check this repo's queue: `scripts/task-queue.sh validate`
- Resolve a task number: `scripts/task-queue.sh lookup N`
- After adding or removing prompt files: `scripts/task-queue.sh --write sync` (keeps numbers already handed out). Do not use `generate` on a queue that is already in use: it renumbers every task.
- `llms-full.txt` is the README inlined without badges and the growth footer; regenerate it when the README changes.

## Conventions

- `.env` files are gitignored; never commit credentials, and read configuration from environment variables.
- Commit messages follow Conventional Commits (`type(scope): summary`), matching the existing history.
- Read the surrounding code before adding to it, and match its naming, file organisation and error-handling style.
- Keep `README.md` accurate: if a change alters behaviour, commands or configuration, update the docs in the same commit.
- Do not leave TODO comments, stub functions, placeholder data or commented-out code behind. Finish what you start or leave it out.
- Small, focused commits with a subject line that describes the change, not the act of committing.

## Where to raise things

- Bugs and feature requests: https://github.com/nirholas/task-queue-system/issues
- Questions and ideas: https://github.com/nirholas/task-queue-system/discussions
- Security issues: report privately at https://github.com/nirholas/task-queue-system/security/advisories/new, never in a public issue.
