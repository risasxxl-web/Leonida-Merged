# Run by _env.cmd. What the F1 menu saved goes over the settings file's values, at every start.
#
# The F1 menu in the game does not change most settings while the game runs: it writes them to a file
# (LEONIDA_MENU_FILE, leonida-settings.txt) and expects the start script to apply that file at the next start.
# Earlier downloads of this package never did, so nothing chosen in F1 was kept. This is that step, taken from the
# original project's scripts/play-nvidia.ps1 (GPL-3.0-or-later; "What the F1 menu saved ... over the settings
# above. An empty value unsets one.") together with the checks that follow it there.
#
# It prints NAME=VALUE lines (NAME= for "unset"); _env.cmd sets them. Notes for the player go to the window.
# LM_NO_MENU_FILE=1 before starting leaves the saved choices out for one start.
$ErrorActionPreference = 'Stop'
function Say($text) { [Console]::Error.WriteLine($text) }
$console = "$env:LM_CONSOLE"
$set = [ordered]@{}
function Now($name) { if ($set.Contains($name)) { "$($set[$name])" } else { "$([Environment]::GetEnvironmentVariable($name))" } }
function Drop($name) { if (Now $name) { $set[$name] = '' } }

$file = $env:LEONIDA_MENU_FILE
# With ray tracing on, another program of this package runs the game (rt-engine.ps1 says why), with its own F1 menu
# and its own file. What was chosen there since the last start goes into the menu file first (rt-sync.ps1), so
# that it holds whichever program runs next: switching ray tracing off there brings leonida.exe back.
$rtSync = Join-Path $PSScriptRoot 'rt-sync.ps1'
if ($env:LM_NO_MENU_FILE -ne '1' -and $file -and $env:LM_HOME -and (Test-Path -LiteralPath $rtSync)) {
    try {
        . $rtSync
        $carried = Sync-RtBack $env:LM_HOME $file
        if ($carried.Count) { Say "Chosen in the ray tracing program's F1 menu, carried over: $($carried -join ', ')" }
    } catch {
        Say "The choices saved by the ray tracing program could not be carried over: $_"
    }
}
$saved = @()
if ($env:LM_NO_MENU_FILE -ne '1' -and $file -and (Test-Path -LiteralPath $file)) {
    # Where the files are, and how the menu starts the game again, are the launcher's to set, not the menu file's.
    $never = 'LEONIDA_CONFIG', 'LEONIDA_GAME_DIR', 'LEONIDA_CACHE_DIR', 'LEONIDA_DATA_DIR', 'LEONIDA_MENU_FILE', 'LEONIDA_MENU_PLAY', 'LEONIDA_MENU_ARGS'
    foreach ($line in Get-Content -LiteralPath $file) {
        if ($line -notmatch '^\s*(LEONIDA_[A-Z0-9_]+)\s*=(.*)$') { continue }
        $k = $Matches[1]; $v = $Matches[2].Trim()
        if ($never -contains $k) { continue }
        # (A value this window could not take as it is: none of the menu's own values has such a character.)
        if ($v -match '["%!^&|<>]') { Say "F1 menu: the saved value of $k is left out (it has a character this launcher cannot pass on)."; continue }
        if ($k -eq 'LEONIDA_MENU_CONSOLE') {
            if ($v -eq 'series-x' -or $v -eq 'series-s') { $console = $v; $saved += "console $v" }
            continue
        }
        $set[$k] = $v
        $saved += $(if ($v) { "$k=$v" } else { "$k unset" })
    }
}

