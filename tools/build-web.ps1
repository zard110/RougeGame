[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)][string] $Godot,
    [string] $Destination = (Join-Path $PSScriptRoot "../work/webbuild/export-$(Get-Date -Format yyyyMMdd-HHmmss)"),
    [string] $FontToolsPath,
    [switch] $SiteOnly
)
$ErrorActionPreference = 'Stop'
$Godot = (Resolve-Path -LiteralPath $Godot).Path
$GameRoot = (Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '../game')).Path
$Work = [IO.Directory]::CreateDirectory((Join-Path $PSScriptRoot '../work/webbuild')).FullName
$Server = Join-Path $PSScriptRoot 'web-server'
$Destination = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($Destination)
if ($Destination -eq $GameRoot -or $Destination.StartsWith($GameRoot + '\', [StringComparison]::OrdinalIgnoreCase)) {
    throw 'Export outside the Godot project.'
}
if ((Test-Path -LiteralPath $Destination) -and (Get-ChildItem -LiteralPath $Destination -Force)) {
    throw 'Use an empty destination.'
}
if ((& $Godot --version | Out-String) -notmatch '^4\.8\.stable\.official\.') {
    throw 'Use Godot 4.8 stable Standard.'
}

function Confirm-Hash([string]$File, [string]$Expected) {
    if ((Get-FileHash -LiteralPath $File -Algorithm SHA256).Hash -ne $Expected) {
        throw "Unexpected 4.8 stable file: $File"
    }
}

# The release template stays in the project cache, never in the user's Godot settings.
function Initialize-WebTemplate {
    $Name = 'web_nothreads_release.zip'
    $Zip = Join-Path $Work $Name
    $Expected = 'db4f4b1b66353f7e33e0f190dc2e608e50970a1995e8ad9628e8d2852e57105a'
    if (-not (Test-Path -LiteralPath $Zip)) {
        $Installed = Join-Path $env:APPDATA "Godot/export_templates/4.8.stable/$Name"
        if (Test-Path -LiteralPath $Installed) {
            Confirm-Hash $Installed $Expected
            Copy-Item -LiteralPath $Installed -Destination $Zip
        } else {
            # Central directory of the official Standard TPZ: 93-byte ZIP local
            # header (30 + 35 + 28), then 9,688,851 bytes of raw DEFLATE.
            $Url = 'https://godot-releases.nbg1.your-objectstorage.com/4.8-stable/Godot_v4.8-stable_export_templates.tpz'
            $Range = Join-Path $Work "template-$PID.range"
            & curl.exe --fail --silent --show-error --retry 2 --range 1123487494-1133176437 --max-filesize 9688944 --output $Range $Url
            if ($LASTEXITCODE) { throw "Download failed. Place the official $Name in $Work." }
            Confirm-Hash $Range 'b04da20d8173b4ceceed7bd3b67dc09410d8ff967a49073af3f73baca8909a3f'
            $InputFile = [IO.File]::OpenRead($Range)
            try {
                $InputFile.Position = 93
                $Inflater = [IO.Compression.DeflateStream]::new($InputFile, [IO.Compression.CompressionMode]::Decompress)
                $OutputFile = [IO.File]::Create($Zip)
                try { $Inflater.CopyTo($OutputFile) } finally { $OutputFile.Dispose(); $Inflater.Dispose() }
            } finally { $InputFile.Dispose() }
            Remove-Item -LiteralPath $Range
        }
    }
    Confirm-Hash $Zip $Expected
}

function Invoke-GodotBuildStep([string[]]$Arguments) {
    $lines = & $Godot --headless --path $GameRoot @Arguments 2>&1
    $status = $LASTEXITCODE
    if ($status -ne 0 -or ($lines -match 'ERROR:|SCRIPT ERROR|FAILED')) {
        $lines | ForEach-Object { Write-Host $_ }
        throw "Godot build step failed ($status)"
    }
    $lines | Select-String 'WARNING:' | ForEach-Object { Write-Warning $_ }
    $lines | Select-String 'STAGE_OK' | ForEach-Object { Write-Host $_ }
}

function Save-Part([string]$Prefix, [int]$Offset, [byte[]]$Buffer, [int]$Count) {
    $Alg = [Security.Cryptography.SHA256]::Create()
    try { $Hash = [BitConverter]::ToString($Alg.ComputeHash($Buffer, 0, $Count)).Replace('-', '').ToLowerInvariant() }
    finally { $Alg.Dispose() }
    $Name = "$Prefix-$($Hash.Substring(0,16)).bin"
    $Out = [IO.File]::Create((Join-Path $Site $Name))
    try { $Out.Write($Buffer, 0, $Count) } finally { $Out.Dispose() }
    return [ordered]@{name=$Name; offset=$Offset; size=$Count; sha256=$Hash}
}

function Write-WebBundles {
    $WasmPath = Join-Path $Site 'index.wasm'
    $PackPath = Join-Path $Site 'index.pck'
    $JsPath = Join-Path $Site 'index.js'
    # These hooks are specific to the unmodified, single-threaded 4.8 loader.
    Confirm-Hash $JsPath 'c430d0e8fbfdbb756b1809ef7b5bb5a3131325ed100bd23c8ff9f353129bbd16'
    $Wasm = [IO.File]::OpenRead($WasmPath)
    $Compressed = [IO.MemoryStream]::new()
    $Gzip = [IO.Compression.GZipStream]::new($Compressed, [IO.Compression.CompressionLevel]::Optimal, $true)
    try { $Wasm.CopyTo($Gzip) } finally { $Gzip.Dispose(); $Wasm.Dispose() }
    $Engine = Save-Part 'engine' 0 $Compressed.GetBuffer() $Compressed.Length
    $Compressed.Dispose()
    $Pack = [IO.File]::OpenRead($PackPath)
    $Buffer = [byte[]]::new(10MB)
    $Parts = @()
    try {
        while ($Pack.Position -lt $Pack.Length) {
            $Offset = $Pack.Position
            $Count = $Pack.Read($Buffer, 0, $Buffer.Length)
            $Parts += Save-Part 'game' $Offset $Buffer $Count
        }
    } finally { $Pack.Dispose() }
    $Manifest = [ordered]@{'index.wasm'=@($Engine); 'index.pck'=$Parts} | ConvertTo-Json -Depth 4 -Compress
    $Loader = [IO.File]::ReadAllText((Join-Path $Server 'parts.js')).Replace('__BUNDLES__', $Manifest)
    $Js = [IO.File]::ReadAllText($JsPath)
    $Marker = 'this.loadPromise = function (file, fileSize, raw = false) {'
    $Js = $Js.Replace($Marker, $Loader + "`n" + $Marker + "`nif (bundles[file]) return loadBundle(file, fileSize, raw);")
    # Godot 4.8's legacy doInit drops promise rejections and tees the response.
    # Forward failures to the shell and stream the decompressed WASM just once.
    $Start = $Js.IndexOf('function doInit(promise) {')
    $End = $Js.IndexOf('preloader.setProgressFunc(this.config.onProgress);', $Start)
    $Init = @"
async function doInit(promise) {
    const config = me.config.getModuleConfig(loadPath, await promise);
    const module = await Godot(config);
    await module.initFS(me.config.persistentPaths);
    me.rtenv = module;
    if (me.config.unloadAfterInit) Engine.unload();
}
"@
    if (!$Js.Contains('return loadBundle(file') -or $End -le $Start) { throw 'Unexpected loader format.' }
    $Js = $Js.Remove($Start, $End - $Start).Insert($Start, $Init + "`n")
    [IO.File]::WriteAllText($JsPath, $Js)
    Remove-Item -LiteralPath $PackPath, $WasmPath
}

function Initialize-WebFonts {
    $Tool = Join-Path $Server 'fonts.py'
    $Previous = $env:PYTHONPATH
    try {
        if ($FontToolsPath) { $env:PYTHONPATH = (Resolve-Path -LiteralPath $FontToolsPath).Path }
        if ((Get-Command py.exe -ErrorAction SilentlyContinue) -and (Test-Path -LiteralPath $Tool)) {
            & py.exe -3 -B -c "import importlib.util, sys; sys.exit(0 if importlib.util.find_spec('fontTools') else 1)"
            if (!$LASTEXITCODE) {
                & py.exe -3 -B $Tool $GameRoot
                if ($LASTEXITCODE) { throw 'Font preparation failed.' }
                return
            }
        }
        Write-Host 'Python/fontTools unavailable, preserving the full fonts.'
    } finally { $env:PYTHONPATH = $Previous }
}

Initialize-WebTemplate
$Site = [IO.Directory]::CreateDirectory((Join-Path $Destination 'site')).FullName
$Source = $GameRoot
$GameRoot = [IO.Directory]::CreateDirectory((Join-Path $Work ("project-" + [guid]::NewGuid().ToString('N')))).FullName
try {
    Get-ChildItem -LiteralPath $Source -Force | Where-Object Name -ne '.godot' |
        Copy-Item -Destination $GameRoot -Recurse
    $Preset = Join-Path $GameRoot 'export_presets.cfg'
    $Config = [IO.File]::ReadAllText($Preset).Replace('../work/webbuild/', $Work.Replace('\','/') + '/')
    $Config = $Config.Replace('../tools/web/', $PSScriptRoot.Replace('\','/') + '/web/')
    [IO.File]::WriteAllText($Preset, $Config)
    Initialize-WebFonts
    Invoke-GodotBuildStep -Arguments @('--import')
    Invoke-GodotBuildStep -Arguments @('--script', (Join-Path $Server 'stage.gd'))
    Invoke-GodotBuildStep -Arguments @('--export-release', 'Web', (Join-Path $Site 'index.html'))
    $Licenses = [IO.Directory]::CreateDirectory((Join-Path $Site 'licenses')).FullName
    Invoke-GodotBuildStep -Arguments @('--script','res://tests/licenses.gd','--',(Join-Path $Licenses 'Godot.txt'))
    Copy-Item -LiteralPath (Join-Path $GameRoot 'fonts/OFL.txt') -Destination (Join-Path $Licenses 'NotoSansSC-OFL.txt')
    Copy-Item -LiteralPath (Join-Path $GameRoot 'fonts/MaShanZheng-OFL.txt') -Destination $Licenses
} finally {
    $Resolved = (Resolve-Path -LiteralPath $GameRoot).Path
    if ((Split-Path -Parent $Resolved) -eq $Work -and (Split-Path -Leaf $Resolved) -match '^project-[0-9a-f]{32}$') {
        Remove-Item -LiteralPath $Resolved -Force -Recurse
    }
    $GameRoot = $Source
}
foreach ($Asset in @('fufeng.js','fufeng.css','art')) {
    Copy-Item -LiteralPath (Join-Path $PSScriptRoot "web/$Asset") -Destination $Site -Recurse
}
Write-WebBundles
$Files = Get-ChildItem -LiteralPath $Site -Recurse -File
if ($Files | Where-Object { $_.Length -eq 0 -or $_.Length -gt 16MB }) { throw 'Unexpected file size.' }
Write-Host "SITE_OK $Site ($(($Files | Measure-Object Length -Sum).Sum) bytes)"
if (!$SiteOnly) {
    $Local = [IO.Directory]::CreateDirectory((Join-Path $Destination 'local')).FullName
    $Exe = Join-Path $Local 'FufengXing.exe'
    $Compiler = Join-Path $env:WINDIR 'Microsoft.NET/Framework/v4.0.30319/csc.exe'
    $List = Join-Path $Work "files-$PID.txt"
    $Files | ForEach-Object { $_.FullName.Substring($Site.Length).Replace('\','/') } | Set-Content -LiteralPath $List -Encoding ASCII
    & $Compiler /nologo /optimize+ /codepage:65001 "/out:$Exe" "/resource:$List,files" (Join-Path $Server 'Launcher.cs')
    if ($LASTEXITCODE) { throw 'Failed to compile local launcher.' }
    Remove-Item -LiteralPath $List
    Copy-Item -LiteralPath $Site -Destination $Local -Recurse
    Copy-Item -LiteralPath (Join-Path $Server 'README.txt') -Destination $Local
    Write-Host "LOCAL_OK $Local"
}
