# larp-sweep (Windows): find the best settings for the "larp" build on THIS PC.
# Starts the game once per line of larp-matrix.conf, gets it into the open world by itself,
# measures there, closes it and writes one table you can share.
#
#   powershell -ExecutionPolicy Bypass -File windows\larp-sweep.ps1 -Larp C:\Games\Larp
#
# -Larp        the Larp folder (the one with series-x.cmd, game-dir.txt and bin\larp.exe)
# -Minutes     minutes measured in the world per run, 1 to 60 (default 2)
# -Matrix      matrix file (default: larp-matrix.conf beside this script)
# -WorldWait   minutes one run may take to reach the world (default 4; raise it for the very
#              first start after an update, when shaders are still being built)
# -WorldDraws  draws a frame that count as "in the world" (default 2000; menus are under 100)
# -DryRun      print what would run, start nothing
#
# What it touches: the title's settings.ini gets this run's values and is put back after every run
# (also when you stop the sweep with Ctrl+C). Saves, options.ini and controls are not edited.
# Run it from a normal window in your own desktop session, not as administrator, game closed.
param(
    [Parameter(Mandatory)][string]$Larp,
    [ValidateRange(1, 60)][int]$Minutes = 2,
    [string]$Matrix = '',
    [ValidateRange(1, 600)][int]$WorldWait = 4,
    [int]$WorldDraws = 2000,
    [switch]$DryRun
)
$ErrorActionPreference = 'Stop'
$inv = [Globalization.CultureInfo]::InvariantCulture
$here = if ($PSScriptRoot) { $PSScriptRoot } else { Split-Path -Parent $MyInvocation.MyCommand.Path }
if (-not $Matrix) { $Matrix = Join-Path $here 'larp-matrix.conf' }
if (-not (Test-Path $Larp)) { Write-Host "No folder: $Larp"; exit 1 }
$Larp = (Resolve-Path $Larp).Path
$bin = Join-Path $Larp 'bin'
$exe = Join-Path $bin 'larp.exe'
if (-not (Test-Path $exe)) { Write-Host "No bin\larp.exe in $Larp. Is that the Larp folder?"; exit 1 }
if (-not (Test-Path $Matrix)) { Write-Host "No matrix file: $Matrix"; exit 1 }
$Matrix = (Resolve-Path $Matrix).Path
$gameFile = Join-Path $Larp 'game-dir.txt'
if (-not (Test-Path $gameFile)) { Write-Host 'No game-dir.txt: run configure.cmd once first.'; exit 1 }
$title = Join-Path ((Get-Content $gameFile -TotalCount 1).Trim()) 'game_scarlett_master.exe'
if (-not (Test-Path $title)) { Write-Host "No game at $title. Run configure.cmd again."; exit 1 }
$ini = @(Get-ChildItem (Join-Path $Larp 'data') -Filter settings.ini -Recurse -Depth 1 -ErrorAction SilentlyContinue | Select-Object -First 1)
if (-not $ini) { Write-Host 'No data\<title>\settings.ini yet. Start the game once the normal way, close it, then run the sweep.'; exit 1 }
$ini = $ini[0].FullName
$iniBak = "$ini.sweep-backup"
$procNames = 'larp', 'game_scarlett_master'
function Test-Game { [bool](Get-Process -Name $procNames -ErrorAction SilentlyContinue) }
function Read-Shared([string]$path) {
    # the game keeps its log open; read it without locking
    try {
        $fs = [IO.File]::Open($path, 'Open', 'Read', 'ReadWrite'); $sr = New-Object IO.StreamReader $fs
        $t = $sr.ReadToEnd(); $sr.Close(); $fs.Close(); return $t
    } catch { return '' }
}
function Get-Samples([string]$text) {
    # one sample every 5 s: frames a second and draws a frame, with the present times of the same moment
    $out = @(); $p99 = $null; $longest = $null
    foreach ($l in ($text -split "`n")) {
        if ($l -match 'times between presents.*?99th ([\d.]+), longest ([\d.]+)') {
            $p99 = [double]::Parse($Matches[1], $inv); $longest = [double]::Parse($Matches[2], $inv)
        } elseif ($l -match '\s([\d.]+) fps, [\d.]+ ms/frame.*?(\d+) draws') {
            $out += [pscustomobject]@{ fps = [double]::Parse($Matches[1], $inv); draws = [int]$Matches[2]; p99 = $p99; longest = $longest }
            $p99 = $null; $longest = $null
        }
    }
    return $out
}
function Save-WindowPicture([IntPtr]$hwnd, [string]$path) {
    # picture of the game window, and the share of near-black pixels in it (1.0 = black screen)
    try {
        Add-Type -AssemblyName System.Drawing
        if (-not ('SweepWin.Api' -as [type])) {
            Add-Type -Namespace SweepWin -Name Api -MemberDefinition '[System.Runtime.InteropServices.DllImport("user32.dll")] public static extern bool GetWindowRect(System.IntPtr h, out RECT r); [System.Runtime.InteropServices.DllImport("user32.dll")] public static extern bool SetProcessDPIAware(); public struct RECT { public int L, T, R, B; }'
            # without this, a scaled display (125 %, 150 %) gives the window's place in the wrong units
            [void][SweepWin.Api]::SetProcessDPIAware()
        }
        $r = New-Object SweepWin.Api+RECT
        [void][SweepWin.Api]::GetWindowRect($hwnd, [ref]$r)
        $w = $r.R - $r.L; $h = $r.B - $r.T
        if ($w -lt 64 -or $h -lt 64) { return -1 }
        $bmp = New-Object System.Drawing.Bitmap $w, $h
        $g = [System.Drawing.Graphics]::FromImage($bmp)
        $g.CopyFromScreen($r.L, $r.T, 0, 0, $bmp.Size)
        $dark = 0; $n = 0
        for ($y = 8; $y -lt $h - 8; $y += [math]::Max(1, [int]($h / 40))) {
            for ($x = 8; $x -lt $w - 8; $x += [math]::Max(1, [int]($w / 40))) {
                $px = $bmp.GetPixel($x, $y); $n++
                if (($px.R + $px.G + $px.B) -lt 24) { $dark++ }
            }
        }
        $k = [math]::Min(1.0, 1920.0 / $w)
        $small = New-Object System.Drawing.Bitmap $bmp, ([int]($w * $k)), ([int]($h * $k))
        $small.Save($path, [System.Drawing.Imaging.ImageFormat]::Jpeg); $small.Dispose()
        $bmp.Dispose(); $g.Dispose()
        return [math]::Round($dark / [math]::Max(1, $n), 2)
    } catch { return -1 }
}

