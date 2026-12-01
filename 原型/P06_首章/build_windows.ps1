param([switch]$ReleaseClean)

$ErrorActionPreference = 'Stop'
$project = $PSScriptRoot
$workspace = Split-Path -Parent (Split-Path -Parent $project)
$toolchain = Join-Path $workspace '.toolchain/godot/editor/Godot_v4.7.2-stable_win64_console.exe'
$python = Join-Path $workspace 'local/p03_sol4_20261105/dist/p03-windows-x64-write-candidate5/runtime/python.exe'
$licenseTool = Join-Path $workspace '_tools/package_godot_licenses.py'
$pckTool = Join-Path $workspace '_tools/verify_p06_pck.py'
$template = Join-Path $workspace '.toolchain/godot/templates/windows_release_x86_64.exe'
& $python -X utf8 -B $licenseTool preflight --template $template
if ($LASTEXITCODE -ne 0) { throw "P06 Windows notice preflight failed ($LASTEXITCODE)" }

$build = Join-Path $project 'build'
$tag = (Get-Date -Format 'yyyyMMdd-HHmmss') + '-' + [guid]::NewGuid().ToString('N').Substring(0, 6)
$releaseId = "windows-$tag"
$release = Join-Path $build $releaseId
# Publish only verified packages under windows-* so a failed build cannot become the playtest default.
$staging = Join-Path $build "staging-$tag"
New-Item -ItemType Directory -Path $staging | Out-Null
New-Item -ItemType File -Path (Join-Path $build '.gdignore') -Force | Out-Null
$logs = $staging
$preset = 'Windows Desktop'
$pckOptions = @()
if ($ReleaseClean) {
    $preset = 'Windows Desktop Release Clean'
    $pckOptions = @('--release-clean')
    $logs = (New-Item -ItemType Directory -Path (Join-Path $build "logs-$tag")).FullName
}

& $toolchain --headless --path $project --log-file (Join-Path $logs 'import.log') --import
if ($LASTEXITCODE -ne 0) { throw "Godot asset import failed: $LASTEXITCODE" }

# Walk the same source tree as Godot, pruning generated directories before descending.
function Get-ProjectScripts([string]$directory) {
    foreach ($item in Get-ChildItem -LiteralPath $directory) {
        if ($item.PSIsContainer) {
            if (-not $item.Name.StartsWith('.') -and -not (Test-Path -LiteralPath (Join-Path $item.FullName '.gdignore'))) {
                Get-ProjectScripts $item.FullName
            }
        } elseif ($item.Extension -eq '.gd') {
            $item
        }
    }
}

$scriptLog = Join-Path $logs 'script-check.log'
$singleLog = Join-Path $logs 'current-script.log'
foreach ($file in Get-ProjectScripts $project | Sort-Object FullName) {
    $resource = 'res://' + $file.FullName.Substring($project.Length + 1).Replace('\', '/')
    Add-Content -LiteralPath $scriptLog -Encoding UTF8 -Value "=== $resource ==="
    & $toolchain --headless --path $project --log-file $singleLog --check-only --script $resource
    $scriptExit = $LASTEXITCODE
    $diagnostics = Get-Content -LiteralPath $singleLog -Encoding UTF8 -Raw
    Add-Content -LiteralPath $scriptLog -Encoding UTF8 -Value $diagnostics
    Remove-Item -LiteralPath $singleLog
    if ($scriptExit -ne 0 -or $diagnostics -match 'SCRIPT ERROR|Parse Error|Compile Error') {
        throw "Script validation failed: $resource ($scriptExit). See $scriptLog"
    }
}

$pythonScripts = @(Get-ChildItem -LiteralPath (Join-Path $project 'sidecar') -File -Filter '*.py' | Sort-Object Name)
Add-Content -LiteralPath $scriptLog -Encoding UTF8 -Value ("=== py_compile: " + ($pythonScripts.Name -join ', ') + " ===")
# py_compile writes bytecode even with -B. Put it in a temporary directory outside sidecar.
$compilePython = @"
import pathlib, py_compile, sys, tempfile
with tempfile.TemporaryDirectory() as cache:
    for source in map(pathlib.Path, sys.argv[1:]):
        py_compile.compile(str(source), cfile=str(pathlib.Path(cache) / (source.name + 'c')), doraise=True)
"@
& $python -X utf8 -B -c $compilePython $pythonScripts.FullName
if ($LASTEXITCODE -ne 0) { throw "Sidecar py_compile failed ($LASTEXITCODE)" }

& $python -B (Join-Path $project 'sidecar/stage.py') (Join-Path $staging 'sidecar') --release-id $releaseId
if ($LASTEXITCODE -ne 0) { throw "Python runtime staging failed ($LASTEXITCODE)" }
$exe = Join-Path $staging 'P06.exe'
& $toolchain --headless --path $project --log-file (Join-Path $logs 'export.log') --export-release $preset $exe
if ($LASTEXITCODE -ne 0 -or -not (Test-Path -LiteralPath $exe -PathType Leaf)) { throw "Godot export failed ($LASTEXITCODE)" }
$assetNotices = New-Item -ItemType Directory -Path (Join-Path $staging 'licenses')
Copy-Item -LiteralPath (Join-Path $workspace '发布维护/p06-asset-sources.txt') -Destination $assetNotices
& $python -X utf8 -B $pckTool $exe @pckOptions --asset-project $project
if ($LASTEXITCODE -ne 0) { throw "P06 PCK validation failed ($LASTEXITCODE)" }
Copy-Item -LiteralPath (Join-Path $project 'sidecar/恢复存档.cmd') -Destination $staging
& $python -X utf8 -B $licenseTool attach --output $staging
if ($LASTEXITCODE -ne 0) { throw "P06 Windows notice staging or verification failed ($LASTEXITCODE)" }
[IO.Directory]::Move($staging, $release)
Get-Item -LiteralPath $release | Select-Object -ExpandProperty FullName
