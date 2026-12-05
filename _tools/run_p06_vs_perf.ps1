<#
.SYNOPSIS
Build and measure the current P06 assets, or measure an explicit existing package.
.EXAMPLE
.\_tools\run_p06_vs_perf.ps1 -Fixtures D:\review\fixture-bundle\manifest.json -Compare D:\review\baseline\summary.json
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)][string]$Fixtures,
    [string]$Compare,
    [string]$Package,
    [string]$Output,
    [switch]$Readback,
    [double]$FirstFrameBudgetMs = 0,
    [double]$SceneStartupBudgetMs = 0
)

$ErrorActionPreference = 'Stop'
$workspace = Split-Path -Parent $PSScriptRoot
$project = Join-Path $workspace '原型/P06_首章'
$editor = Join-Path $workspace '.toolchain/godot/editor/Godot_v4.7.2-stable_win64.exe'
$python = Join-Path $workspace 'local/p03_sol4_20261105/dist/p03-windows-x64-write-candidate5/runtime/python.exe'
$fixturePath = (Resolve-Path -LiteralPath $Fixtures).Path
if (-not $Output) {
    $tag = (Get-Date -Format 'yyyyMMdd-HHmmss') + '-' + [guid]::NewGuid().ToString('N').Substring(0, 6)
    $Output = Join-Path $project "evidence/vs-perf-$tag"
}
$Output = [IO.Path]::GetFullPath($Output)
if (Test-Path -LiteralPath $Output) { throw "Choose a new report directory: $Output" }
New-Item -ItemType Directory -Force -Path (Split-Path -Parent $Output) | Out-Null

if (-not $Package) {
    # Import new assets and export before measuring; never silently sample an old build.
    $buildLog = "$Output-build.log"
    & (Join-Path $project 'build_windows.ps1') -ReleaseClean *> $buildLog
    if ($LASTEXITCODE -ne 0) { throw "Player build failed. See $buildLog" }
    $release = Get-Content -LiteralPath $buildLog | Where-Object {
        $_ -match '^[A-Za-z]:\\.*\\windows-[0-9]{8}-[0-9]{6}-[0-9a-f]{6}$'
    } | Select-Object -Last 1
    if (-not $release) { throw "Build did not report a completed package. See $buildLog" }
    $Package = Join-Path $release 'P06.exe'
}
$Package = (Resolve-Path -LiteralPath $Package).Path
$sidecar = Join-Path (Split-Path -Parent $Package) 'sidecar'
$arguments = @('-X', 'utf8', '-B', (Join-Path $PSScriptRoot 'test_p06_vs_perf.py'),
    '--exe', $editor, '--pack', $Package, '--sidecar', $sidecar,
    '--fixtures', $fixturePath, '--output', $Output)
if ($Compare) { $arguments += @('--compare', (Resolve-Path -LiteralPath $Compare).Path) }
if ($Readback) { $arguments += '--readback' }
if ($FirstFrameBudgetMs -gt 0) {
    $arguments += @('--first-frame-budget-ms', $FirstFrameBudgetMs.ToString([Globalization.CultureInfo]::InvariantCulture))
}
if ($SceneStartupBudgetMs -gt 0) {
    $arguments += @('--scene-startup-budget-ms', $SceneStartupBudgetMs.ToString([Globalization.CultureInfo]::InvariantCulture))
}
& $python @arguments
if ($LASTEXITCODE -ne 0) { throw "Performance checks failed. See $Output\summary.json" }