# The checks the original script makes after the menu's values. This package's leonida.exe is built without DLSS
# and without NVIDIA's Streamline, so the two choices that need them fall back as they do there.
if ((Now 'LEONIDA_UPSCALE') -eq 'dlss') {
    if ($console -eq 'series-x') {
        Drop 'LEONIDA_UPSCALE'
        Say "F1 menu: DLSS is not in this build. The game's own upscaler is used."
    } else {
        $set['LEONIDA_UPSCALE'] = 'stretch'
        Say 'F1 menu: DLSS is not in this build. The picture is stretched instead.'
    }
}
if (Now 'LEONIDA_FRAME_GEN') {
    Drop 'LEONIDA_FRAME_GEN'
    Say "F1 menu: DLSS frame generation needs NVIDIA's Streamline files, which this build does not have: left off."
}
# (3 Dec 2026) FSR 3 FRAME GEN chosen in leonida.exe's F1 menu: this package runs frame generation with darner.exe
# (rt-engine.ps1), which fetches AMD's files itself. It is passed on as the launcher's frame generation choice, unless
# the launcher's Settings page set one.
if ((Now 'LEONIDA_FSR_FRAMEGEN') -eq '1' -and -not (Now 'LEONIDA_MENU_FRAMEGEN') -and (Test-Path -LiteralPath (Join-Path $PSScriptRoot 'darner.exe'))) {
    $set['LEONIDA_MENU_FRAMEGEN'] = '2'
    Say 'F1 menu: FSR 3 FRAME GEN is on: the game runs with Darner, the package program that has frame generation.'
}
if ((Now 'LEONIDA_FSR_FRAMEGEN') -eq '1') {
    $fsrDir = Now 'LEONIDA_FIDELITYFX_DIR'
    if (-not $fsrDir) { $fsrDir = Join-Path $PSScriptRoot 'amd-sdk\FidelityFX\bin' }
    $missing = 'amd_fidelityfx_loader_dx12.dll', 'amd_fidelityfx_framegeneration_dx12.dll' | Where-Object { -not (Test-Path -LiteralPath (Join-Path $fsrDir $_)) }
    if ($missing) {
        Say "F1 menu: FSR 3 frame generation needs AMD's amd_fidelityfx_loader_dx12.dll and amd_fidelityfx_framegeneration_dx12.dll"
        Say "  in $fsrDir (the FidelityFX SDK's bin folder, from AMD's GitHub): left off."
        Drop 'LEONIDA_FSR_FRAMEGEN'
    } elseif ((Now 'LEONIDA_BVH_BUILDER') -eq '1' -and (Now 'LEONIDA_FG_WITH_RT') -ne '1') {
        Say 'F1 menu: ray tracing is on: FSR 3 frame generation is left off.'
        Drop 'LEONIDA_FSR_FRAMEGEN'
    } else {
        $set['LEONIDA_FIDELITYFX_DIR'] = $fsrDir
        if (-not (Now 'LEONIDA_TEXTURE_ROOM_PERCENT')) { $set['LEONIDA_TEXTURE_ROOM_PERCENT'] = '80' }
    }
}
if ($console -eq 'series-s') {
    # (2 Dec 2026, measured) LEONIDA_OUTPUT (the Series X settings files' 2560x1440) patches the title's output mode
    # table and the memory it reserves for the Series X picture. With the Series S profile the title stops at one
    # of its own checks while it starts (int3 at image+0x2219650, "Game Init"): a player switched CONSOLE to SERIES S
    # in F1 and every start crashed. Without it the same start ran into the world. Left out with Series S.
    foreach ($k in 'LEONIDA_OUTPUT', 'LEONIDA_OUTPUT_1440') {
        if (Now $k) {
            Drop $k
            Say "F1 menu: $k is for the Series X profile; with Series S it is left out (the game stops at start with it)."
        }
    }
    # (3 Dec 2026, measured with the laptop's settings) The same check stops the game when the render scale is more
    # than the title's Series S picture is made for: 0.75, 0.8, 0.9 and 1 stopped it 6 s after the start, 0.7 and
    # 0.6667 ran. A player's laptop had "1 = NATIVE" saved and every start crashed.
    # Series X takes 1. With Series S anything above 0.7 is started at 0.7.
    foreach ($k in 'LEONIDA_RENDER_SCALE', 'LEONIDA_RENDER_SCALE_MIN') {
        $text = Now $k
        $value = 0.0
        if ($text -and [double]::TryParse($text, [Globalization.NumberStyles]::Float, [Globalization.CultureInfo]::InvariantCulture, [ref]$value) -and $value -gt 0.7) {
            $set[$k] = '0.7'
            Say "Render scale ${text}: the Series S profile stops the game at start above 0.7, so 0.7 is used."
        }
    }
}
if ($console -eq 'series-x') {
    # (2 Dec 2026) The original script turns this on as an experimental path ("the world is not lit on this path
    # yet"); with ray tracing on as well the game stayed on its loading picture. Left off here; the F1 menu of
    # this build no longer offers it with the Series X profile.
    if ((Now 'LEONIDA_UPSCALE') -eq 'stretch') {
        Drop 'LEONIDA_UPSCALE'
        Say 'F1 menu: STRETCH does not work with the Series X profile (the picture stays dark or on the loading screen): left off.'
    }
    Drop 'LEONIDA_FSR_UPSCALER'
}

# (2 Dec 2026: this line used to list the file's values before the checks above, so a dropped DLSS choice read as
# applied.) What the game is started with, after the checks:
if ($saved.Count) {
    $applied = @(foreach ($k in $set.Keys) { if ("$($set[$k])") { "$k=$($set[$k])" } else { "$k unset" } })
    if ($console -ne "$env:LM_CONSOLE") { $applied += "console $console" }
    Say "Settings saved in the F1 menu, as the game gets them: $($applied -join ', ')"
}
foreach ($k in $set.Keys) {
    if ("$($set[$k])" -ne "$([Environment]::GetEnvironmentVariable($k))") { Write-Output "$k=$($set[$k])" }
}
if ($console -and $console -ne "$env:LM_CONSOLE") { Write-Output "LM_CONSOLE=$console" }
exit 0