$lines = @(Get-Content $Matrix | Where-Object { $_ -notmatch '^\s*(#|$)' })
$iniKeys = @(Get-Content $ini | ForEach-Object { if ($_ -match '^([a-z0-9_]+) = ') { $Matches[1] } })
$stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
$res = Join-Path $here "..\results\$stamp"
if (-not $DryRun) {
    if (Test-Game) { Write-Host 'The game is running. Close it first, then start the sweep again.'; exit 2 }
    # a sweep that was cut off (power, crash) left the backup behind: your real settings are in it
    if (Test-Path $iniBak) { Copy-Item $iniBak $ini -Force } else { Copy-Item $ini $iniBak -Force }
    New-Item -ItemType Directory -Force $res | Out-Null
    $res = (Resolve-Path $res).Path
    Write-Host "Sweep: $($lines.Count) runs, about $($lines.Count * ($Minutes + 2)) minutes. Leave the PC alone: the game starts and plays by itself."
}

$rows = @(); $n = 0
try {
    foreach ($line in $lines) {
        $con, $label, $vars = ($line -split '\|', 3) | ForEach-Object { $_.Trim() }
        if ($con -notin 'x', 's') { Write-Host "skipping line (first field must be x or s): $line"; continue }
        $n++
        $envs = [ordered]@{}; $sets = [ordered]@{}; $frameRate = '60'; $budget = ''
        foreach ($tok in ("$vars" -split ';' | ForEach-Object { $_.Trim() } | Where-Object { $_ -match '=' })) {
            $k, $v = $tok -split '=', 2 | ForEach-Object { $_.Trim() }
            if ($k -like 'LARP_*') { $envs[$k] = $v }
            elseif ($k -eq 'stream_budget') { $budget = $v }
            elseif ($k -in $iniKeys) { $sets[$k] = $v; if ($k -eq 'frame_rate') { $frameRate = $v } }
            else { Write-Host "run ${n}: '$k' is not a setting of this build; left out" }
        }
        $shown = (@($sets.GetEnumerator() | ForEach-Object { "$($_.Key)=$($_.Value)" }) + @(if ($budget) { "stream_budget=$budget" }) + @($envs.GetEnumerator() | ForEach-Object { "$($_.Key)=$($_.Value)" })) -join '; '
        if ($DryRun) { Write-Host "$n/$($lines.Count) [series-$con] $label`: $(if ($shown) { $shown } else { '(your settings as they are)' })"; continue }
        if (Test-Game) { Write-Host 'Stopped: the game is open.'; break }
        Write-Host "Run $n of $($lines.Count): $label"
        $dir = Join-Path $res "$n"; New-Item -ItemType Directory -Force $dir | Out-Null
        $playLog = Join-Path $dir 'play.log'

        # this run's settings, on top of yours
        Copy-Item $iniBak $ini -Force
        if ($sets.Count) {
            $t = Get-Content $ini
            foreach ($k in $sets.Keys) { $t = $t | ForEach-Object { if ($_ -match "^$([regex]::Escape($k)) = ") { "$k = $($sets[$k])" } else { $_ } } }
            Set-Content -Path $ini -Value $t -Encoding utf8
        }
        # the title screen wants one button press. The program plays it itself (pad button A every
        # 5 s until the world is up), so it does not depend on which window is in front.
        $keys = Join-Path $dir 'start-game.txt'
        Set-Content -Path $keys -Value (20..100 | Where-Object { $_ % 5 -eq 0 } | ForEach-Object { "${_}s press A 200" }) -Encoding ascii
        # the same environment bin\launch.ps1 gives, plus this line's switches
        Get-ChildItem env:LARP_* | ForEach-Object { Remove-Item "env:$($_.Name)" }
        $env:LARP_CACHE_DIR = Join-Path $Larp 'cache'
        $env:LARP_DATA_DIR = Join-Path $Larp 'data'
        $env:LARP_FRAME_RATE = $frameRate
        $env:LARP_DLSS_PATH = Join-Path $bin 'dlss'
        $env:LARP_FSR_PATH = Join-Path $bin 'fsr'
        $env:LARP_DS_TRIGGERS = '1'; $env:LARP_PROMPTS = 'auto'; $env:LARP_TRAINER = '1'
        $env:LARP_INPUT_SCRIPT = $keys
        foreach ($k in $envs.Keys) { Set-Item "Env:$k" $envs[$k] }
        $a = @('run', "`"$title`"", '--execute')
        if ($con -eq 's') { $a += @('--console', 'series-s') }
        if ($budget) { $a += @('--stream-budget', $budget) }
        $a += @('--', '-skipToIIS')

        $t0 = Get-Date; $worldSec = $null; $black = -1; $exit = $null; $p = $null
        try {
            $p = Start-Process -FilePath $exe -ArgumentList $a -WorkingDirectory $Larp -PassThru `
                -RedirectStandardOutput $playLog -RedirectStandardError "$playLog.err"
            $null = $p.Handle
            $deadline = $t0.AddMinutes($WorldWait)
            while ((Get-Date) -lt $deadline -and -not $p.HasExited) {
                Start-Sleep -Seconds 5
                $s = @(Get-Samples ((Read-Shared $playLog) + (Read-Shared "$playLog.err")))
                if ($s.Count -and $s[-1].draws -gt $WorldDraws) { $worldSec = [int]((Get-Date) - $t0).TotalSeconds; break }
            }
            if ($worldSec -and -not $p.HasExited) {
                Write-Host "  in the world after $worldSec s, measuring $Minutes min"
                # two samples to settle before, one spare after
                $end = (Get-Date).AddSeconds($Minutes * 60 + 18); $took = $false
                while ((Get-Date) -lt $end -and -not $p.HasExited) {
                    Start-Sleep -Seconds 5
                    if (-not $took -and (Get-Date) -gt $end.AddSeconds(-20)) {
                        $p.Refresh()
                        if ($p.MainWindowHandle -ne 0) { $black = Save-WindowPicture $p.MainWindowHandle (Join-Path $dir 'screen.jpg'); $took = $true }
                    }
                }
            }
        } finally {
            if ($p -and -not $p.HasExited) {
                try { [void]$p.CloseMainWindow() } catch { }
                if (-not $p.WaitForExit(8000)) { Stop-Process -Id $p.Id -Force -ErrorAction SilentlyContinue }
            } elseif ($p) { $exit = $p.ExitCode }
            Get-Process -Name game_scarlett_master -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
            Get-ChildItem env:LARP_* | ForEach-Object { Remove-Item "env:$($_.Name)" }
            Copy-Item $iniBak $ini -Force
        }
        Start-Sleep -Seconds 2
        $log = (Read-Shared $playLog) + (Read-Shared "$playLog.err")
        $w = @(Get-Samples $log | Where-Object { $_.draws -gt $WorldDraws })
        if ($w.Count -gt 3) { $w = $w[2..($w.Count - 2)] } else { $w = @() }   # settling in, closing down
        $r = [ordered]@{ n = $n; label = $label; console = "series-$con"; result = ''; world_s = $worldSec; samples = $w.Count
            avg_fps = ''; lowest_5s = ''; p99_ms = ''; longest_ms = ''; draws = ''; black = $black; exit = $exit; settings = $shown }
        if ($w.Count -ge 3) {
            $f = @($w | ForEach-Object { $_.fps } | Sort-Object)
            $q = @($w | Where-Object { $null -ne $_.p99 } | ForEach-Object { $_.p99 } | Sort-Object)
            $r.avg_fps = [math]::Round(($f | Measure-Object -Average).Average, 1)
            $r.lowest_5s = $f[0]
            if ($q.Count) { $r.p99_ms = $q[[int][math]::Floor($q.Count / 2)]; $r.longest_ms = ($w | ForEach-Object { $_.longest } | Measure-Object -Maximum).Maximum }
            $r.draws = [int](($w | ForEach-Object { $_.draws } | Measure-Object -Average).Average)
            $r.result = if ($black -ge 0.9) { 'black screen' } else { 'ok' }
        } elseif ($null -ne $exit -and -not $worldSec) { $r.result = "closed before the world (exit $exit)" }
        elseif (-not $worldSec) { $r.result = "never reached the world in $WorldWait min" }
        else { $r.result = "closed while measuring$(if ($null -ne $exit) { " (exit $exit)" })" }
        $rows += [pscustomobject]$r
        Write-Host "  -> $(if ($r.avg_fps) { "$($r.avg_fps) FPS average, lowest 5 s $($r.lowest_5s), $($r.samples) samples" } else { $r.result })"
        $rows | Export-Csv -NoTypeInformation (Join-Path $res 'results.csv')
        Start-Sleep -Seconds 5
    }
} finally {
    if (-not $DryRun -and (Test-Path $iniBak)) { Copy-Item $iniBak $ini -Force; Remove-Item $iniBak -Force }
}
if ($DryRun) { exit 0 }

