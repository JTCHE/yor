# build-desktop-windows.ps1 [-To folder] [-Config release|debug]: Yor's `yor` folder for Windows, run on Windows
# (docs/windows-engine.md): the shell (YorShell.dll) with the Swift libraries it needs, the interface and the block lists.
# -To is the unpacked browser's folder, the one with yor.exe; default: build\windows. Without its `yor` folder the
# browser is plain Chromium. Needs Swift 6.4.4, Visual Studio with the Windows SDK, and Node for the interface.
param([string]$To = "$PSScriptRoot\..\build\windows", [string]$Config = "release")
$ErrorActionPreference = "Stop"
$Repo = (Resolve-Path "$PSScriptRoot\..").Path
Set-Location $Repo
function Check([string]$What) { if ($LASTEXITCODE -ne 0) { throw "$What failed ($LASTEXITCODE)" } }

# scripts/fetch-sqlite.sh is the one place the version is written.
$Fetch = Get-Content "$Repo\scripts\fetch-sqlite.sh" -Raw
if ($Fetch -notmatch 'VERSION=(\d+) YEAR=(\d+) SHA256="([0-9a-f]+)"') { throw "no SQLite version in fetch-sqlite.sh" }
$Version = $Matches[1]; $Year = $Matches[2]; $Sum = $Matches[3]; $Sqlite = "$Repo\vendor\sqlite"
if (-not (Test-Path "$Sqlite\VERSION") -or (Get-Content "$Sqlite\VERSION" -Raw).Trim() -ne $Version) {
    $Temp = Join-Path ([IO.Path]::GetTempPath()) "cra-sqlite-$Version"
    New-Item -ItemType Directory -Force $Temp, "$Sqlite\include" | Out-Null
    Invoke-WebRequest "https://sqlite.org/$Year/sqlite-amalgamation-$Version.zip" -OutFile "$Temp\sqlite.zip" -UseBasicParsing
    if ((Get-FileHash "$Temp\sqlite.zip" -Algorithm SHA256).Hash -ne $Sum) { throw "SQLite's archive isn't the pinned one" }
    Expand-Archive "$Temp\sqlite.zip" $Temp -Force
    Copy-Item "$Temp\sqlite-amalgamation-$Version\sqlite3.c" $Sqlite
    Copy-Item "$Temp\sqlite-amalgamation-$Version\sqlite3.h" "$Sqlite\include"
    [IO.File]::WriteAllText("$Sqlite\include\module.modulemap", "module SQLite3 {`n  header `"sqlite3.h`"`n  export *`n}`n")
    [IO.File]::WriteAllText("$Sqlite\VERSION", "$Version`n")
}

# And scripts/fetch-quickjs.sh this one's.
$Fetch = Get-Content "$Repo\scripts\fetch-quickjs.sh" -Raw
if ($Fetch -notmatch 'VERSION=([\d.]+) SHA256="([0-9a-f]+)"') { throw "no QuickJS version in fetch-quickjs.sh" }
$Version = $Matches[1]; $Sum = $Matches[2]; $QuickJS = "$Repo\vendor\quickjs"
if (-not (Test-Path "$QuickJS\VERSION") -or (Get-Content "$QuickJS\VERSION" -Raw).Trim() -ne $Version) {
    $Temp = Join-Path ([IO.Path]::GetTempPath()) "cra-quickjs-$Version"
    New-Item -ItemType Directory -Force $Temp, "$QuickJS\include" | Out-Null
    Invoke-WebRequest "https://github.com/quickjs-ng/quickjs/releases/download/v$Version/quickjs-amalgam.zip" -OutFile "$Temp\quickjs.zip" -UseBasicParsing
    if ((Get-FileHash "$Temp\quickjs.zip" -Algorithm SHA256).Hash -ne $Sum) { throw "QuickJS's archive isn't the pinned one" }
    Expand-Archive "$Temp\quickjs.zip" $Temp -Force
    Copy-Item "$Temp\quickjs-amalgam.c" $QuickJS
    Copy-Item "$Temp\quickjs.h" "$QuickJS\include"
    [IO.File]::WriteAllText("$QuickJS\include\module.modulemap", "module QuickJS {`n  header `"quickjs.h`"`n  export *`n}`n")
    [IO.File]::WriteAllText("$QuickJS\VERSION", "$Version`n")
}

$Flags = @("-c", $Config, "--scratch-path", ".build\desktop", "-Xswiftc", "-DCRA_DESKTOP", "--product", "YorShell")
swift build @Flags; Check "swift build"
$Bin = (swift build @Flags --show-bin-path | Select-Object -Last 1).Trim(); Check "swift build --show-bin-path"
$Dll = "$Bin\YorShell.dll"

# Every entry point of the C API, or the browser says the library is from another version.
$VsWhere = "${env:ProgramFiles(x86)}\Microsoft Visual Studio\Installer\vswhere.exe"
$DumpBin = & $VsWhere -latest -prerelease -products * -find "VC\Tools\MSVC\**\bin\Hostx64\x64\dumpbin.exe" | Select-Object -Last 1
if (-not $DumpBin) { throw "no dumpbin.exe: install Visual Studio's C++ tools" }
$Exports = & $DumpBin /nologo /exports $Dll | Out-String
$Names = [regex]::Matches((Get-Content "$Repo\desktop\include\cra_shell.h" -Raw), 'cra_shell_[a-z_]+(?=\()') | ForEach-Object Value | Sort-Object -Unique
foreach ($Name in $Names) { if ($Exports -notmatch "(?m)\s$Name(\s|$)") { throw "YorShell.dll has no $Name" } }

if (-not (Test-Path "$Repo\desktop\ui\dist\index.html")) {
    Push-Location "$Repo\desktop\ui"
    try { npm ci; Check "npm ci"; npm run build; Check "npm run build" } finally { Pop-Location }
}

New-Item -ItemType Directory -Force $To | Out-Null
$Yor = "$((Resolve-Path $To).Path)\yor"
foreach ($Old in "ui", "blocklist", "live-folder-plugins", "l10n") { if (Test-Path "$Yor\$Old") { Remove-Item -Recurse -Force "$Yor\$Old" } }
New-Item -ItemType Directory -Force $Yor, "$Yor\blocklist\chromium" | Out-Null

# What it loads of Swift's runtime, and what those load: never a Swift the person has or hasn't.
$Runtime = @($env:Path -split ';' | Where-Object { $_ -and (Test-Path (Join-Path $_ "swiftCore.dll")) })[0]
if (-not $Runtime) { throw "swiftCore.dll is in no folder of PATH" }
$Queue = [Collections.Generic.Queue[string]]::new(); $Queue.Enqueue($Dll); $Seen = @{}
while ($Queue.Count) {
    $File = $Queue.Dequeue(); $Leaf = Split-Path $File -Leaf
    if ($Seen[$Leaf]) { continue }
    $Seen[$Leaf] = $true
    Copy-Item $File $Yor -Force
    & $DumpBin /nologo /dependents $File | Where-Object { $_ -match '^\s+(\S+\.dll)\s*$' } | ForEach-Object {
        $Next = $_.Trim()
        foreach ($Folder in $Bin, $Runtime) { if (Test-Path "$Folder\$Next") { $Queue.Enqueue("$Folder\$Next"); break } }
    }
}

# The program agents start (docs/mcp.md), with the C runtime inside it: Swift's own clang makes it.
clang -O2 -fuse-ld=lld -fms-runtime-lib=static "$Repo\desktop\mcp\yor_mcp.c" -o "$Yor\yor-mcp.exe"; Check "clang yor-mcp"

Copy-Item -Recurse "$Repo\desktop\ui\dist" "$Yor\ui"
# The translator: scripts/fetch-bergamot.sh has its files, their sums and where they are.
foreach ($File in [regex]::Matches((Get-Content "$Repo\scripts\fetch-bergamot.sh" -Raw), '(?m)^(\S+) ([0-9a-f]{64}) (https://\S+)')) {
    $At = "$Yor\ui\translator\$($File.Groups[1].Value)"
    Invoke-WebRequest $File.Groups[3].Value -OutFile $At -UseBasicParsing
    if ((Get-FileHash $At -Algorithm SHA256).Hash -ne $File.Groups[2].Value) { throw "$At isn't the pinned one" }
}
Copy-Item "$Repo\resources\translation\models.json" "$Yor\ui\translator"
foreach ($Name in "adaway.txt", "anudeep.txt", "NOTICE.txt", "page-recovery.js", "procedural.js", "scriptlet-host-gate.js", "scriptlets.js") {
    Copy-Item "$Repo\resources\blocklist\$Name" "$Yor\blocklist"
}
Copy-Item "$Repo\resources\blocklist\chromium\adshield.js" "$Yor\blocklist\chromium"
New-Item -ItemType Directory -Force "$Yor\live-folder-plugins" | Out-Null
foreach ($Name in "azure-devops", "documents", "github", "gitlab", "jira", "rss") { Copy-Item -Recurse "$Repo\resources\live-folder-plugins\$Name" "$Yor\live-folder-plugins" }
Copy-Item -Recurse "$Repo\resources\l10n" "$Yor\l10n"
Get-ChildItem $Yor | Format-Table Name, Length
Write-Host "Yor's folder is $Yor"
