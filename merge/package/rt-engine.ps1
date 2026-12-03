# Run by Play.cmd and by "Preload ALL shaders once (takes hours).cmd" when darner.exe is in this folder (after
# _env.cmd).
#
# WHY TWO PROGRAMS. leonida.exe is the faster one with ray tracing, DLSS and frame generation off (Series X detail,
# 2560x1440, RTX 3090: 22.4 frames a second against 18.3, same save and place, 3 Dec 2026). But:
#   - its ray tracing is done in software (the game's own traversal, translated): 9.3 frames a second there
#   - its DLSS does not work with the Series X profile (the world is not lit on that path), and its frame generation
#     has not been tried in this package.
# darner.exe is a build of the same family that hands the game's ray tracing to the card's own ray tracing hardware
# (DXR 1.1: 17.6 frames a second at the same place) and has working DLSS and FSR 3 / DLSS frame generation. So this
# package starts the game with leonida.exe while all three are off, and with darner.exe while any is on. Where the
# card cannot do what was chosen (no DXR 1.1 for ray tracing, not an NVIDIA RTX for DLSS), leonida.exe runs as
# before.
#
# What stays the same whichever program runs:
#   - your saves: darner.exe reads and writes the same folder (a copy of it is made once, before its first start:
#     <LM_HOME>\saves-backup\before-ray-tracing-...)
#   - your choices: ray tracing, DLSS, frame generation, console profile, picture size, frame rate cap, fps line and
#     full screen are carried between the launcher, and the two programs' F1 menus (rt-sync.ps1)
#   - the launcher: "SAVE AND RESTART" in darner.exe's F1 menu comes back through Play.cmd, which picks the program
#     again. Switching all three off there brings leonida.exe back at the next start.
# What is separate: darner.exe keeps its own shader cache, logs and NVIDIA's and AMD's files under <LM_HOME>\rt (the
# two programs translate shaders differently), so its first start, or its preload, takes its own time.
# NVIDIA's DLSS files and AMD's FSR 3 files are not in this package: darner.exe fetches them from NVIDIA's and AMD's
# own GitHub the first time they are needed (about 70 and 30 MB, under their makers' licences).
#
#   -Check     exit code 0: darner.exe runs this start; 9: leonida.exe does (nothing started)
#   -Play      starts the game and ends with the game's exit code
#   -Preload   makes darner.exe's shaders and pipelines ahead (the launcher's and the preload file's step)
param([switch]$Check, [switch]$Play, [switch]$Preload)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'rt-sync.ps1')

$here = $PSScriptRoot
$exe = Join-Path $here 'darner.exe'
$game = "$env:GAME"
$lmHome = "$env:LM_HOME"
if (-not (Test-Path -LiteralPath $exe) -or -not $game -or -not $lmHome) { Write-Host 'rt-engine.ps1 is started by Play.cmd.'; exit 1 }
$rtHome = Join-Path $lmHome 'rt'
New-Item -ItemType Directory -Force -Path $rtHome | Out-Null

# darner.exe's own places and card. Everything else it is told comes from its settings file (below). The two things
# its F1 menu asks of the start it makes ("PRELOAD SHADERS", "CLEAR SHADER CACHE") are passed on.
$asked = @{}
foreach ($name in 'DARNER_PRELOAD', 'DARNER_CLEAR_SHADERS') { $asked[$name] = [Environment]::GetEnvironmentVariable($name) }
Get-ChildItem Env: | Where-Object { $_.Name -like 'DARNER_*' } | ForEach-Object { Remove-Item "Env:$($_.Name)" }
$env:DARNER_HOME = $rtHome
if ($env:LEONIDA_DATA_DIR) { $env:DARNER_DATA_DIR = $env:LEONIDA_DATA_DIR }
if ($env:LEONIDA_ADAPTER) { $env:DARNER_ADAPTER = $env:LEONIDA_ADAPTER }
$empty = Join-Path $rtHome 'no-input.txt'
if (-not (Test-Path -LiteralPath $empty)) { [IO.File]::WriteAllText($empty, '') }

function Run-Darner([string[]]$arguments, [switch]$Low) {
    # (No keyboard input: it asks nothing. Low: below normal priority, for the preload.)
    $p = Start-Process -FilePath $exe -ArgumentList $arguments -WorkingDirectory $here -NoNewWindow -PassThru -RedirectStandardInput $empty
    # (4 Dec 2026) Without taking the handle while the program runs, Windows PowerShell gives no exit code after it
    # ends: a finished preload read as failed ("ended with code ."), and PLAY never started the game with Darner.
    $null = $p.Handle
    if ($Low) { try { $p.PriorityClass = 'BelowNormal' } catch { } }
    $p
}

