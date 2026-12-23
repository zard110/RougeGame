[CmdletBinding()]
param(
    [string]$Godot = $env:GODOT4,
    [string]$Python,
    [string]$Launcher,
    [string]$Workspace,
    [ValidateRange(0, 65535)][int]$Port = 0,
    [switch]$NoBrowser
)
$ErrorActionPreference = 'Stop'
$Repository = Split-Path -Parent $PSScriptRoot
$Project = Join-Path $Repository 'game'
if (-not $Workspace) { $Workspace = Join-Path $Repository 'work/studio' }
if (-not $Launcher) { $Launcher = Join-Path $Repository 'work/deps/ember-forge-codex/plugins/ember-forge/studio/launch.py' }
if (-not (Test-Path -LiteralPath $Launcher -PathType Leaf)) {
    throw 'Ember Forge 1.1.0 missing. Use -Launcher to select its studio/launch.py.'
}
$Launcher = (Resolve-Path -LiteralPath $Launcher).Path
$Workspace = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($Workspace)
if (-not $Godot) {
    $candidates = @(
        (Join-Path $Repository '../../Gogot/Godot_v4.8-stable_win64_console.exe'),
        'Godot_v4.8-stable_win64_console.exe', 'godot4', 'godot'
    )
    foreach ($candidate in $candidates) {
        $tool = Get-Command $candidate -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
        if ($tool) { $Godot = $tool.Source; break }
    }
}
if (-not $Godot) { throw 'Godot not found. Supply -Godot with the Godot 4.8 executable.' }
$Godot = (Get-Command $Godot -CommandType Application | Select-Object -First 1).Source
if (-not $Python) {
    foreach ($candidate in @('py','python3','python')) {
        $tool = Get-Command $candidate -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
        if ($tool) { $Python = $tool.Source; break }
    }
}
if (-not $Python) { throw 'Python 3.10+ not found. Supply -Python with a local interpreter.' }
$pythonArgs = @()
if ([IO.Path]::GetFileNameWithoutExtension($Python) -eq 'py') { $pythonArgs += '-3' }
& $Python @pythonArgs -B -c 'import sys; sys.exit(0 if sys.version_info >= (3, 10) else 1)'
if ($LASTEXITCODE -ne 0) { throw 'Ember Forge requires Python 3.10 or later.' }
$pythonArgs += @('-B', $Launcher, '--project', $Project, '--workspace', $Workspace, '--godot', $Godot, '--port', $Port)
if ($NoBrowser) { $pythonArgs += '--no-browser' }
& $Python @pythonArgs
if ($LASTEXITCODE -ne 0) { throw "Ember Forge exited with code $LASTEXITCODE" }
