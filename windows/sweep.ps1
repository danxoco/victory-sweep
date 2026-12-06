# victory-sweep (Windows): find the best VIctory-xmem settings for THIS PC.
# Runs the game once per line of matrix.conf, by itself, measures each run with
# the game's own benchmark and writes a table you can share.
#
#   .\windows\sweep.ps1 -Victory C:\VIctory-xmem -Exe D:\GTA6\game_scarlett_master.exe
#
# -Victory   the VIctory-xmem folder (the one with presets\ and target\)
# -Exe       your own copy's game executable
# -Minutes   minutes measured per run, 2 to 240 (default 3; the first 60 s are left out)
# -Matrix    matrix file (default: matrix.conf in this project)
# -Output    force one output size for every run, e.g. 2560x1440
# -Build     diag (default, as scripts\play.ps1) or release
# -DryRun    print what would be started, start nothing
# Run it from a normal window, not as administrator. Nothing is saved to your settings.
param(
    [Parameter(Mandatory)][string]$Victory,
    [Parameter(Mandatory)][string]$Exe,
    [ValidateRange(2, 240)][int]$Minutes = 3,
    [string]$Matrix = '',
    [ValidatePattern('^(\d+x\d+)?$')][string]$Output = '',
    [ValidateSet('diag', 'release')][string]$Build = 'diag',
    [string]$VictoryExe = '',
    [switch]$DryRun
)
$ErrorActionPreference = 'Stop'
$here = if ($PSScriptRoot) { $PSScriptRoot } else { Split-Path -Parent $MyInvocation.MyCommand.Path }
if (-not $Matrix) { $Matrix = Join-Path $here '..\matrix.conf' }
if (-not $VictoryExe) { $VictoryExe = Join-Path $Victory "target\$Build\victory.exe" }
if (-not (Test-Path (Join-Path $Victory 'presets'))) { Write-Host "No presets folder in $Victory. Is that the VIctory-xmem folder?"; exit 1 }
$Victory = (Resolve-Path $Victory).Path
if (-not (Test-Path $Matrix)) { Write-Host "No matrix file: $Matrix"; exit 1 }
if (-not $DryRun) {
    if (-not (Test-Path $VictoryExe)) { Write-Host "No $VictoryExe. Build VIctory-xmem first (or pass -Build release)."; exit 1 }
    if (-not (Test-Path $Exe)) { Write-Host "No $Exe."; exit 1 }
    if (Get-Process -Name victory -ErrorAction SilentlyContinue) { Write-Host 'The game is running. Close it first, then start the sweep again.'; exit 2 }
    $Exe = (Resolve-Path $Exe).Path
    $VictoryExe = (Resolve-Path $VictoryExe).Path
}

# Settings that say where your files are stay; every other VICTORY_ value is set per run.
$keep = 'VICTORY_CONFIG', 'VICTORY_GAME_DIR', 'VICTORY_CACHE_DIR', 'VICTORY_DATA_DIR', 'VICTORY_FIDELITYFX_DIR'

function Expand-Settings([string]$text) {
    # "PRESET=medium VICTORY_X=1" -> ordered settings; a preset is read from presets\name.conf
    $set = [ordered]@{}
    foreach ($tok in ($text -split '\s+' | Where-Object { $_ -match '=' })) {
        $name, $value = $tok -split '=', 2
        if ($name -eq 'PRESET') {
            $file = Join-Path $Victory "presets\$value.conf"
            if (-not (Test-Path $file)) { throw "no preset file: $file" }
            $set['VICTORY_PRESET'] = $value
            foreach ($line in Get-Content $file) {
                if ($line -match '^([A-Z0-9_]+)=(.*)$') { $set[$Matches[1]] = $Matches[2].Trim() }
            }
        } else { $set[$name] = $value }
    }
    return $set
}

$lines = @(Get-Content $Matrix | Where-Object { $_ -notmatch '^\s*(#|$)' })
$stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
$res = Join-Path $here "..\results\$stamp"
if (-not $DryRun) {
    New-Item -ItemType Directory -Force $res | Out-Null
    $res = (Resolve-Path $res).Path
    Write-Host "Sweep: $($lines.Count) runs of $Minutes min (about $($lines.Count * ($Minutes + 2)) minutes). Leave the PC alone."
}

