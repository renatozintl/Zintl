param(
    [ValidateSet('Win64', 'Win32')]
    [string]$Platform = 'Win64',
    [ValidateSet('Release', 'Debug')]
    [string]$Config = 'Release'
)

$ErrorActionPreference = 'Stop'
$Root = Split-Path -Parent $MyInvocation.MyCommand.Path
$Bds = 'C:\Program Files (x86)\Embarcadero\Studio\22.0'
$BinDir = Join-Path $Root 'bin'
$DcuDir = Join-Path $Root "dcu\$Platform\$Config"
New-Item -ItemType Directory -Force -Path $BinDir, $DcuDir | Out-Null

# 1. Compile resources (rc -> res)
$RcTool = Join-Path $Bds 'bin\cgrc.exe'
if (-not (Test-Path $RcTool)) { $RcTool = Join-Path $Bds 'bin\brcc32.exe' }
$RcFile = Join-Path $Root 'assets\ZTail.rc'
$ResFile = Join-Path $Root 'assets\ZTail.res'
Write-Host "Compilando recursos com $RcTool..." -ForegroundColor Cyan
Push-Location (Join-Path $Root 'assets')
try {
    & $RcTool -fo"$ResFile" "$RcFile"
    if ($LASTEXITCODE -ne 0) { throw "Falha ao compilar recursos (exit $LASTEXITCODE)" }
} finally {
    Pop-Location
}

# 2. Compile Delphi project into single standalone exe
if ($Platform -eq 'Win64') {
    $Dcc = Join-Path $Bds 'bin\dcc64.exe'
    $LibSub = 'win64'
} else {
    $Dcc = Join-Path $Bds 'bin\dcc32.exe'
    $LibSub = 'win32'
}

$LibPath = Join-Path $Bds "lib\$LibSub\release"
$DprFile = Join-Path $Root 'ZTail.dpr'

$ArgsList = @(
    '-B',
    '-Q',
    "-U$LibPath;$(Join-Path $Root 'src')",
    "-I$LibPath;$(Join-Path $Root 'src')",
    "-R$LibPath;$(Join-Path $Root 'assets')",
    "-N0$DcuDir",
    "-E$BinDir",
    '-NSWinapi;System.Win;Data.Win;Datasnap.Win;Web.Win;Soap.Win;Xml.Win;System;Xml;Data;Datasnap;Web;Soap;Vcl;Vcl.Imaging;Vcl.Touch;Vcl.Samples;Vcl.Shell',
    '--no-config'
)

if ($Config -eq 'Release') {
    $ArgsList += @('-$D-', '-$L-', '-$Y-', '-$O+', '-$R-', '-$Q-', '-DRELEASE')
} else {
    $ArgsList += @('-$D+', '-$L+', '-$Y+', '-$O-', '-DDEBUG')
}

$ArgsList += $DprFile

Write-Host "Compilando ZTail ($Platform $Config)..." -ForegroundColor Cyan
& $Dcc @ArgsList
if ($LASTEXITCODE -ne 0) { throw "Falha na compilacao Delphi (exit $LASTEXITCODE)" }

$ExePath = Join-Path $BinDir 'ZTail.exe'
$SizeMB = [Math]::Round((Get-Item $ExePath).Length / 1MB, 2)
Write-Host "Build concluido com sucesso: $ExePath ($SizeMB MB)" -ForegroundColor Green

# Notify Windows Explorer shell so icon cache refreshes immediately
try {
    Add-Type -TypeDefinition @"
using System;
using System.Runtime.InteropServices;
public static class ShellIconRefresh {
    [DllImport("shell32.dll")]
    public static extern void SHChangeNotify(int wEventId, uint uFlags, IntPtr dwItem1, IntPtr dwItem2);
}
"@ -ErrorAction SilentlyContinue
    [ShellIconRefresh]::SHChangeNotify(0x08000000, 0x0000, [IntPtr]::Zero, [IntPtr]::Zero)
    if (Test-Path "$env:SystemRoot\System32\ie4uinit.exe") {
        Start-Process "$env:SystemRoot\System32\ie4uinit.exe" -ArgumentList '-show' -WindowStyle Hidden -ErrorAction SilentlyContinue
    }
} catch {}
