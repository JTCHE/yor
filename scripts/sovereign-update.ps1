# sovereign-update.ps1 [-Yor] [-Force] [-Root folder]: this PC's own updates, in place of a developer's releases.
#
# Chrome's stable version for Windows is asked of Google. When most people have it and this build is older, Chromium is taken at
# that tag, compiled here with the bridge, tried, and installed. When the bridge doesn't fit the new Chromium, nothing is
# installed and it says so. New commits of Yor are only counted: they are somebody else's code, so they come in with -Yor, once read
# (git log -p sovereign..yor/main). -Force builds and installs what is here. An open browser is never closed: the setup waits in
# build\windows for the next run.
param([switch]$Yor, [switch]$Force, [string]$Root = "C:\yor-engine")
$ErrorActionPreference = "Stop"
$Repository = (Resolve-Path "$PSScriptRoot\..").Path
$RecipeFile = "$Repository\scripts\build-chromium-windows.sh"
$Setup = "$Repository\build\windows\yor-setup-x64.exe"
$Waiting = "$Repository\build\windows\waiting"
$Installed = "$env:LOCALAPPDATA\Programs\Yor"
Set-Location $Repository

function Check([string]$What) {
    if ($LASTEXITCODE -ne 0) { throw "$What failed ($LASTEXITCODE)" }
}

function Invoke-Script([string]$Name, [string[]]$Arguments) {
    pwsh -NoProfile -File "$Repository\scripts\$Name" @Arguments
    Check $Name
}

function Install-Setup {
    $Process = Start-Process $Setup -ArgumentList "/S" -Wait -PassThru
    if ($Process.ExitCode -eq 3) {
        New-Item -ItemType File -Force $Waiting | Out-Null
        Write-Output "Yor is open: the new version is installed at the next run, or by $Setup"
        return
    }
    if ($Process.ExitCode -ne 0) { throw "the setup failed ($($Process.ExitCode))" }
    if (Test-Path $Waiting) { trash $Waiting }
    Write-Output "installed in $Installed"
}

function Get-StableVersion {
    $Feed = "https://versionhistory.googleapis.com/v1/chrome/platforms/win64/channels/stable/versions/all/releases?filter=endtime=none"
    $Releases = (Invoke-RestMethod $Feed).releases | Where-Object { $_.fraction -ge 0.5 }
    $Newest = $Releases | Sort-Object { [version]$_.version } | Select-Object -Last 1
    if (-not $Newest) { throw "Google names no stable version" }
    return [version]$Newest.version
}

if (git status --porcelain --untracked-files=no) { throw "the repository has changes that aren't committed" }
$Branch = (git branch --show-current).Trim()
if ($Branch -ne "sovereign") { throw "the repository is on $Branch, not sovereign" }

git fetch -q yor main
Check "git fetch"
$Behind = [int](git rev-list --count "sovereign..yor/main")
if ($Yor -and $Behind -gt 0) {
    git merge --no-edit yor/main
    Check "the merge (git merge --abort goes back)"
    $Force = $true
} elseif ($Behind -gt 0) {
    Write-Output "$Behind new commits of Yor to read: git log -p sovereign..yor/main, then -Yor"
}

$Recipe = [IO.File]::ReadAllText($RecipeFile)
if ($Recipe -notmatch 'CHROMIUM_TAG:-([\d.]+)\}') { throw "no Chromium tag in build-chromium-windows.sh" }
$Current = [version]$Matches[1]
$Stable = Get-StableVersion
$Tag = if ($Stable -gt $Current) { $Stable } else { $Current }
if ($Tag -eq $Current -and -not $Force) {
    Write-Output "Chromium $Current is the newest stable version"
    if (Test-Path $Waiting) { Install-Setup }
    return
}

Write-Output "building with Chromium $Tag (was $Current)"
(Get-Process -Id $PID).PriorityClass = "BelowNormal"
foreach ($Step in "sync", "bridge", "gen", "build") {
    Invoke-Script "build-engine-windows.ps1" "-Step", $Step, "-Root", $Root, "-Tag", "$Tag"
}
# build-desktop-windows.ps1 makes the interface only when there is none.
if (Test-Path "$Repository\desktop\ui\dist") { trash "$Repository\desktop\ui\dist" }
Invoke-Script "build-desktop-windows.ps1" "-To", "$Root\src\out\Yor"
Invoke-Script "package-windows.ps1" "-Root", $Root
if ($Tag -ne $Current) {
    [IO.File]::WriteAllText($RecipeFile, $Recipe.Replace("CHROMIUM_TAG:-$Current}", "CHROMIUM_TAG:-$Tag}"))
    git commit -q -m "Chromium $Tag" -- scripts/build-chromium-windows.sh
    Check "git commit"
}
Install-Setup