# ---- the table ----
$done = @($rows | Where-Object { $_.result -eq 'ok' })
# steadiest first: the lowest 5 seconds decide, the average breaks ties
$best = $done | Sort-Object { [double]$_.lowest_5s }, { [double]$_.avg_fps } -Descending | Select-Object -First 1
$cpu = ''; $gpu = ''; $ram = ''; $os = ''; $build = ''
try {
    $cpu = (Get-CimInstance Win32_Processor | Select-Object -First 1).Name.Trim()
    $gpu = ((Get-CimInstance Win32_VideoController | ForEach-Object { "$($_.Name) (driver $($_.DriverVersion))" }) -join '; ')
    $ram = "$([math]::Round((Get-CimInstance Win32_ComputerSystem).TotalPhysicalMemory / 1GB)) GB"
    $o = Get-CimInstance Win32_OperatingSystem; $os = "$($o.Caption) ($($o.Version))"
} catch { }
try { $build = ((Get-Content (Join-Path $Larp 'BUILD.txt') -TotalCount 1) -replace ' - bin\\larp\.exe.*$', '') } catch { }
$md = @('## larp-sweep results', '')
foreach ($p in @(@('CPU', $cpu), @('GPU', $gpu), @('RAM', $ram), @('OS', $os), @('Build', $build))) {
    if ($p[1]) { $md += "- **$($p[0]):** $($p[1])" }
}
$md += '', '| # | Settings | Console | Avg FPS | Lowest 5 s | 99th frame time | Longest frame |', '|---|---|---|---|---|---|---|'
foreach ($r in $rows) {
    if ($r.avg_fps) {
        $avg = if ($best -and $r.n -eq $best.n) { "**$($r.avg_fps)**" } else { $r.avg_fps }
        $low = if ($best -and $r.n -eq $best.n) { "**$($r.lowest_5s)**" } else { $r.lowest_5s }
        $md += "| $($r.n) | $($r.label)$(if ($r.result -ne 'ok') { " ($($r.result))" }) | $($r.console) | $avg | $low | $($r.p99_ms) ms | $($r.longest_ms) ms |"
    } else {
        $md += "| $($r.n) | $($r.label) | $($r.console) | $($r.result) | - | - | - |"
    }
}
$md += ''
if ($best) {
    $md += "**Steadiest on this PC: #$($best.n) $($best.label)** - $($best.avg_fps) FPS average, never under $($best.lowest_5s) over 5 seconds."
    if ($best.settings) { $md += '', 'To keep it, set these in the menu over the game (F10) or in `data\<title>\settings.ini`:', '', '```'; $md += @($best.settings -split '; '); $md += '```' }
}
$md += '', "Measured in the open world only (more than $WorldDraws draws a frame), $Minutes min per run, from the program's own log: one sample every 5 seconds. Lowest 5 s is the worst of those samples. Measured with [victory-sweep](https://github.com/danxoco/victory-sweep).", ''
$md | Set-Content -Encoding utf8 (Join-Path $res 'results.md')
$md | ForEach-Object { Write-Host $_ }
Write-Host "Results: $(Join-Path $res 'results.md')"
