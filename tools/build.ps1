[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)][string] $Godot,
    [string] $Destination = (Join-Path $PSScriptRoot "../dist/windows-$(Get-Date -Format yyyyMMdd-HHmmss)")
)
$ErrorActionPreference = 'Stop'
$Godot = (Resolve-Path -LiteralPath $Godot).Path
$GameRoot = (Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '../game')).Path
$Destination = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($Destination)
if ($Destination.StartsWith($GameRoot + '\', [StringComparison]::OrdinalIgnoreCase)) {
    throw 'Export outside the Godot project.'
}
if (Test-Path -LiteralPath $Destination) {
    if (Get-ChildItem -LiteralPath $Destination -Force) { throw 'Use an empty destination.' }
} else { New-Item -ItemType Directory -Path $Destination | Out-Null }
function Invoke-GodotBuildStep([string[]]$Arguments) {
    $lines = & $Godot --headless --path $GameRoot @Arguments 2>&1
    $status = $LASTEXITCODE
    $lines | ForEach-Object { Write-Host $_ }
    if ($status -ne 0 -or ($lines -match 'ERROR:|SCRIPT ERROR|FAILED')) {
        throw "Godot build step failed ($status)"
    }
}
Invoke-GodotBuildStep -Arguments @('--import')
$Exe = Join-Path $Destination 'FufengXing.exe'
Invoke-GodotBuildStep -Arguments @('--export-release','Windows Desktop',$Exe)
$Licenses = Join-Path $Destination 'licenses'
New-Item -ItemType Directory -Path $Licenses | Out-Null
$Notice = Join-Path $Licenses 'Godot.txt'
Invoke-GodotBuildStep -Arguments @('--script','res://tests/licenses.gd','--',$Notice)
Copy-Item -LiteralPath (Join-Path $GameRoot 'fonts/OFL.txt') -Destination (Join-Path $Licenses 'NotoSansSC-OFL.txt')
Copy-Item -LiteralPath (Join-Path $GameRoot 'fonts/MaShanZheng-OFL.txt') -Destination $Licenses
Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'play.txt') -Destination (Join-Path $Destination 'README.txt')
foreach ($file in @($Exe,(Join-Path $Destination 'FufengXing.pck'),$Notice)) {
    if ((Get-Item -LiteralPath $file).Length -eq 0) { throw "Empty $file" }
}
Write-Host "BUILD_OK $Destination"
