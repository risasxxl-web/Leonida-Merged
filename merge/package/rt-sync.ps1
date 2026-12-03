# Read into menu-settings.ps1 and rt-engine.ps1 (not started by itself).
#
# This package has two programs that run the game. leonida.exe runs it with ray tracing, DLSS and frame generation
# off. With any of the three on, darner.exe runs it (the first lines of rt-engine.ps1 say why). Each has its own F1
# menu and its own file for what is chosen there:
#   leonida.exe   <LM_HOME>\leonida-settings.txt       LEONIDA_... lines (the launcher's Settings page writes it too)
#   darner.exe    <LM_HOME>\rt\darner-settings.txt     DARNER_... lines
# The functions here carry the choices the two menus share from one file to the other, so that a choice made in
# either menu holds whichever program runs next: ray tracing on or off, DLSS, frame generation, the console
# profile, the picture size, the frame rate cap, the fps line and full screen.
# <LM_HOME>\rt\pushed.txt remembers what was carried over last: that tells on which side a choice was changed.

function Read-SettingLines([string]$file, [string]$prefix) {
    $map = [ordered]@{}
    if ($file -and (Test-Path -LiteralPath $file)) {
        foreach ($line in Get-Content -LiteralPath $file) {
            if ($line -match "^\s*($prefix[A-Z0-9_]+)\s*=(.*)$") { $map[$Matches[1]] = $Matches[2].Trim() }
        }
    }
    , $map
}

# Sets the lines named in $changes (name -> value) in $file and leaves every other line as it is.
function Write-SettingLines([string]$file, $changes, [string]$header) {
    $lines = @()
    if (Test-Path -LiteralPath $file) { $lines = @(Get-Content -LiteralPath $file) } elseif ($header) { $lines = @($header) }
    $done = @{}
    $out = New-Object System.Collections.Generic.List[string]
    foreach ($line in $lines) {
        if ($line -match '^\s*([A-Z][A-Z0-9_]+)\s*=') {
            $k = $Matches[1]
            if ($changes.Contains($k)) {
                if (-not $done[$k]) { $done[$k] = $true; $out.Add("$k=$($changes[$k])") }
                continue
            }
        }
        $out.Add($line)
    }
    foreach ($k in $changes.Keys) { if (-not $done[$k]) { $out.Add("$k=$($changes[$k])") } }
    $folder = Split-Path -Parent $file
    if ($folder -and -not (Test-Path -LiteralPath $folder)) { New-Item -ItemType Directory -Force -Path $folder | Out-Null }
    # (UTF-8 without a mark at the start: both programs read the first line as a line.)
    [IO.File]::WriteAllLines($file, [string[]]$out.ToArray())
}

# The DARNER_ lines that say the same as these LEONIDA_ values ($values: name -> value, as the game would get them).
function Get-RtLines($values, [string]$console) {
    $d = [ordered]@{}
    if ($console -eq 'series-x' -or $console -eq 'series-s') { $d['DARNER_MENU_CONSOLE'] = $console }
    if ($console -eq 'series-x') {
        $scale = 1.0
        $text = "$($values['LEONIDA_RENDER_SCALE'])"
        if ($text) { [void][double]::TryParse($text, [Globalization.NumberStyles]::Float, [Globalization.CultureInfo]::InvariantCulture, [ref]$scale) }
        # 1440: the scene at the picture's own 2560x1440. Below 1: the scene at 1920x1080, made larger by the game.
        $d['DARNER_MENU_RES'] = $(if ($scale -gt 0 -and $scale -lt 0.99) { '1080to1440' } else { '1440' })
    }
    $cap = "$($values['LEONIDA_FPS_CAP'])"
    $d['DARNER_MENU_FPS'] = $(if ($cap -match '^[1-9]\d*$') { $cap } elseif ($cap -eq '0') { '1000' } else { '60' })
    # (Only where ours says 1 or 0: without a value each program keeps its own default.)
    foreach ($name in 'FPS_LINE', 'FULLSCREEN') {
        $v = "$($values["LEONIDA_$name"])"
        if ($v -eq '1' -or $v -eq '0') { $d["DARNER_$name"] = $v }
    }
    # Ray tracing on the card's hardware, or none. (F1's RAY TRACING row of darner.exe saves these lines, not
    # DARNER_MENU_RT; 0 also stops it switching ray tracing on by itself.)
    $rt = "$($values['LEONIDA_BVH_BUILDER'])" -eq '1'
    $d['DARNER_HW_RT'] = $(if ($rt) { '1' } else { '0' })
    # DLSS by its mode; frame generation (2x) never with ray tracing: the two together lost the graphics card in 2
    # of 3 runs on an RTX 3090 (3 Dec 2026). Frame generation needs DLSS on: DLAA (native resolution) at least.
    $dlss = "$($values['LEONIDA_MENU_DLSS'])"
    if ($script:DlssModes -notcontains $dlss) { $dlss = 'off' }
    $fg = "$($values['LEONIDA_MENU_FRAMEGEN'])"
    $fgOn = $fg -match '^[2-6]$' -and -not $rt
    if ($fgOn -and $dlss -eq 'off') { $dlss = 'dlaa' }
    $d['DARNER_MENU_DLSS'] = $dlss
    $d['DARNER_MENU_FRAMEGEN'] = $(if ($fgOn) { $fg } else { '0' })
    , $d
}