# What this start asks for (the launcher's Settings page and both F1 menus write these; _env.cmd has set them).
$wantRt = "$env:LEONIDA_BVH_BUILDER" -eq '1'
$wantDlss = "$env:LEONIDA_MENU_DLSS" -and "$env:LEONIDA_MENU_DLSS" -ne 'off'
$wantFg = "$env:LEONIDA_MENU_FRAMEGEN" -match '^[2-6]$'
if (-not ($wantRt -or $wantDlss -or $wantFg)) { exit 9 }

$card = ''
try { $card = @(Get-CimInstance Win32_VideoController | ForEach-Object { "$($_.Name) $($_.DriverVersion)" }) -join '; ' } catch { }
# DLSS (and with it frame generation, which takes DLSS's depth and motion) needs an NVIDIA RTX card.
if (($wantDlss -or $wantFg) -and $card -and $card -notmatch 'NVIDIA[^;]*RTX') {
    Write-Host 'DLSS and frame generation need an NVIDIA RTX card: left off.'
    $wantDlss = $false; $wantFg = $false
}
if ($wantRt) {
    # The card: darner.exe says whether it has DXR 1.1 (it makes a device to ask; about a second). The answer is
    # kept for the card and driver it was given for.
    $known = Join-Path $rtHome 'card.txt'
    $answer = ''
    if ($card -and (Test-Path -LiteralPath $known)) {
        $lines = @(Get-Content -LiteralPath $known)
        if ($lines.Count -ge 2 -and $lines[0] -eq "$card | $env:LEONIDA_ADAPTER") { $answer = $lines[1] }
    }
    if (-not $answer) {
        try { $answer = "$(& $exe hardware-rt 2>$null | Select-Object -Last 1)".Trim() } catch { }
        if ($card -and $answer -match '^(dxr 1\.1|no dxr 1\.1)$') { [IO.File]::WriteAllLines($known, [string[]]@("$card | $env:LEONIDA_ADAPTER", $answer)) }
    }
    if ("$answer" -notmatch '^dxr 1\.1') {
        Write-Host "Ray tracing: this card has no hardware ray tracing (darner.exe says: '$answer'). The slower software ray tracing of leonida.exe is used."
        exit 9
    }
}
if (-not ($wantRt -or $wantDlss -or $wantFg)) { exit 9 }
if ($Check) { exit 0 }
if ($wantRt -and $wantFg) { Write-Host 'Frame generation stays off while ray tracing is on (the two together lost the graphics card on an RTX 3090).' }

# Our settings into darner.exe's file: only what changed on our side since the last start with it, so that what
# was chosen in its own F1 menu stays (rt-sync.ps1 has carried that into leonida-settings.txt already).
$dFile = Join-Path $rtHome 'darner-settings.txt'
$sFile = Join-Path $rtHome 'pushed.txt'
$D = Read-SettingLines $dFile 'DARNER_'
$S = Read-SettingLines $sFile '(?:DARNER_|FROM_)'
$values = [ordered]@{}
foreach ($name in 'LEONIDA_RENDER_SCALE', 'LEONIDA_FPS_CAP', 'LEONIDA_FPS_LINE', 'LEONIDA_FULLSCREEN', 'LEONIDA_BVH_BUILDER', 'LEONIDA_MENU_DLSS', 'LEONIDA_MENU_FRAMEGEN') { $values[$name] = [Environment]::GetEnvironmentVariable($name) }
if (-not $wantDlss) { $values['LEONIDA_MENU_DLSS'] = 'off' }
if (-not $wantFg) { $values['LEONIDA_MENU_FRAMEGEN'] = '0' }
$want = Get-RtLines $values "$env:LM_CONSOLE"
# Frame generation on an RTX 20 or 30 card is AMD's FSR 3 (DLSS's needs an RTX 40 or later). darner.exe's own rows
# give FSR 3 only with DLSS's upscaling (Quality and below); at DLAA (native resolution) it is turned on here, the
# way it was run and measured on an RTX 3090 (3 Dec 2026: 16.9 game frames a second, 31.6 shown, no crash in its
# runs without ray tracing). darner.exe's own FRAME GEN row then reads off.
$dlssFgCard = $card -match 'RTX\s*[4-9]\d{3}'
$fsrAtNative = $false
if ($want['DARNER_MENU_FRAMEGEN'] -match '^[2-6]$') {
    $want['DARNER_MENU_FG_TYPE'] = $(if ($dlssFgCard) { 'auto' } else { 'fsr' })
    if (-not $dlssFgCard -and $want['DARNER_MENU_DLSS'] -eq 'dlaa') { $want['DARNER_MENU_FRAMEGEN'] = '0'; $fsrAtNative = $true }
}
$set = [ordered]@{}
if ("$($D['DARNER_MENU_SETTINGS_VERSION'])" -ne '2') { $set['DARNER_MENU_SETTINGS_VERSION'] = '2' }
# (An earlier version of this file wrote DARNER_MENU_RT, which would hold over F1's own RAY TRACING row.)
if ($D.Contains('DARNER_MENU_RT') -and $D['DARNER_MENU_RT']) { $set['DARNER_MENU_RT'] = '' }
foreach ($k in $want.Keys) {
    if (-not $D.Contains($k) -or "$($S["FROM_$k"])" -ne "$($want[$k])") { $set[$k] = $want[$k] }
}
if ($set.Count) { Write-SettingLines $dFile $set '# Saved by the F1 menu of the ray tracing program; the launcher carries the shared choices to and from leonida-settings.txt.' }
$D = Read-SettingLines $dFile 'DARNER_'
$remember = [ordered]@{}
foreach ($k in $script:RtShared) { if ($D.Contains($k)) { $remember[$k] = $D[$k] } }
foreach ($k in $want.Keys) { $remember["FROM_$k"] = $want[$k] }
$lines = @(foreach ($k in $remember.Keys) { "$k=$($remember[$k])" })
[IO.File]::WriteAllLines($sFile, [string[]]$lines)

