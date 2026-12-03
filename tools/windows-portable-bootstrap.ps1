# Windows self-extracting native preview bootstrap.
param([Parameter(Mandatory=$true)][string]$Payload)
$ErrorActionPreference = 'Stop'
if (!(Test-Path -LiteralPath $Payload)) { throw "Payload archive missing: $Payload" }
$folder = Join-Path $env:LOCALAPPDATA 'StremioCinemaPortable'
$app = Join-Path $folder 'app'
$bin = Join-Path $app 'bin'
$exe = Join-Path $bin 'StremioCinema.exe'
$server = Join-Path $bin 'XWin.exe'
$cygpath = Join-Path $bin 'cygpath.exe'
New-Item -ItemType Directory -Force $folder | Out-Null
$payloadHash = (Get-FileHash -LiteralPath $Payload -Algorithm SHA256).Hash
$versionFile = Join-Path $folder 'payload.hash'
$installedHash = if (Test-Path $versionFile) { (Get-Content $versionFile -Raw).Trim() } else { '' }

if ($installedHash -ne $payloadHash -or !(Test-Path $exe) -or !(Test-Path $server)) {
  Write-Host '[Cinema] Preparing portable runtime (first launch/update)...'
  $staging = Join-Path $folder 'app.new'
  if (Test-Path $staging) { Remove-Item $staging -Force -Recurse }
  New-Item -ItemType Directory -Force $staging | Out-Null
  Expand-Archive -LiteralPath $Payload -DestinationPath $staging -Force
  foreach ($required in @('bin\StremioCinema.exe', 'bin\XWin.exe', 'bin\cygwin1.dll',
                           'bin\cygpath.exe', 'assets\cacert.pem')) {
    if (!(Test-Path (Join-Path $staging $required))) { throw "Missing runtime file: $required" }
  }
  if (!(Get-ChildItem (Join-Path $staging 'bin') -Filter 'cygGLEW-*.dll' -File -ErrorAction SilentlyContinue)) {
    throw 'GLEW native runtime missing from packaged Windows dependencies'
  }
  if (Test-Path $app) { Remove-Item $app -Force -Recurse }
  Move-Item $staging $app
  $payloadHash | Set-Content -Path $versionFile -Encoding ascii
}
$bin = Join-Path $app 'bin'
$exe = Join-Path $bin 'StremioCinema.exe'
$server = Join-Path $bin 'XWin.exe'
$cygpath = Join-Path $bin 'cygpath.exe'
$data = Join-Path $folder 'data'
New-Item -ItemType Directory -Force $data | Out-Null
# Cygwin derives its POSIX root from the bundled runtime's bin directory.
# XWin needs these writable mount points, without any system installation.
foreach ($p in @('tmp','var\log','home')) {
  New-Item -ItemType Directory -Force (Join-Path $app $p) | Out-Null
}
$env:PATH = "$bin;$env:PATH"
$env:HOME = (& $cygpath -u $data).Trim()
$env:DISPLAY = ':17'
$env:SB_WINDOW = '1280x720'
$env:SB_RES = '720'
$env:SB_SHOW = '1'
$env:SB_REAL_VIDEO = '0'
$env:SB_ASSETS = 'assets'
$env:SDL_VIDEODRIVER = 'x11'
$env:XKB_CONFIG_ROOT = (& $cygpath -u (Join-Path $app 'usr\share\X11\xkb')).Trim()
$env:FONTCONFIG_PATH = (& $cygpath -u (Join-Path $app 'etc\fonts')).Trim()

$startedServer = $null
try {
  Write-Host '[Cinema] Starting bundled display server...'
  $startedServer = Start-Process -FilePath $server -WorkingDirectory $app -ArgumentList @(':17','-multiwindow','-clipboard','-nolisten','tcp') -PassThru
  Start-Sleep -Seconds 3
  if ($startedServer.HasExited) { throw "Bundled X server exited: $($startedServer.ExitCode)" }
  Write-Host '[Cinema] Starting native 720p preview...'
  Push-Location $app
  try {
    & $exe
    $code = $LASTEXITCODE
    if ($code -ne 0) { throw "StremioCinema.exe exited with code $code" }
  } finally { Pop-Location }
} finally {
  if ($startedServer -and !$startedServer.HasExited) {
    Stop-Process -Id $startedServer.Id -Force -ErrorAction SilentlyContinue
  }
}