$script:DlssModes = 'off', 'dlaa', 'quality', 'balanced', 'performance', 'ultraperformance'
$script:RtShared = 'DARNER_HW_RT', 'DARNER_MENU_DLSS', 'DARNER_MENU_FRAMEGEN', 'DARNER_MENU_CONSOLE', 'DARNER_MENU_RES', 'DARNER_MENU_FPS', 'DARNER_FPS_LINE', 'DARNER_FULLSCREEN'

# What was changed in darner.exe's F1 menu since the last carry-over goes into leonida-settings.txt.
# Returns the notes for the player (none: nothing was changed there).
function Sync-RtBack([string]$lmHome, [string]$menuFile) {
    $said = @()
    if (-not $lmHome -or -not $menuFile) { return , $said }
    $dFile = Join-Path $lmHome 'rt\darner-settings.txt'
    $sFile = Join-Path $lmHome 'rt\pushed.txt'
    if (-not (Test-Path -LiteralPath $dFile) -or -not (Test-Path -LiteralPath $sFile)) { return , $said }
    $D = Read-SettingLines $dFile 'DARNER_'
    $S = Read-SettingLines $sFile 'DARNER_'
    $to = [ordered]@{}
    $mark = [ordered]@{}
    foreach ($k in $script:RtShared) {
        if (-not $D.Contains($k) -or "$($D[$k])" -eq "$($S[$k])") { continue }
        $v = "$($D[$k])"
        $mark[$k] = $v
        switch ($k) {
            'DARNER_HW_RT' { $to['LEONIDA_BVH_BUILDER'] = $(if ($v -eq '1') { '1' } else { '' }); $said += "ray tracing $(if ($v -eq '1') { 'on' } else { 'off' })" }
            'DARNER_MENU_DLSS' { if ($script:DlssModes -contains $v) { $to['LEONIDA_MENU_DLSS'] = $v; $said += "DLSS $v" } }
            'DARNER_MENU_FRAMEGEN' { if ($v -match '^\d$') { $to['LEONIDA_MENU_FRAMEGEN'] = $(if ($v -eq '1') { '0' } else { $v }); $said += "frame generation $(if ($v -match '^[2-6]$') { "${v}x" } else { 'off' })" } }
            'DARNER_MENU_CONSOLE' { if ($v -eq 'series-x' -or $v -eq 'series-s') { $to['LEONIDA_MENU_CONSOLE'] = $v; $said += "console $v" } }
            'DARNER_MENU_RES' {
                if ($v -eq '1440') { $to['LEONIDA_RENDER_SCALE'] = '1'; $said += 'picture 1440p' }
                elseif ($v -eq '1080to1440') { $to['LEONIDA_RENDER_SCALE'] = '0.75'; $said += 'picture 1080p made larger' }
            }
            'DARNER_MENU_FPS' {
                if ($v -match '^\d+$') { $to['LEONIDA_FPS_CAP'] = $(if ($v -eq '1000') { '0' } elseif ($v -eq '60') { '' } else { $v }); $said += "frame rate cap $v" }
            }
            'DARNER_FPS_LINE' { $to['LEONIDA_FPS_LINE'] = $v; $said += 'fps line' }
            'DARNER_FULLSCREEN' { $to['LEONIDA_FULLSCREEN'] = $v; $said += 'full screen' }
        }
    }
    if ($mark.Count) { Write-SettingLines $sFile $mark '' }
    if ($to.Count) {
        Write-SettingLines $menuFile $to '# Saved by the F1 menu; play.ps1 applies these after its own settings (an empty value: unset).'
    }
    , $said
}
