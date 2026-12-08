# Task Queue System - Portable Installation Guide 

<!-- three.ws:badges -->
[![GitHub stars](https://img.shields.io/github/stars/nirholas/task-queue-system?style=flat&logo=github)](https://github.com/nirholas/task-queue-system/stargazers) [![Last commit](https://img.shields.io/github/last-commit/nirholas/task-queue-system?style=flat)](https://github.com/nirholas/task-queue-system/commits) [![PRs welcome](https://img.shields.io/badge/PRs-welcome-brightgreen?style=flat)](https://github.com/nirholas/task-queue-system/pulls) [![AI agent friendly](https://img.shields.io/badge/AI%20agents-AGENTS.md%20%2B%20llms.txt-6d5dfc?style=flat)](https://github.com/nirholas/task-queue-system/blob/HEAD/AGENTS.md)
<!-- /three.ws:badges -->


> **Copy this system to any Git repo to enable numbered task dispatch across 50+ parallel agent chats.**

---

## What This System Does

Enables you to:
1. Break large work into individual task `.md` files
2. Number them in a manifest
3. Open 50 VS Code Copilot chats
4. Type `@task-runner 1` through `@task-runner 50`
5. Each agent reads its task file and executes it completely

**Zero manual copy-paste. Zero coordination. Fully parallelized execution.**

This repository contains the two agent definitions (`task-runner`, `prompt-writer`), the prompt format spec, and `scripts/task-queue.sh`, a dependency-free bash tool that builds, queries and validates the numbered manifest.

---

## Try It in 60 Seconds

No VS Code or Copilot needed. You only need bash:

```bash
git clone https://github.com/nirholas/task-queue-system.git
cd task-queue-system

./examples/demo.sh                    # validate a queue, resolve numbers, add a prompt without renumbering
scripts/task-queue.sh validate        # check this repo's manifest and prompts against PROMPT-SPEC.md
scripts/task-queue.sh lookup 1        # prints prompts/example/01-sample-task.md, what @task-runner 1 reads
```

`examples/todo-api/` is a complete three-task queue (two backend prompts, one frontend) you can read as a model for your own prompts.

---

## Installation (5 Minutes)

### 1. Copy Core Files

```bash
git clone https://github.com/nirholas/task-queue-system.git /tmp/task-queue-system

# In your target repo
mkdir -p .github/agents scripts
cp /tmp/task-queue-system/.github/agents/task-runner.agent.md .github/agents/
cp /tmp/task-queue-system/.github/agents/prompt-writer.agent.md .github/agents/
cp /tmp/task-queue-system/PROMPT-SPEC.md .
cp /tmp/task-queue-system/scripts/task-queue.sh scripts/    # manifest tool (recommended)
```

### 2. Create Your Prompts Directory

```bash
mkdir -p prompts
```

Create task files in `prompts/<category>/NN-<slug>.md` following the format in `PROMPT-SPEC.md`. Start from `examples/todo-api/prompts/` if you want a model.

**Example structure**:
```
prompts/
  frontend/
    01-dashboard-layout.md
    02-responsive-design.md
    03-dark-mode.md
  backend/
    01-api-routes.md
    02-database-schema.md
    03-websocket-server.md
  tests/
    01-unit-tests.md
    02-integration-tests.md
```

### 3. Generate TASK-MANIFEST.md

Run this in your repo root:

```bash
scripts/task-queue.sh --write generate
```

This scans `prompts/`, skips `README.md` files and `archived/` directories, and writes a numbered index. Each row is `| number | category | file |`, where the category is the first directory under `prompts/`. Prompts that live elsewhere: add `--dir`, once per directory (for example `--dir docs/tasks --dir missions`).

### 4. Verify

```bash
scripts/task-queue.sh validate
```

`validate` checks that numbers are unique, every listed file exists, every prompt file is listed, and every prompt has the sections `PROMPT-SPEC.md` requires, in order (`# Prompt NN: Title`, Context, Rules, File Ownership, Task, Verification, Success Criteria). It prints one line per problem and exits 1 if there is any.

### 5. Commit

```bash
git add .github/ prompts/ scripts/ PROMPT-SPEC.md TASK-MANIFEST.md
git commit -m "feat: add task queue system for parallel agent dispatch"
git push
```

---

## Usage in New Repo

### Execute Tasks

Open VS Code Copilot Chat in the new repo:

```
@task-runner 1
@task-runner 2
...
```

The agent reads `TASK-MANIFEST.md`, finds the file path, reads the prompt, executes it.

### Dispatch 100 Chats Fast

Use this exact pattern for high-throughput dispatch:

1. Open as many chats as you want (for example 100).
2. In each chat, paste exactly one line: `@task-runner <number>`.
3. Use unique numbers per chat to avoid duplicate work.
4. Do not paste the whole prompt content manually; the agent resolves the number from `TASK-MANIFEST.md` and reads the task file itself.

Example batch:

```text
@task-runner 1
@task-runner 2
@task-runner 3
...
@task-runner 100
```

Expected behavior per chat:
- Resolve number -> file path from `TASK-MANIFEST.md`
- Read full task `.md`
- Implement all required work
- Run scoped verification
- Report completion (and commit/push only if requested)

### Create New Tasks

```
@prompt-writer Build a complete authentication system with OAuth, JWT, and MFA
```

The agent creates individual `.md` files, appends to `TASK-MANIFEST.md`, commits. Run `scripts/task-queue.sh validate` afterwards to confirm the manifest and prompts line up.

---

## Customizing for Your Repo

### Update task-runner.agent.md

If your repo uses different commands/tools, edit `.github/agents/task-runner.agent.md`:

```markdown
### Workflow
...
7. Run `npm run typecheck` after TypeScript changes.  # <-- customize this
8. Run `npm test` to verify.                          # <-- and this
...
```

### Update PROMPT-SPEC.md

If your repo has different conventions (e.g., Python instead of TypeScript), update `PROMPT-SPEC.md`:

```markdown
## Required Sections
...
## Verification
Exact commands to verify the task is complete:
```bash
poetry run pytest              # <-- customize for your tech stack
poetry run mypy .
poetry run black --check .
```
...
```

### Add Repo-Specific Rules

In `PROMPT-SPEC.md`, add a "Repo Conventions" section:

```markdown
## Repo Conventions

- Use `pnpm` instead of `npm`
- Format with `biome` instead of `prettier`
- All API calls use `ky` instead of `fetch`
- Tests live in `__tests__/` not `tests/`
```

The `@prompt-writer` agent reads this file before creating new prompts, so it will follow your conventions.

---

## The Manifest Tool

`scripts/task-queue.sh` is a single bash file (bash 4+, `find`, `awk`, `sort`; no install step).

| Command | What it does |
|---------|--------------|
| `generate` | Prints a fresh manifest, files sorted by path and numbered from 1. Renumbers everything. |
| `sync` | Prints the manifest with existing numbers kept, deleted files dropped and new files appended with the next free numbers. |
| `list` | Prints each row as number, category, file (tab separated). |
| `lookup N` | Prints the prompt path for task N. Fails with a clear message if N is missing, duplicated, or its file is gone. |
| `validate` | Checks the manifest and every prompt against the spec. |

Options: `-C DIR` (repo root), `--dir DIR` (prompt directory, repeatable, default `prompts`), `--manifest FILE` (default `TASK-MANIFEST.md`), `--write` (write the file instead of printing, for `generate` and `sync`).

---

## Regenerating the Manifest

Once you have handed task numbers to running chats, **use `sync`, not `generate`**. Adding a prompt that sorts earlier would make `generate` shift every later number, so `@task-runner 12` in an open chat would silently run a different task. `sync` keeps every number that is still in use:

```bash
scripts/task-queue.sh --write sync
git add TASK-MANIFEST.md
git commit -m "chore: add new prompts to the task manifest"
```

`sync` reports each dropped and added task on stderr. Numbers are never reused while a higher number exists, but if the highest-numbered task is deleted its number can be handed out again by a later `sync`.

`examples/demo.sh` shows the difference with real output.

---

## Example: Porting to Another Repo

Your repo already keeps task files in `docs/tasks/` and `missions/`:

```bash
cd /path/to/target-repo

# Copy core files
mkdir -p .github/agents scripts
cp /tmp/task-queue-system/.github/agents/*.md .github/agents/
cp /tmp/task-queue-system/PROMPT-SPEC.md .
cp /tmp/task-queue-system/scripts/task-queue.sh scripts/

# Index the existing task files
scripts/task-queue.sh --dir docs/tasks --dir missions --write generate

# Check the result
scripts/task-queue.sh --dir docs/tasks --dir missions validate
```

Files directly inside a scanned directory get that directory's name as category (`tasks`, `missions`); files in a subdirectory get the subdirectory's name. Existing task files that do not follow `PROMPT-SPEC.md` will be reported by `validate`; the manifest and `@task-runner` still work with them.

---

## Key Files Reference

| File | Role | Required? |
|------|------|-----------|
| `.github/agents/task-runner.agent.md` | Executes tasks by number | Yes |
| `.github/agents/prompt-writer.agent.md` | Creates new tasks | Yes |
| `PROMPT-SPEC.md` | Format spec for prompts | Yes |
| `TASK-MANIFEST.md` | Numbered index | Yes |
| `scripts/task-queue.sh` | Builds, queries and validates the manifest | Recommended |
| `prompts/` | Your task files | Yes (or any dir) |
| `examples/todo-api/` | Model queue: 3 prompts and their manifest | Reference only |
| `examples/demo.sh` | Runnable walkthrough of the manifest tool | Reference only |
| `tests/task-queue.test.sh` | Tests for the manifest tool | Reference only |

---

## Troubleshooting

### Agent doesn't recognize @task-runner

Reload VS Code: `Cmd+Shift+P` then "Reload Window"

VS Code Copilot scans `.github/agents/*.agent.md` on startup.

### Task manifest lookup fails

```bash
scripts/task-queue.sh lookup 42
```

It prints the file path for task 42, or says exactly what is wrong: the number is not in the manifest (and which numbers are), it is listed twice, or its file does not exist. `scripts/task-queue.sh validate` reports every such problem at once.

### Agent creates prompts with wrong format

`@prompt-writer` reads `PROMPT-SPEC.md` before writing. If the spec is wrong, update it and re-run. Run `scripts/task-queue.sh validate` after it finishes to catch missing sections or a title number that does not match the file name.

---

## Development

```bash
tests/task-queue.test.sh     # builds real prompt trees in a temp dir and runs the tool against them
```

---

## Support & Contributing

Issues and pull requests are welcome on [nirholas/task-queue-system](https://github.com/nirholas/task-queue-system/issues).

**License**: See [LICENSE](LICENSE): Copyright 2026 nirholas, all rights reserved.

## Star History

[![Star History Chart](https://api.star-history.com/svg?repos=nirholas/task-queue-system&type=Date)](https://www.star-history.com/#nirholas/task-queue-system&Date)

<!-- three.ws:growth -->
## Support the project

If task-queue-system saves you time, **[star it on GitHub](https://github.com/nirholas/task-queue-system)**. Stars are how other developers and AI agents find the repositories worth trusting, and they cost you one click.

Know someone who would use it? [Post on X](https://twitter.com/intent/tweet?text=task-queue-system%3A%20Portable%20guide%20for%20splitting%20work%20into%20numbered%20task%20files%20and%20dispatching%20them%20across%20many&url=https%3A%2F%2Fgithub.com%2Fnirholas%2Ftask-queue-system) · [Share on Bluesky](https://bsky.app/intent/compose?text=task-queue-system%3A%20Portable%20guide%20for%20splitting%20work%20into%20numbered%20task%20files%20and%20dispatching%20them%20across%20many%20https%3A%2F%2Fgithub.com%2Fnirholas%2Ftask-queue-system) · [Share on LinkedIn](https://www.linkedin.com/sharing/share-offsite/?url=https%3A%2F%2Fgithub.com%2Fnirholas%2Ftask-queue-system) · [Submit to Hacker News](https://news.ycombinator.com/submitlink?u=https%3A%2F%2Fgithub.com%2Fnirholas%2Ftask-queue-system&t=task-queue-system%3A%20Portable%20guide%20for%20splitting%20work%20into%20numbered%20task%20files%20and%20dispatching%20them%20across%20many) · [Share on Reddit](https://www.reddit.com/submit?url=https%3A%2F%2Fgithub.com%2Fnirholas%2Ftask-queue-system&title=task-queue-system%3A%20Portable%20guide%20for%20splitting%20work%20into%20numbered%20task%20files%20and%20dispatching%20them%20across%20many)

## Built for AI agents too

Coding agents and LLM tooling can read this repo directly: [AGENTS.md](./AGENTS.md), [llms.txt](./llms.txt), [llms-full.txt](./llms-full.txt). Point an agent at `https://github.com/nirholas/task-queue-system` and it has the context it needs.

## More from the same author

- [All repositories by nirholas](https://github.com/nirholas/nirholas#readme): the full catalog, grouped by topic
- [three.ws](https://three.ws): the platform for 3D AI agents with Solana wallets, a skill marketplace and x402 payments
- Questions or ideas: [open an issue](https://github.com/nirholas/task-queue-system/issues) or [start a discussion](https://github.com/nirholas/task-queue-system/discussions)

## Contributors

[![Contributors](https://contrib.rocks/image?repo=nirholas/task-queue-system)](https://github.com/nirholas/task-queue-system/graphs/contributors)

<!-- /three.ws:growth -->
