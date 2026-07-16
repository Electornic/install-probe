#!/usr/bin/env pwsh
# install-probe — preflight + self-test (PowerShell, Windows/cross-platform pwsh)
#
# Mirrors scripts/preflight.sh exactly (same marker + output structure).
# READ-ONLY: no mutations, no network, no installs. See reference.md.

$ErrorActionPreference = 'Continue'

# --- resolve skill dir (parent of scripts/) ---
$ScriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$SkillDir  = Split-Path -Parent $ScriptDir

# --- version: single source of truth (..\VERSION) ---
$VersionFile = Join-Path $SkillDir 'VERSION'
if (Test-Path $VersionFile) {
    $Version = (Get-Content -Raw $VersionFile).Trim()
} else {
    $Version = 'unknown'
}
if ([string]::IsNullOrWhiteSpace($Version)) { $Version = 'unknown' }

# --- expected tools (see preflight.sh for REQUIRED vs EXPECTED semantics) ---
$Required = @()
$Expected = @('git','node','python3','curl')

# --- host/agent detection (best-effort) ---
function Get-HostAgent {
    if ($env:CLAUDECODE -eq '1' -or $env:CLAUDE_CODE_ENTRYPOINT) { return 'claude-code' }
    if ($env:CODEX_HOME -or $env:CODEX_SANDBOX) { return 'codex' }
    if ($env:OPENCLAW_HOME -or $env:OPENCLAW_SESSION) { return 'openclaw' }
    if ($env:HERMES_HOME -or $env:HERMES_SESSION) { return 'hermes' }
    if ($env:CURSOR_TRACE_ID) { return 'cursor' }
    if ($env:GEMINI_CLI) { return 'gemini-cli' }
    if ($env:TERM_PROGRAM) { return "shell:$($env:TERM_PROGRAM)" }
    return 'unknown'
}
$HostAgent = Get-HostAgent

# --- tool checks ---
$present = 0
$total = 0
$missingExpected = @()
$rows = @()

foreach ($name in $Expected) {
    $total++
    $cmd = Get-Command $name -ErrorAction SilentlyContinue
    if ($cmd) {
        $ver = ''
        try { $ver = (& $name --version 2>&1 | Select-Object -First 1) } catch { $ver = '' }
        if ([string]::IsNullOrWhiteSpace($ver)) { $ver = '(version unknown)' }
        $rows += ('[found]   {0,-9} {1}' -f $name, $ver)
        $present++
    } else {
        $rows += ('[missing] {0,-9} {1}' -f $name, '(not on PATH)')
        $missingExpected += $name
    }
}

# --- required-tool gate ---
$missingRequired = @()
foreach ($name in $Required) {
    if (-not (Get-Command $name -ErrorAction SilentlyContinue)) { $missingRequired += $name }
}

# --- emit report ---
Write-Output '=== install-probe ==='
Write-Output "INSTALL_PROBE_OK::install-probe@$Version"
Write-Output "version:    $Version"
Write-Output "host/agent: $HostAgent"
Write-Output '--- preflight (expected runtimes/CLIs) ---'
foreach ($r in $rows) { Write-Output $r }

if ($missingRequired.Count -gt 0) {
    Write-Output ('preflight:  FAIL — missing required: ' + ($missingRequired -join ' '))
    Write-Output '  fix: install the tool(s) above, then re-run.'
    Write-Output '  note: install-probe reports gaps; it does NOT auto-install (install is out of scope).'
    Write-Output '=== end install-probe ==='
    exit 1
}

Write-Output "preflight:  $present/$total expected present; 0 required missing -> OK"
if ($missingExpected.Count -gt 0) {
    Write-Output ('  note: missing expected tool(s): ' + ($missingExpected -join ' ') + ' — non-fatal (demonstrative check).')
}
Write-Output '=== end install-probe ==='
exit 0
