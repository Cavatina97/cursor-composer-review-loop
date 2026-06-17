# Cursor Composer Review Loop

A Codex workflow plugin/skill that delegates implementation work to the local Cursor Agent CLI using standard Composer 2.5, then leaves Codex responsible for reviewing the real diff and running final validation.

This is modeled after `diudiuyoubaigei/claude-code-review-loop`, but the executor is Cursor Agent instead of Claude Code.

## Requirements

- Cursor Agent installed at `D:\cursor-agent\agent.cmd` or available as `agent`
- Cursor Agent authenticated with `agent login`
- Composer model id `composer-2.5` available

Verify locally:

```powershell
D:\cursor-agent\agent.cmd models
D:\cursor-agent\agent.cmd -p --trust --model composer-2.5 --output-format text "Say only OK"
```

## Install As A Codex Marketplace

```powershell
codex plugin marketplace add <repo-or-local-path>
codex plugin add cursor-composer-review-loop --marketplace cursor-composer-review-loop
```

If Codex CLI is unavailable, copy the skill directly:

```powershell
Copy-Item -Recurse .\plugins\cursor-composer-review-loop\skills\cursor-composer-review-loop `
  C:\Users\admin\.codex\skills\cursor-composer-review-loop
```

## Dispatch Script

The skill calls:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File "<skill_dir>\scripts\dispatch-cursor.ps1" `
  -WorkingDirectory "<repo>" `
  -Prompt "<task prompt>" `
  -Model composer-2.5 `
  -TimeoutSeconds 7200 `
  -RetryCount 1 `
  -Force
```

`composer-2.5-fast` is intentionally not used.

## Workflow

1. Codex writes a concise scoped implementation prompt.
2. Cursor Composer 2.5 edits files and runs focused checks.
3. Codex reviews the actual working tree diff.
4. Codex runs final validation.
5. If needed, Codex dispatches a targeted correction.

