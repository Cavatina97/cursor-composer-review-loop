---
name: cursor-composer-review-loop
description: Use this skill for non-trivial coding tasks when the user wants Codex to save context by delegating implementation to local Cursor Agent CLI with Composer 2.5 Fast by default. Codex should plan briefly, hand off a plan/task file when context is complex, dispatch work to Cursor Composer, answer Cursor's blocking questions when possible, review the actual diff, request fixes when needed, run validation, and only accept passing work.
---

# Cursor Composer Review Loop

Use local Cursor Agent CLI as the implementation executor, with Composer 2.5 Fast by default.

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

If `composer-2.5-fast` is not accepted, run `agent models` or `agent --list-models`, then pass the exact Composer model id with `-Model`.

## Workflow

1. Codex reads enough context to write a clear task and acceptance criteria.
2. For complex tasks, Codex writes a handoff file inside the target repo, preferably `artifacts/cursor-task/current-task.md`, containing the plan, requirements, acceptance criteria, validation commands, and any answers/assumptions already known. The handoff file may be untracked and temporary.
3. Codex dispatches implementation to Cursor Composer. Prefer `-PromptFile` when a handoff file exists:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File "<skill_dir>\scripts\dispatch-cursor.ps1" -WorkingDirectory "<repo>" -Prompt "<task prompt>" -Model "composer-2.5-fast" -TimeoutSeconds 7200 -RetryCount 1 -Force
powershell -NoProfile -ExecutionPolicy Bypass -File "<skill_dir>\scripts\dispatch-cursor.ps1" -WorkingDirectory "<repo>" -PromptFile "<repo>\artifacts\cursor-task\current-task.md" -Model "composer-2.5-fast" -TimeoutSeconds 7200 -RetryCount 1 -Force
```

4. Cursor may inspect files, edit code, and run focused validation.
5. Codex reviews the real working-tree diff and chooses/runs final validation.
6. If the diff has bugs, unrelated churn, broad refactors, missing error handling, failed validation, or does not satisfy the handoff file, Codex rejects it with specific feedback and dispatches a correction.
7. Stop after 3 failed review rounds only after applying the question-answer loop below. Ask the user for direction when the same true blocker remains after 3 rounds.

## Plan Handoff Files

Use a handoff file when the task has detailed requirements, prior discussion, or a formal plan. This avoids losing long plans in shell quoting, terminal encoding, or model context transfer.

The handoff file should be concise but decision-complete:

```markdown
# Cursor Task

## Objective
...

## Requirements
- ...

## Acceptance Criteria
- ...

## Validation
- ...

## Known Answers / Assumptions
- ...

## Do Not
- Do not commit, push, deploy, or run destructive git commands.
```

The dispatch prompt/file must explicitly say: "Read this entire file first. Implement it. If you believe information is missing, state the specific missing decision and continue with any non-blocked work."

If Cursor claims a plan was not provided, treat that as a failed attempt unless the handoff file was missing or unreadable. Re-dispatch with the same `-PromptFile`, include the file path at the top, and instruct Cursor to read it with a shell command before reasoning.

## Cursor Question-Answer Loop

Cursor may return questions instead of code. Codex remains the coordinator and should answer when possible.

1. Classify Cursor's response:
   - **Implementation question:** answer from the handoff file, repo, tests, or current conversation.
   - **Discoverable fact:** inspect the repo locally, then answer Cursor.
   - **Product decision:** ask the user only if no safe default exists in the handoff file or conversation.
   - **Non-blocking uncertainty:** choose the documented default and tell Cursor to proceed.
2. Re-dispatch a correction prompt containing:
   - Cursor's question or blocker, quoted briefly.
   - Codex's answer.
   - The original handoff file path, or the full relevant excerpt if no file exists.
   - "Continue implementation now; do not stop on the same question again."
3. Do not count a Cursor question as a final failure until Codex has attempted to answer it at least once.
4. Count it as a failed review round when Cursor:
   - asks for a plan that exists in the handoff file,
   - performs only an audit without implementing,
   - reports success without relevant diffs,
   - changes unrelated files broadly,
   - ignores explicit acceptance criteria.

If the same blocker repeats for 3 rounds after Codex supplied answers, stop and report the unresolved blocker with the commands/prompts used.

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
- for complex tasks, tell Cursor to read the handoff file first and cite it in its final report

## Model Selection

Default to `composer-2.5-fast`. If the user specifies another model name, verify the exact Cursor model id before dispatch:

```powershell
& "D:\cursor-agent\agent.cmd" models
```

Map user shorthand to the closest exact id only when unambiguous. For example, if the user says `glm5.2`, use `glm-5.2-high` unless they explicitly ask for `glm-5.2-max`. State the mapping in the user update before dispatching.

Codex may edit directly only for tiny mechanical fixes, final integration, or when the user explicitly asks Codex to take over.

## Command Mapping

- `-Model "composer-2.5-fast"` maps to `--model composer-2.5-fast`.
- `-Force` maps to `--force`; omit it for safer interactive approval behavior.
- `-Trust` defaults to true and maps to `--trust`, which headless Cursor commonly requires.
- `-ApproveMcps` maps to `--approve-mcps` for workflows that rely on Cursor MCP servers.
- `-AgentCommand` can point to an explicit CLI path such as `D:\cursor-agent\agent.cmd`.
