# Windows portable build: package the actual Cygwin-compiled SDL2/OpenGL
# executable with the transitive Cygwin DLLs, bundled XWin display server,
# fonts/XKB resources and assets. Does not install Cygwin on the user's PC.
# Generates a portable ZIP and a single self-extracting launchable EXE.
param(
  [string]$Out = "dist\windows-portable"
)
$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest
$root = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$cyg = 'C:\cygwin64'
$bin = Join-Path $cyg 'bin'
$exe = Join-Path $root 'build\windows\StremioCinema.exe'
$win = Join-Path $bin 'XWin.exe'
$cygpath = Join-Path $bin 'cygpath.exe'
$objdump = Join-Path $bin 'objdump.exe'
$dst = Join-Path $root $Out
$payload = Join-Path $dst 'payload'
$payloadBin = Join-Path $payload 'bin'
if (!(Test-Path $exe)) { throw "Windows native binary not found: $exe" }
foreach ($f in @($win,$objdump,$cygpath)) { if (!(Test-Path $f)) { throw "Missing dependency: $f" } }
if (Test-Path $dst) { Remove-Item $dst -Recurse -Force }
New-Item $payloadBin -ItemType Directory -Force | Out-Null
Copy-Item $exe (Join-Path $payloadBin 'StremioCinema.exe')
Copy-Item $win (Join-Path $payloadBin 'XWin.exe')
Copy-Item $cygpath (Join-Path $payloadBin 'cygpath.exe')
Copy-Item (Join-Path $root 'assets') (Join-Path $payload 'assets') -Recurse

# The executable and X server load other native DLLs, recursively.
$queue = [Collections.Generic.Queue[string]]::new()
$queue.Enqueue($exe)
$queue.Enqueue($win)
$queue.Enqueue($cygpath)
# XWin loads GLX and input extensions dynamically rather than through its
# import table; bundle those modules and inspect their dependent DLLs too.
$xorgModules = Join-Path $cyg 'usr\lib\xorg\modules'
if (Test-Path $xorgModules) {
  $moduleDest = Join-Path $payload 'usr\lib\xorg\modules'
  New-Item (Split-Path $moduleDest -Parent) -ItemType Directory -Force | Out-Null
  Copy-Item $xorgModules $moduleDest -Recurse
  Get-ChildItem $xorgModules -Recurse -File -Filter '*.dll' | ForEach-Object {
    $queue.Enqueue($_.FullName)
  }
}
$visited = [Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
$included = [Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
while ($queue.Count -gt 0) {
  $current = $queue.Dequeue()
  if (!$visited.Add($current)) { continue }
  $imports = & $objdump -p $current 2>$null |
    Select-String 'DLL Name:\s*(\S+)' | ForEach-Object { $_.Matches[0].Groups[1].Value }
  foreach ($imp in $imports) {
    $candidate = Join-Path $bin $imp
    if (!(Test-Path $candidate)) { continue } # Windows system DLLs stay on Windows
    if ($included.Add($imp)) {
      Copy-Item $candidate (Join-Path $payloadBin $imp)
      $queue.Enqueue($candidate)
    }
  }
}
foreach ($dll in @('cygwin1.dll')) {
  if (!(Test-Path (Join-Path $payloadBin $dll))) {
    throw "Required runtime DLL was not collected: $dll"
  }
}

# GLEW runtime DLL names change with the Cygwin toolchain (e.g. 2.1,
# 2.3). The actual import closure, not a hardcoded legacy filename, wins.
if (!(Get-ChildItem $payloadBin -Filter 'cygGLEW-*.dll' -File -ErrorAction SilentlyContinue)) {
  throw "No GLEW runtime DLL was collected from the real compiled executable"
}
# XWin needs its XKB keyboard database and X.Org configuration.
$shared = Join-Path $cyg 'usr\share'
foreach ($relative in @('X11\xkb','X11\locale','fonts','fontconfig')) {
  $src = Join-Path $shared $relative
  if (Test-Path $src) {
    $dest = Join-Path (Join-Path $payload 'usr\share') $relative
    New-Item (Split-Path $dest -Parent) -ItemType Directory -Force | Out-Null
    Copy-Item $src $dest -Recurse
  }
}
foreach ($relative in @('fonts','X11')) {
  $src = Join-Path $cyg ('etc\' + $relative)
  if (Test-Path $src) {
    $dest = Join-Path (Join-Path $payload 'etc') $relative
    New-Item (Split-Path $dest -Parent) -ItemType Directory -Force | Out-Null
    Copy-Item $src $dest -Recurse
  }
}

@'
Portable preview: bundled Cygwin runtime and XWin server.
Cygwin and many bundled libraries are free/open-source software with their
own redistribution conditions. Source and licenses: https://cygwin.com/licensing.html
Cygwin source: https://cygwin.com/packages/
This open-source Cinema build's corresponding source is the GitHub commit
recorded in the GitHub Actions run that produced this artifact.
'@ | Set-Content -Encoding utf8 (Join-Path $payload 'THIRD-PARTY-NOTICES.txt')
$bootstrap = Join-Path $root 'tools\windows-portable-bootstrap.ps1'
Copy-Item $bootstrap (Join-Path $dst 'windows-portable-bootstrap.ps1')
$startCmd = Join-Path $dst 'StartCinema.cmd'
@'
@echo off
setlocal
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0windows-portable-bootstrap.ps1" -Payload "%~dp0payload.zip"
if errorlevel 1 (
  echo Stremio Cinema could not start. Copy the error above.
  pause
)
'@ | Set-Content -Encoding ascii $startCmd

$payloadZip = Join-Path $dst 'payload.zip'
Compress-Archive -Path (Join-Path $payload '*') -DestinationPath $payloadZip -CompressionLevel Optimal -Force
$portableZip = Join-Path $root 'dist\StremioCinema-Windows-Portable-720p.zip'
if (Test-Path $portableZip) { Remove-Item $portableZip -Force }
Compress-Archive -Path @($payloadZip,$startCmd,(Join-Path $dst 'windows-portable-bootstrap.ps1')) -DestinationPath $portableZip -CompressionLevel Optimal

# Windows 11 already ships .NET Framework. Embed the entire native payload
# as a resource in one small Windows EXE host (not IExpress or a CMD file).
# On launch only the embedded native dependencies are unpacked to LocalAppData.
$sfx = Join-Path $root 'dist\StremioCinema-Windows-Portable-720p.exe'
$source = Join-Path $root 'tools\WindowsPortableLauncher.cs'
$csc = Join-Path $env:SystemRoot 'Microsoft.NET\Framework64\v4.0.30319\csc.exe'
if (!(Test-Path $csc)) { throw "Windows .NET Framework compiler not available: $csc" }
& $csc /nologo /target:winexe /platform:x64 /optimize+ "/out:$sfx" "/resource:$payloadZip,Payload.zip" /r:System.IO.Compression.dll /r:System.IO.Compression.FileSystem.dll /r:System.Windows.Forms.dll $source
if ($LASTEXITCODE -ne 0) { throw "Single EXE launcher compiler failed: $LASTEXITCODE" }
if (!(Test-Path $sfx) -or (Get-Item $sfx).Length -lt 1000000) {
  throw "Single portable EXE could not be generated"
}
Write-Host "Single-file portable launcher: $sfx"
Write-Host "Portable ZIP: $portableZip"
Write-Host "Bundled runtime DLL count: $($included.Count)"
