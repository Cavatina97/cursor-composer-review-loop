---
name: cursor-composer-review-loop
description: Use this skill for non-trivial coding tasks when the user wants Codex to save context by delegating implementation to local Cursor Agent CLI with Composer 2.5. Codex should plan briefly, dispatch work to Cursor Composer, review the actual diff, request fixes when needed, run validation, and only accept passing work.
---

# Cursor Composer Review Loop

Use local Cursor Agent CLI as the implementation executor, with Composer 2.5 by default.

This skill is modeled after `claude-code-review-loop`: the external agent writes code, but Codex remains responsible for quality control.

## Preconditions

Before the first real task, verify the standalone Cursor Agent CLI is available:

```powershell
agent --version
agent login
agent -p --trust --output-format text "Say only OK"
```

Some installers document authentication as `agent auth`; this Cursor Agent build's help text uses `agent login`. An API key also works via `CURSOR_API_KEY`.

The dispatcher searches for `agent`, then `cursor-agent`, then `D:\cursor-agent\agent.cmd` on Windows. Do not use `cursor agent` as a fallback unless it has been proven to run headless tasks on this machine. Some Cursor desktop wrappers print unknown-option warnings and exit 0 without running the agent.

If `composer-2.5` is not accepted, run `agent models` or `agent --list-models`, then pass the exact Composer model id with `-Model`.

## Workflow

1. Codex reads only enough context to write a clear task.
2. Codex dispatches implementation to Cursor Composer:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File "<skill_dir>\scripts\dispatch-cursor.ps1" -WorkingDirectory "<repo>" -Prompt "<task prompt>" -Model "composer-2.5" -TimeoutSeconds 7200 -RetryCount 1 -Force
```

3. Cursor may inspect files, edit code, and run focused validation.
4. Codex reviews the real working-tree diff and chooses/runs final validation.
5. If the diff has bugs, unrelated churn, broad refactors, missing error handling, or failed validation, Codex rejects it with specific feedback and dispatches a correction.
6. Stop after 3 failed review rounds and ask the user for direction.

## Waiting Rules

- Cursor Agent can be slow. When calling the dispatch script from a tool, set that tool's timeout to at least 7200000 ms.
- On Windows, call the dispatcher with `powershell -NoProfile -ExecutionPolicy Bypass -File` so local execution policy does not block the `.ps1` file.
- Do not treat a short tool timeout as task failure. Re-run with a longer timeout first.
- Default script timeout is 7200 seconds. Use 1800 seconds only for small tasks.
- The script retries once automatically after a timeout.
- If Cursor still times out after all retries, inspect whether files changed, then split the task smaller and dispatch again.

## Dispatch Prompt

Keep prompts short but specific:

- what to change
- relevant files or areas
- acceptance criteria
- keep changes scoped
- follow existing patterns
- run relevant validation
- do not commit, push, or deploy
- report changed files and validation result
- keep working until the task is complete or blocked; do not stop just because the task is taking time

Codex may edit directly only for tiny mechanical fixes, final integration, or when the user explicitly asks Codex to take over.

## Command Mapping

- `-Model "composer-2.5"` maps to `--model composer-2.5`.
- `-Force` maps to `--force`; omit it for safer interactive approval behavior.
- `-Trust` defaults to true and maps to `--trust`, which headless Cursor commonly requires.
- `-ApproveMcps` maps to `--approve-mcps` for workflows that rely on Cursor MCP servers.
- `-AgentCommand` can point to an explicit CLI path such as `D:\cursor-agent\agent.cmd`.
