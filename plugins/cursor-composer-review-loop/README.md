# Cursor Composer Review Loop

A small Codex plugin inspired by `diudiuyoubaigei/claude-code-review-loop`.

It lets Codex delegate implementation to the local Cursor Agent CLI with Composer 2.5, then keeps Codex responsible for planning, diff review, final validation, and deciding whether to ask for a correction.

## Requirements

- Cursor Agent CLI available as `agent` or `cursor-agent`
- Cursor account login or `CURSOR_API_KEY` configured for the CLI
- A working headless smoke test:

```powershell
agent login
agent -p --trust --output-format text "Say only OK"
```

Some installers document this as `agent auth`; this build's help text uses `agent login`.

If your machine only has `cursor agent` from the Cursor desktop app and not standalone `agent` or `cursor-agent`, install the standalone Cursor Agent CLI first. The desktop wrapper can exit successfully while doing no headless work.

## Usage

Ask Codex to use the skill:

```text
Use Cursor Composer Review Loop to implement this feature.
```

Codex should dispatch with:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File "<skill_dir>\scripts\dispatch-cursor.ps1" `
  -WorkingDirectory "C:\path\to\repo" `
  -Prompt "Implement the task, keep changes scoped, run validation, do not commit." `
  -Model "composer-2.5" `
  -TimeoutSeconds 7200 `
  -RetryCount 1 `
  -Force
```

If your Cursor CLI lists a different Composer model id, pass that with `-Model`, for example `composer-2`.

On Windows, if a newly installed `agent` is not visible until a fresh terminal is opened, the dispatcher falls back to `D:\cursor-agent\agent.cmd`.

The examples use `-ExecutionPolicy Bypass` so the dispatcher works on Windows machines where direct `& script.ps1` execution is disabled.

## Workflow

1. Codex reads enough context to write a scoped task prompt.
2. Codex calls `dispatch-cursor.ps1`.
3. Cursor Composer edits files and runs focused validation.
4. Codex reviews the actual working tree diff.
5. If the diff is flawed or validation fails, Codex dispatches a focused correction.
6. After 3 failed review rounds, Codex stops and asks the user for direction.

## Safety

The script uses `--trust` by default because headless Cursor generally requires workspace trust. Use `-Force` only for repositories you trust; it maps to Cursor's `--force` auto-approval mode.
