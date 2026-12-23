# build-engine-windows.ps1 -Step sync|gen|bridge|build [-Root folder] [-Tag version] [-Jobs count]: Chromium with Yor's bridge, compiled on
# this Windows PC from Google's own source at the tag, so no engine compiled by anybody else is used.
#
#   sync     depot_tools, the tag and its dependencies; again to resume
#   gen      args.gn (the one of build-chromium-windows.sh) and the ninja files
#   bridge   Yor's readable patches into the checkout (engine/chromium/apply-desktop.py)
#   build    chrome, in out\Yor
#
# Needs Visual Studio 2026 with C++, ATL and MFC, the Windows SDK Chromium asks for with its Debugging Tools, and about 150 GB.
param(
    [Parameter(Mandatory)][ValidateSet("sync", "gen", "bridge", "build")][string]$Step,
    [string]$Root = "C:\yor-engine",
    [string]$Tag = "",
    [int]$Jobs = 0
)
$ErrorActionPreference = "Stop"
$Repository = (Resolve-Path "$PSScriptRoot\..").Path
$Recipe = Get-Content "$Repository\scripts\build-chromium-windows.sh" -Raw
if (-not $Tag) {
    if ($Recipe -notmatch 'CHROMIUM_TAG:-([\d.]+)\}') { throw "no Chromium tag in build-chromium-windows.sh" }
    $Tag = $Matches[1]
}
$Source = "$Root\src"
$Output = "out\Yor"

function Check([string]$What) {
    if ($LASTEXITCODE -ne 0) { throw "$What failed ($LASTEXITCODE)" }
}

# This PC's Visual Studio, no usage reports from Google's tools, and files as they are in the repository.
$env:DEPOT_TOOLS_WIN_TOOLCHAIN = "0"
$env:DEPOT_TOOLS_METRICS = "0"
$env:DEPOT_TOOLS_UPDATE = "0"
$env:GIT_CONFIG_COUNT = "3"
$env:GIT_CONFIG_KEY_0 = "core.autocrlf"
$env:GIT_CONFIG_VALUE_0 = "false"
$env:GIT_CONFIG_KEY_1 = "core.longpaths"
$env:GIT_CONFIG_VALUE_1 = "true"
$env:GIT_CONFIG_KEY_2 = "core.filemode"
$env:GIT_CONFIG_VALUE_2 = "false"
$env:PYTHONUTF8 = "1"
$env:Path = "$Root\depot_tools;$env:Path"

function Sync-Source {
    New-Item -ItemType Directory -Force $Root, $Source | Out-Null
    if (-not (Test-Path "$Root\depot_tools\gclient.bat")) {
        git clone --depth=1 https://chromium.googlesource.com/chromium/tools/depot_tools.git "$Root\depot_tools"
        Check "depot_tools"
    }
    Push-Location "$Root\depot_tools"
    cmd /c "bootstrap\win_tools.bat"
    Check "depot_tools' own tools"
    Pop-Location
    [IO.File]::WriteAllText("$Root\.gclient", @"
solutions = [{
  "name": "src",
  "url": "https://chromium.googlesource.com/chromium/src.git",
  "managed": False,
  "custom_deps": {},
  "custom_vars": {"checkout_pgo_profiles": True},
}]
target_os = ["win"]
"@)
    Set-Location $Source
    if (-not (Test-Path ".git")) {
        git init -q
        Check "git init"
        git remote add origin https://chromium.googlesource.com/chromium/src.git
        Check "git remote"
    }
    git fetch --depth=1 --no-tags origin "+refs/tags/${Tag}:refs/tags/$Tag"
    Check "the tag"
    git -c advice.detachedHead=false checkout -q -f $Tag
    Check "the checkout"
    $Commit = (git rev-parse HEAD).Trim()
    Set-Location $Root
    cmd /c "gclient sync --no-history -r src@$Commit"
    Check "gclient sync"
    Write-Output "synced $Tag at $Commit"
}

function New-Build {
    if ($Recipe -notmatch "(?s)args\.gn`" <<'EOF'\r?\n(.*?)\r?\nEOF") { throw "no args.gn in build-chromium-windows.sh" }
    New-Item -ItemType Directory -Force "$Source\$Output" | Out-Null
    [IO.File]::WriteAllText("$Source\$Output\args.gn", $Matches[1] + "`n")
    Set-Location $Source
    cmd /c "gn gen $Output"
    Check "gn gen"
}

function Add-Bridge {
    python "$Repository\engine\chromium\apply-desktop.py" $Source
    Check "apply-desktop.py"
}

function Invoke-Build {
    python "$Repository\engine\chromium\apply-desktop.py" $Source --check
    Check "the bridge is older than this repository's: run -Step bridge first; its check"
    Set-Location $Source
    # Four processors and the memory other programs hold stay theirs: a compile takes about 1.3 GB.
    [GC]::Collect()
    $State = [GC]::GetGCMemoryInfo()
    $Memory = [Math]::Floor(($State.TotalAvailableMemoryBytes - $State.MemoryLoadBytes) / 1.3GB)
    $Count = if ($Jobs -gt 0) { $Jobs } else { [Math]::Max(1, [Math]::Min($Memory, [Environment]::ProcessorCount - 4)) }
    (Get-Process -Id $PID).PriorityClass = "BelowNormal"
    cmd /c "autoninja -j $Count -C $Output chrome"
    Check "the build"
}

switch ($Step) {
    "sync" { Sync-Source }
    "gen" { New-Build }
    "bridge" { Add-Bridge }
    "build" { Invoke-Build }
}