$rows = @()
$n = 0
foreach ($line in $lines) {
    $bench, $label, $vars = ($line -split '\|', 3) | ForEach-Object { $_.Trim() }
    if ($bench -notin 'rt', 'nort') { Write-Host "skipping line (first field must be rt or nort): $line"; continue }
    $n++
    $set = Expand-Settings $vars
    if ($Output) { $set['VICTORY_OUTPUT'] = $Output; $set['VICTORY_FULLSCREEN_RES'] = $Output }
    $shown = ($set.GetEnumerator() | ForEach-Object { "$($_.Key)=$($_.Value)" }) -join ' '
    if ($DryRun) { Write-Host "$n/$($lines.Count) [$bench] $label`: $(if ($shown) { $shown } else { '(default settings)' })"; continue }

    if (Get-Process -Name victory -ErrorAction SilentlyContinue) { Write-Host 'Stopped: the game is open.'; break }
    Write-Host "Run $n of $($lines.Count): $label. About $(($lines.Count - $n + 1) * ($Minutes + 2)) minutes left."
    $dir = Join-Path $res "$n"
    New-Item -ItemType Directory -Force $dir | Out-Null

    # the benchmark run: these come last so a matrix line cannot switch them off
    $set['VICTORY_D3D12_DRED'] = 'light'
    $set['VICTORY_BVH_BUILDER'] = $(if ($bench -eq 'rt') { '1' } else { '0' })
    $set['VICTORY_SKIP_BINK'] = '1'
    $set['VICTORY_PANEL'] = 'full'
    $set['VICTORY_BENCH'] = $bench
    $set['VICTORY_BENCH_MINUTES'] = "$Minutes"
    $set['VICTORY_BENCH_DIR'] = $dir

    $saved = @(Get-ChildItem Env:VICTORY_* | Where-Object { $_.Name -notin $keep })
    foreach ($e in $saved) { Remove-Item "Env:$($e.Name)" }
    foreach ($k in $set.Keys) { Set-Item "Env:$k" $set[$k] }
    $code = 0
    Push-Location $Victory   # victory.toml is looked for here
    try {
        & $VictoryExe run $Exe --execute *> (Join-Path $dir 'game.log')
        $code = $LASTEXITCODE
    } finally {
        Pop-Location
        foreach ($k in $set.Keys) { Remove-Item "Env:$k" -ErrorAction SilentlyContinue }
        foreach ($e in $saved) { Set-Item "Env:$($e.Name)" $e.Value }
    }

    $s = @{}
    $statsFile = Join-Path $dir 'bench_stats.txt'
    if (Test-Path $statsFile) {
        foreach ($l in Get-Content $statsFile) { if ($l -match '^([a-z0-9_]+)=(.*)$') { $s[$Matches[1]] = $Matches[2] } }
    }
    $rows += [pscustomobject]@{
        n = $n; label = $label; rt = $(if ($bench -eq 'rt') { 'on' } else { 'off' })
        fsr = $set['VICTORY_FSR_4K']; output = $(if ($s.width) { "$($s.width)x$($s.height)" } else { '' })
        framegen = $(if ($set['VICTORY_FIDELITYFX_FRAMEGEN'] -and $set['VICTORY_FIDELITYFX_FRAMEGEN'] -ne '0') { 'on' } else { 'off' })
        average = $s.average; low_1pct = $s.low_1pct; lowest = $s.lowest; highest = $s.highest
        vram_gb = $s.vram_gb; ram_gb = $s.ram_gb; seconds = $s.seconds; frames = $s.frames
        exit = $code; settings = $shown
    }
    Write-Host "  -> $(if ($s.average) { "$($s.average) FPS average, $($s.low_1pct) FPS 1% low" } else { 'no score (the run did not finish)' })"
    Start-Sleep -Seconds $(if ($env:SWEEP_NO_WAIT) { 0 } else { 10 })
}
if ($DryRun) { exit 0 }

# ---- the table ----
$rows | Export-Csv -NoTypeInformation -WarningAction SilentlyContinue (Join-Path $res "results.csv")
$inv = [Globalization.CultureInfo]::InvariantCulture
$done = @($rows | Where-Object { $_.average })
$best = $done | Sort-Object { [double]::Parse($_.average, $inv) }, { [double]::Parse($_.low_1pct, $inv) } -Descending | Select-Object -First 1
$cpu = ''; $gpu = ''; $ram = ''; $os = ''
try {
    $cpu = (Get-CimInstance Win32_Processor | Select-Object -First 1).Name.Trim()
    $gpu = ((Get-CimInstance Win32_VideoController | ForEach-Object { $_.Name }) -join '; ')
    $ram = "$([math]::Round((Get-CimInstance Win32_ComputerSystem).TotalPhysicalMemory / 1GB)) GB"
    $o = Get-CimInstance Win32_OperatingSystem; $os = "$($o.Caption) ($($o.Version))"
} catch { }
$version = ''
try { $version = (& git -C $Victory log -1 '--format=%h (%cs)' 2>$null) } catch { }
$md = @('## victory-sweep results', '')
foreach ($p in @(@('CPU', $cpu), @('GPU', $gpu), @('RAM', $ram), @('OS', $os), @('VIctory-xmem', $version))) {
    if ($p[1]) { $md += "- **$($p[0]):** $($p[1])" }
}
$md += '', '| # | Settings | RT | Output | Frame gen | Avg FPS | 1% low | VRAM |', '|---|---|---|---|---|---|---|---|'
foreach ($r in $rows) {
    $size = if ($r.output) { "$($r.output)$(if ($r.fsr) { " ($($r.fsr))" })" } else { '-' }
    if ($r.average) {
        $avg = if ($best -and $r.n -eq $best.n) { "**$($r.average)**" } else { $r.average }
        $md += "| $($r.n) | $($r.label) | $($r.rt) | $size | $($r.framegen) | $avg | $($r.low_1pct) | $($r.vram_gb) GB |"
    } else {
        $md += "| $($r.n) | $($r.label) | $($r.rt) | $size | $($r.framegen) | did not finish | - | - |"
    }
}
$md += ''
if ($best) {
    $md += "**Best on this PC: #$($best.n) $($best.label)** - $($best.average) FPS average, $($best.low_1pct) FPS 1% low."
    if ($best.settings) {
        $pairs = @($best.settings -split ' ' | Where-Object { $_ -and $_ -notmatch '^VICTORY_PRESET=' })
        $more = ($pairs | ForEach-Object { $k, $v = $_ -split '=', 2; "$k='$v'" }) -join '; '
        $md += '', 'To play with it:', '', '```', "scripts\play.ps1 -Exe <your exe> -More @{ $more }", '```'
    }
}
$md += '', "Avg FPS and 1% low are the game's own benchmark figures (first 60 s left out). Measured with [victory-sweep](https://github.com/danxoco/victory-sweep).", ''
$md | Set-Content -Encoding utf8 (Join-Path $res 'results.md')
$md | ForEach-Object { Write-Host $_ }
Write-Host "Results: $(Join-Path $res 'results.md')"