$gameFolder = Split-Path -Parent $game
function Games {
    # A game that runs: leonida.exe run ..., darner.exe play ...
    @(Get-CimInstance Win32_Process -Filter "Name='leonida.exe' OR Name='darner.exe'" -ErrorAction SilentlyContinue |
        Where-Object { $_.CommandLine -match '\s(run|play)\s' })
}
function Busy {
    if (Games) { return 'the game is running' }
    # Play.cmd, and any launcher whose file name begins with "Play".
    $launcher = Get-CimInstance Win32_Process -Filter "Name='cmd.exe'" -ErrorAction SilentlyContinue | Where-Object { $_.CommandLine -match '\\Play[^\\]*\.cmd' }
    if ($launcher) { return 'a play launcher is open' }
    foreach ($name in "$env:LM_WAIT_FOR".Split(',') | ForEach-Object { $_.Trim() } | Where-Object { $_ }) {
        if (Get-Process $name -ErrorAction SilentlyContinue) { return "$name is running" }
    }
    ''
}

if ($Preload) {
    Write-Host ''
    Write-Host 'Ray tracing is on: the shaders and pipelines of the ray tracing program (darner.exe) are made ahead.'
    Write-Host 'It runs at low priority. Close this window whenever you like: what is made stays made.'
    Write-Host 'It waits while the game is running.'
    if ($env:LM_WAIT_FOR) { Write-Host "It also waits while these run: $env:LM_WAIT_FOR" }
    while ($true) {
        $why = Busy
        if ($why) { Write-Host "waiting: $why"; while (Busy) { Start-Sleep 20 }; Start-Sleep 20; continue }
        $p = Run-Darner @('preload', "`"$gameFolder`"", '--all') -Low
        $cut = ''
        while (-not $p.HasExited) {
            Start-Sleep 3
            $cut = Busy
            if ($cut) { & taskkill /PID $p.Id /T /F 2>$null | Out-Null; break }
        }
        if ($cut) { Write-Host "round stopped ($cut); what was made stays made"; continue }
        $p.WaitForExit()
        if ($p.ExitCode -eq 0) { Write-Host 'DONE: the ray tracing program has its shaders and pipelines.'; exit 0 }
        Write-Host "stopped: darner.exe preload ended with code $($p.ExitCode)."
        exit 1
    }
}

if (-not $Play) { exit 0 }

# One game at a time: a start that the F1 menu's "SAVE AND RESTART" made can come while the game before it is
# still closing.
$until = (Get-Date).AddSeconds(60)
while ((Games) -and (Get-Date) -lt $until) { Start-Sleep -Milliseconds 500 }
if (Games) { Write-Host 'The game is still running: not started a second time.'; exit 1 }

# A copy of the saves, once, before another program writes them.
$mark = Join-Path $rtHome 'saves-copied.txt'
if ($env:LEONIDA_DATA_DIR -and -not (Test-Path -LiteralPath $mark) -and $env:LM_NO_BACKUP -ne '1') {
    $to = Join-Path $lmHome ("saves-backup\before-ray-tracing-" + (Get-Date -Format 'yyyyMMdd-HHmmss'))
    $copied = 0
    Get-ChildItem -LiteralPath $env:LEONIDA_DATA_DIR -Directory -ErrorAction SilentlyContinue | ForEach-Object {
        $saves = Join-Path $_.FullName 'saves'
        if (Test-Path -LiteralPath $saves) {
            New-Item -ItemType Directory -Force -Path (Join-Path $to $_.Name) | Out-Null
            Copy-Item -LiteralPath $saves -Destination (Join-Path $to "$($_.Name)\saves") -Recurse
            $copied++
        }
    }
    [IO.File]::WriteAllText($mark, "$env:LEONIDA_DATA_DIR`r`n")
    if ($copied) { Write-Host "A copy of your saves was made first, once: $to" }
}

# Old logs go: each run writes a few megabytes.
$logs = Join-Path $rtHome 'logs'
if (Test-Path -LiteralPath $logs) {
    Get-ChildItem -LiteralPath $logs -Filter 'darner-play-*.log' | Sort-Object LastWriteTime -Descending | Select-Object -Skip 5 | Remove-Item -Force -ErrorAction SilentlyContinue
}

# The F1 menu's "SAVE AND RESTART" comes back through Play.cmd with the same game.
$env:DARNER_LAUNCHER = Join-Path $here 'Play.cmd'
$env:DARNER_LAUNCHER_ARGS = "'" + $game.Replace("'", "''") + "'"
foreach ($name in $asked.Keys) { if ($asked[$name] -eq '1') { Set-Item "Env:$name" '1' } }
$arguments = @('play', "`"$game`"", '--dlss', 'off')
if ("$env:LM_CONSOLE" -eq 'series-s') { $arguments += '--series-s' }

# NVIDIA's and AMD's files, fetched once by darner.exe from their makers' GitHub (it checks their signatures).
# What a start asks for decides it, not darner.exe's question at the start (which this window cannot answer).
$D = Read-SettingLines $dFile 'DARNER_'
$dlssNow = "$($D['DARNER_MENU_DLSS'])"
$fgNow = "$($D['DARNER_MENU_FRAMEGEN'])" -match '^[2-6]$' -or $fsrAtNative
if ($dlssNow -and $dlssNow -ne 'off') {
    $nv = Join-Path $rtHome 'nvidia-sdk\Streamline\bin\x64'
    $nvFiles = 'sl.interposer.dll', 'sl.common.dll', 'sl.dlss.dll', 'sl.dlss_g.dll', 'sl.reflex.dll', 'sl.pcl.dll', 'nvngx_dlss.dll', 'nvngx_dlssg.dll'
    if ($nvFiles | Where-Object { -not (Test-Path -LiteralPath (Join-Path $nv $_)) }) {
        Write-Host "DLSS: NVIDIA's files are fetched once from github.com/NVIDIA-RTX/Streamline (NVIDIA's own, under NVIDIA's licences, about 70 MB) ..."
        & $exe get-dlss
    }
}
if ($fgNow -and -not $dlssFgCard) {
    $amd = Join-Path $rtHome 'amd-fidelityfx'
    if ('amd_fidelityfx_loader_dx12.dll', 'amd_fidelityfx_framegeneration_dx12.dll' | Where-Object { -not (Test-Path -LiteralPath (Join-Path $amd $_)) }) {
        Write-Host "Frame generation: AMD's FSR 3 files are fetched once from AMD's GitHub (AMD's own, under AMD's licence, about 30 MB) ..."
        & $exe get-fsr
    }
    if ($fsrAtNative) { $arguments += '--set', 'DARNER_FSR_FRAMEGEN=1', '--set', 'DARNER_FRAMEGEN_X=2' }
}

$what = @()
if ("$($D['DARNER_HW_RT'])" -eq '1') { $what += 'ray tracing on the card' }
if ($dlssNow -and $dlssNow -ne 'off') { $what += "DLSS $dlssNow" }
if ($fgNow) { $what += 'frame generation 2x' }
Write-Host ''
Write-Host "The game is started with Darner, the package's second program: $($what -join ', ')."
Write-Host 'With ray tracing, DLSS and frame generation all off (launcher Settings or F1), the faster Leonida program runs.'
Write-Host ''
$p = Run-Darner $arguments
$p.WaitForExit()
$code = $p.ExitCode
# What was chosen in its F1 menu, for the launcher's settings page and the next start.
try { $null = Sync-RtBack $lmHome "$env:LEONIDA_MENU_FILE" } catch { }
exit $code
