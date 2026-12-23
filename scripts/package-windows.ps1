# package-windows.ps1 [-Root folder] [-To folder]: the installer of what build-engine-windows.ps1 and build-desktop-windows.ps1
# made in out\Yor: <To>\yor-setup-x64.exe. The Windows side of package-windows.sh, with Docker in place of podman. The files are
# the ones build-chromium-windows.sh zip takes. No version is written, so the browser never looks for an update to install.
param([string]$Root = "C:\yor-engine", [string]$To = "$PSScriptRoot\..\build\windows")
$ErrorActionPreference = "Stop"
$Repository = (Resolve-Path "$PSScriptRoot\..").Path
$Output = "$Root\src\out\Yor"
$env:PYTHONUTF8 = "1"

function Check([string]$What) {
    if ($LASTEXITCODE -ne 0) { throw "$What failed ($LASTEXITCODE)" }
}

if (-not (Test-Path "$Output\yor\YorShell.dll")) { throw "no yor folder in ${Output}: run build-desktop-windows.ps1 -To $Output first" }
New-Item -ItemType Directory -Force $To | Out-Null
$To = (Resolve-Path $To).Path
$Work = Join-Path ([IO.Path]::GetTempPath()) "yor-package-$PID"
New-Item -ItemType Directory $Work, "$Work\installer" | Out-Null

$Recipe = Get-Content "$Repository\scripts\build-chromium-windows.sh" -Raw
if ($Recipe -notmatch "(?s)package\(\) \{.*?<<'EOF'\r?\n(.*?)\r?\nEOF") { throw "no list of files in build-chromium-windows.sh" }
[IO.File]::WriteAllText("$Work\collect.py", $Matches[1])
python -I "$Work\collect.py" $Output "$Work\yor.zip"
Check "the browser's files"
Expand-Archive "$Work\yor.zip" "$Work\unpacked"
$Browser = "$Work\unpacked\Yor"

$Version = (Get-Content "$Repository\scripts\stable-version" -Raw).Trim() -replace '-.*', ''
if ($Version -notmatch '^\d+\.\d+\.\d+$') { throw "the version must be three numbers: $Version" }
python -I "$Repository\desktop\windows\registration.py" nsis "$Work\installer\registration.nsh"
Check "registration.py"
python -I "$Repository\engine\chromium\windows_icon.py" "$Work\installer\yor.ico" "$Work\installer\side.bmp"
Check "windows_icon.py"
[IO.File]::WriteAllText("$Work\installer\mark", "$Version`n")
[IO.File]::WriteAllText("$Work\installer\version", "`n")

$Image = "yor-nsis:3.11"
docker image inspect $Image 2>&1 | Out-Null
if ($LASTEXITCODE -ne 0) {
    $Recipe = "FROM debian:trixie-slim`nRUN apt-get update && apt-get install -y --no-install-recommends nsis`n"
    $Recipe | docker build -t $Image -
    Check "the image with NSIS"
}
$Size = [int]((Get-ChildItem $Browser -Recurse -File | Measure-Object Length -Sum).Sum / 1KB)
docker run --rm --init --network none -v "${Repository}:/repo:ro" -v "${Browser}:/yor:ro" -v "$Work\installer:/work:ro" -v "${To}:/out" $Image `
    makensis -V2 -WX -DREPO=/repo -DYOR=/yor -DWORK=/work "-DOUT=/out/yor-setup-x64.exe" "-DVERSION=$Version" "-DFULL=$Version" "-DSIZE=$Size" /repo/desktop/windows/yor.nsi
Check "makensis"
trash $Work
Get-FileHash "$To\yor-setup-x64.exe" -Algorithm SHA256 | Format-List
