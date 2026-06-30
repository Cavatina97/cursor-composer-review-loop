param(
  [string]$Prompt,
  [string]$PromptFile,
  [string]$WorkingDirectory,
  [string]$AgentCommand = "D:\cursor-agent\agent.cmd",
  [string]$Model = "composer-2.5-fast",
  [ValidateSet("text", "json", "stream-json")]
  [string]$OutputFormat = "text",
  [int]$TimeoutSeconds = 7200,
  [int]$RetryCount = 1,
  [switch]$Force,
  [bool]$Trust = $true,
  [switch]$ApproveMcps,
  [switch]$StreamPartialOutput
)

$ErrorActionPreference = "Stop"

if ($WorkingDirectory) {
  Set-Location -LiteralPath $WorkingDirectory
}

if ($PromptFile) {
  $Prompt = Get-Content -LiteralPath $PromptFile -Raw
}

if (-not $Prompt) {
  throw "Provide -Prompt or -PromptFile."
}

if ($TimeoutSeconds -lt 1800) {
  throw "TimeoutSeconds must be at least 1800 seconds."
}

$agentPath = $null
if ($AgentCommand) {
  $agentPath = (Get-Command $AgentCommand -ErrorAction Stop).Source
} else {
  $agentCommand = Get-Command agent -ErrorAction SilentlyContinue
  if (-not $agentCommand) {
    $agentCommand = Get-Command cursor-agent -ErrorAction SilentlyContinue
  }

  if ($agentCommand) {
    $agentPath = $agentCommand.Source
  } elseif (Test-Path -LiteralPath "D:\cursor-agent\agent.cmd") {
    $agentPath = "D:\cursor-agent\agent.cmd"
  } elseif (Test-Path -LiteralPath "D:\cursor-agent\cursor-agent.cmd") {
    $agentPath = "D:\cursor-agent\cursor-agent.cmd"
  }
}

if (-not $agentPath) {
  throw "Cursor Agent CLI was not found. Install or expose standalone agent/cursor-agent, then verify: agent -p --trust --output-format text `"Say only OK`""
}

$attemptLimit = [Math]::Max(1, $RetryCount + 1)
$lastOutput = $null

for ($attempt = 1; $attempt -le $attemptLimit; $attempt++) {
  $forceLabel = if ($Force) { "force" } else { "no-force" }
  Write-Host "[dispatch-cursor] attempt $attempt/$attemptLimit, timeout=${TimeoutSeconds}s, model=$Model, $forceLabel"

  $job = Start-Job -ScriptBlock {
    param(
      $CursorAgentPath,
      $TaskPrompt,
      $TargetDirectory,
      $ModelName,
      $Format,
      $UseForceFlag,
      $UseTrustFlag,
      $UseApproveMcpsFlag,
      $UseStreamPartialOutputFlag
    )

    $args = @("-p")

    if ($UseTrustFlag -eq 1) {
      $args += "--trust"
    }

    if ($UseForceFlag -eq 1) {
      $args += "--force"
    }

    if ($UseApproveMcpsFlag -eq 1) {
      $args += "--approve-mcps"
    }

    if ($ModelName) {
      $args += @("--model", $ModelName)
    }

    if ($TargetDirectory) {
      $args += @("--workspace", $TargetDirectory)
      Set-Location -LiteralPath $TargetDirectory
    }

    $args += @("--output-format", $Format)

    if ($UseStreamPartialOutputFlag -eq 1) {
      $args += "--stream-partial-output"
    }

    $args += $TaskPrompt

    $output = & $CursorAgentPath @args 2>&1
    $exitCode = $LASTEXITCODE
    $joined = ($output | Out-String).Trim()

    if ($output) {
      $output
    }

    if ($exitCode -ne 0) {
      if ($joined) {
        throw "Cursor Agent exited with code $exitCode. Output: $joined"
      }
      throw "Cursor Agent exited with code $exitCode."
    } elseif (-not $joined) {
      throw "Cursor Agent exited successfully but produced no output. Run a smoke test: agent -p --trust --output-format text `"Say only OK`""
    }

    if ($joined -match "Warning: '.+' is not in the list of known options") {
      throw "The command produced Cursor desktop unknown-option warnings. Use standalone agent/cursor-agent, not the desktop cursor wrapper."
    }
  } -ArgumentList $agentPath, $Prompt, (Get-Location).Path, $Model, $OutputFormat, [int][bool]$Force, [int][bool]$Trust, [int][bool]$ApproveMcps, [int][bool]$StreamPartialOutput

  $completed = Wait-Job -Job $job -Timeout $TimeoutSeconds
  if ($completed) {
    $lastOutput = Receive-Job -Job $job
    Remove-Job -Job $job
    $lastOutput
    exit 0
  }

  Stop-Job -Job $job
  $lastOutput = Receive-Job -Job $job -ErrorAction SilentlyContinue
  Remove-Job -Job $job

  if ($lastOutput) {
    $lastOutput
  }

  Write-Warning "[dispatch-cursor] Cursor Agent timed out on attempt $attempt."
}

throw "Cursor Agent did not finish after $attemptLimit attempt(s)."
