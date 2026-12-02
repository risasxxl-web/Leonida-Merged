# PRELOAD EVERYTHING: every pipeline the game knows is made ahead, once, so that nothing is left to compile
# while you play.
#
# The getting-ready step before each start (prepare.ps1) makes the pipelines earlier sessions DREW with: a few
# thousand. The game knows about 88,600 (it creates them while it loads); anything it draws for the first time
# on a computer is compiled while you play: the line "SHADERS COMPILING" and a stutter. This makes ALL of them,
# with `leonida warm` (the same command as the getting-ready step, without --used), in rounds.
#
# - It works on a COPY of the cache (the cache folder's name + "-all"); the cache the game uses is only read.
#   What the game gains is the graphics driver's own cache, which then holds every pipeline for this program:
#   a first draw is then a fetch of milliseconds instead of a compile of up to 20 seconds.
# - It needs the game to have been started once on this computer (that is when the game's list is written).
# - Measured on a 24-thread processor (2 Dec 2026): 800 pipelines in about 40 s, so about two hours for all.
#   A slower processor takes longer. It runs at low priority: the computer stays usable.
# - Close its window whenever you like: what was made stays made, and the next start goes on from there.
# - While the game or a play launcher runs, it does nothing and waits (LM_WAIT_FOR: more program names to wait
#   for, separated by commas, for example a game server that must not be slowed down).
#
# Started by "Preload ALL shaders once (takes hours).cmd" beside it (after _env.cmd, with LM_PACKAGE=1), or with
# -Exe, -Cache and -Settings for a build kept elsewhere.
param([string]$Exe = '', [string]$Cache = '', [string]$Settings = '', [int]$Round = 800, [int]$Jobs = 0, [int]$MinFreeGB = 15)
$ErrorActionPreference = 'Continue'
if ($env:LM_PACKAGE -eq '1') {
    if (-not $Exe) { $Exe = $env:EXE }
    if (-not $Cache) { $Cache = $env:LEONIDA_CACHE_DIR }
}
if (-not $Exe -or -not $Cache) { Write-Host 'Start this through "Preload ALL shaders once (takes hours).cmd".'; exit 1 }
$Cache = $Cache.TrimEnd('\')
if (-not (Test-Path -LiteralPath $Exe)) { Write-Host "The build was not found: $Exe"; exit 1 }
if (-not (Test-Path -LiteralPath "$Cache\pipelines\known-pipelines.bin")) {
    Write-Host 'The game has not been started on this computer with this build yet, so the list of its pipelines does'
    Write-Host 'not exist. Start the game once (the play launcher), quit with Alt+F4 once it is in the world, then run this.'
    exit 1
}
if ($Settings) {
    foreach ($line in Get-Content -LiteralPath $Settings) {
        if ($line -match '^\s*(LEONIDA_[A-Z0-9_]+)=(.*)$') { Set-Item -Path "env:$($Matches[1])" -Value $Matches[2] }
    }
}
$copy = "$Cache-all"
$log = Join-Path (Split-Path -Parent $Cache) 'preload-all.log'
$env:LEONIDA_CACHE_DIR = $copy
# The copy's own pipeline library is not filled: only the driver's cache is wanted (a third less time).
$env:LEONIDA_WARM_LIBRARY = '0'

function Say([string]$text) {
    $line = "$(Get-Date -Format 'dd MMM HH:mm:ss')  $text"
    Write-Host $line
    Add-Content -LiteralPath $log -Value $line -Encoding utf8
}
function Busy {
    $game = Get-CimInstance Win32_Process -Filter "Name='leonida.exe'" | Where-Object { $_.CommandLine -match ' run ' }
    if ($game) { return 'the game is running' }
    # Play.cmd, and any launcher whose file name begins with "Play".
    $launcher = Get-CimInstance Win32_Process -Filter "Name='cmd.exe'" | Where-Object { $_.CommandLine -match '\\Play[^\\]*\.cmd' }
    if ($launcher) { return 'a play launcher is open' }
    foreach ($name in "$env:LM_WAIT_FOR".Split(',') | ForEach-Object { $_.Trim() } | Where-Object { $_ }) {
        if (Get-Process $name -ErrorAction SilentlyContinue) { return "$name is running" }
    }
    return ''
}
function Refresh-Copy {
    New-Item -ItemType Directory -Force -Path "$copy\pipelines" | Out-Null
    if (-not (Test-Path -LiteralPath "$copy\pipelines\warm-done.txt")) {
        # First time: the whole pipelines folder, with the record of what is made already.
        & robocopy "$Cache\pipelines" "$copy\pipelines" /E /R:1 /W:1 /NFL /NDL /NJH /NJS /NP | Out-Null
    } else {
        # Later: what the game knows now (it learns more as it is played); the copy keeps its own record.
        foreach ($f in 'known-pipelines.bin', 'known-shaders.bin', 'static-samplers.txt', 'early-pipelines.txt') {
            if (Test-Path -LiteralPath "$Cache\pipelines\$f") { Copy-Item -LiteralPath "$Cache\pipelines\$f" -Destination "$copy\pipelines\$f" -Force }
        }
    }
    & robocopy "$Cache\shaders" "$copy\shaders" /E /R:1 /W:1 /NFL /NDL /NJH /NJS /NP | Out-Null
}

Write-Host ''
Write-Host 'PRELOAD EVERYTHING: makes every pipeline the game knows, so that nothing is left to compile while you play.'
Write-Host 'It runs at low priority for about two hours (longer on a slower processor). Close this window whenever you'
Write-Host 'like: start it again later and it goes on where it was. It waits while the game is running.'
if ($env:LM_WAIT_FOR) { Write-Host "It also waits while these run: $env:LM_WAIT_FOR" }
Write-Host ''
$started = Get-Date; $madeAtStart = -1; $rounds = 0
while ($true) {
    $why = Busy
    if ($why) {
        Say "waiting: $why"
        while (Busy) { Start-Sleep -Seconds 20 }
        Start-Sleep -Seconds 20
        continue
    }
    $freeGB = [int]((Get-PSDrive ($Cache.Substring(0, 1))).Free / 1GB)
    if ($freeGB -lt $MinFreeGB) { Say "stopped: only $freeGB GB free on the cache's drive (it wants $MinFreeGB)"; break }
    Refresh-Copy
    $home_ = Split-Path -Parent $Cache
    $out = "$home_\preload-round.out.txt"; $err = "$home_\preload-round.err.txt"
    $warm = @('warm', '--limit', "$Round"); if ($Jobs -gt 0) { $warm += @('--jobs', "$Jobs") }
    $t = Get-Date
    $p = Start-Process -FilePath $Exe -ArgumentList $warm -NoNewWindow -PassThru -RedirectStandardOutput $out -RedirectStandardError $err -WorkingDirectory $home_
    try { $p.PriorityClass = 'BelowNormal' } catch {}
    $cut = ''
    while (-not $p.HasExited) {
        Start-Sleep -Seconds 2
        $cut = Busy
        if ($cut) { & taskkill /PID $p.Id /T /F 2>$null | Out-Null; break }
    }
    $secs = [int]((Get-Date) - $t).TotalSeconds
    if ($cut) { Say "round stopped after $secs s ($cut); what was made stays made"; continue }
    $text = @(Get-Content -LiteralPath $out -ErrorAction SilentlyContinue)
    $known = 0; $made = 0; $todo = -1
    foreach ($l in $text) {
        if ($l -match '^(\d+) pipelines known, (\d+) made before .*?(\d+) bad; (\d+) to make') { $known = [int]$Matches[1]; $made = [int]$Matches[2]; $todo = [int]$Matches[4]; break }
    }
    if ($madeAtStart -lt 0) { $madeAtStart = $made }
    $madeLine = $text | Where-Object { $_ -match ' made in \d+ s ' } | Select-Object -Last 1
    # Some pipelines cannot be made on a card at all ("have no host pipeline": the game leaves them out too). They
    # are never counted as made, so a round that tries only those is the end (it looped on them before).
    if ($madeLine -match '^(\d+) made in .*\((\d+) have no host pipeline' -and [int]$Matches[2] -ge $todo -and $todo -gt 0) {
        Say "DONE: every pipeline the game knows that this card can make is made ($($known - $todo) of $known; the other $todo cannot be made on this card, and the game leaves them out too)."
        break
    }
    if ($todo -eq 0) { Say "DONE: all $known pipelines the game knows are made. Nothing is left to compile but what the game finds new."; break }
    if ($todo -lt 0) { Say "the round gave no result (see $err); stopping"; break }
    $rounds++
    $doneNow = $made + $todo - $madeAtStart
    $rate = $doneNow / [math]::Max(((Get-Date) - $started).TotalSeconds, 1)
    $left = [math]::Max($known - $made - $todo, 0)
    $eta = if ($rate -gt 0) { [math]::Round($left / $rate / 3600, 1) } else { 0 }
    Say "round $rounds, $secs s: $madeLine"
    Say "   made: $($made + $todo) of $known; about $left left, roughly $eta hours at this pace"
}
