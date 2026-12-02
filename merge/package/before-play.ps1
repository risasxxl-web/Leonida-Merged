# Run by Play.cmd just before the game starts. It works on the folder the saves are in (LEONIDA_DATA_DIR, which
# _env.cmd has chosen and printed) and does two things.
#
# 1. A copy of your saves, once. When that folder belongs to another build (found by itself, or named in
#    saves-path.txt), its saves are copied to <LM_HOME>\saves-backup\<date-time> the first time this package
#    uses it. This build then reads and writes the saves where they are; the copy is the way back.
#    LM_NO_BACKUP=1 before starting leaves the copy out.
#
# 2. The size of the game's menus. The game lays out its menus for the size written in its own settings file
#    (storage\settings\settings.xml in its folder there). When the picture has another size the menus come out
#    too big or too small, so the picture's size is written into the two blocks that hold it. The first file is
#    kept beside it as settings.xml.original. This step is taken from the original project's
#    scripts/play-nvidia.ps1 (GPL-3.0-or-later), which does it for LEONIDA_OUTPUT. Added here: without
#    LEONIDA_OUTPUT the console profile's own picture size is written (Series S 1920x1080, Series X 3840x2160),
#    so that a file changed by an earlier start with another size is put right again. That part is not tested.
#    Also added here: the game does NOT write its settings file when it is quit with Alt+F4 (measured), so a PC
#    can be without one for good. Where the saves folder has none, a copy of the one another build's folder on
#    this computer has (same console profile) is put in; else a small file with only the menu size is written
#    (LM_NO_SETTINGS_MAKE=1: not; the player is then told, exit code 3, and Play.cmd waits for a key). Every
#    start prints one line that says what was done about the menu size.
#    LM_KEEP_MENU_SIZE=1 before starting leaves the file alone.
$ErrorActionPreference = 'Stop'
$data = $env:LEONIDA_DATA_DIR
if (-not $data -or -not (Test-Path -LiteralPath $data)) { exit 0 }

if ($env:LM_DATA_FOREIGN -eq '1' -and $env:LM_NO_BACKUP -ne '1' -and $env:LM_HOME) {
    try {
        $root = Join-Path $env:LM_HOME 'saves-backup'
        $list = Join-Path $root 'backed-up.txt'
        $done = @()
        if (Test-Path -LiteralPath $list) { $done = @(Get-Content -LiteralPath $list) }
        if ($done -notcontains $data) {
            $to = Join-Path $root (Get-Date -Format 'yyyyMMdd-HHmmss')
            $copied = 0
            Get-ChildItem -LiteralPath $data -Directory | ForEach-Object {
                $saves = Join-Path $_.FullName 'saves'
                if (Test-Path -LiteralPath $saves) {
                    $gameFolder = Join-Path $to $_.Name
                    New-Item -ItemType Directory -Force -Path $gameFolder | Out-Null
                    Copy-Item -LiteralPath $saves -Destination (Join-Path $gameFolder 'saves') -Recurse
                    $copied++
                }
            }
            New-Item -ItemType Directory -Force -Path $root | Out-Null
            Add-Content -LiteralPath $list -Value $data
            if ($copied) { Write-Host "A copy of your saves was made first, once: $to" }
        }
    } catch {
        Write-Host "The copy of your saves could not be made: $_"
        Write-Host 'Nothing was started. To start without the copy, set LM_NO_BACKUP=1 first.'
        exit 1
    }
}

if ($env:LM_KEEP_MENU_SIZE -eq '1') { exit 0 }
$size = $null
if ("$env:LEONIDA_OUTPUT" -match '^(\d+)x(\d+)$') { $size = @($Matches[1], $Matches[2]) }
elseif ($env:LM_CONSOLE -eq 'series-s') { $size = @('1920', '1080') }
elseif ($env:LM_CONSOLE -eq 'series-x') { $size = @('3840', '2160') }
if (-not $size) { exit 0 }
$outW = $size[0]; $outH = $size[1]
$files = @(Get-ChildItem (Join-Path $data '*\storage\settings\settings.xml') -ErrorAction SilentlyContinue)
if (-not $files.Count) {
    # The game does not write its settings file when it is quit with Alt+F4 (measured 2 Dec 2026), so a PC can be
    # without one for good. If another build's folder on this computer has the file, a copy of it is put in;
    # else a small one with only the menu size is written further down.
    $here = [IO.Path]::GetFullPath($data).TrimEnd('\')
    foreach ($place in 'leonida\data', 'victory\data', 'leonida-merged\data') {
        if ($files.Count -or -not $env:LOCALAPPDATA) { continue }
        $place = Join-Path $env:LOCALAPPDATA $place
        if (-not (Test-Path -LiteralPath $place) -or [IO.Path]::GetFullPath($place).TrimEnd('\') -ieq $here) { continue }
        $found = @(Get-ChildItem (Join-Path $place '*\storage\settings\settings.xml') -ErrorAction SilentlyContinue) | Select-Object -First 1
        if (-not $found) { continue }
        # Only a file the game wrote on the same console profile: the file holds that profile's graphics
        # settings too, and what a Series X file does to a Series S run is not known.
        $profileName = if ($env:LM_CONSOLE -eq 'series-s') { 'Series S' } else { 'Series X' }
        $written = ''
        try { $written = [IO.File]::ReadAllText($found.FullName) } catch { }
        if ($written -notmatch "<videoCardDescription>[^<]*$profileName") { continue }
        try {
            # <place>\<the game's folder>\storage\settings\settings.xml: the same folder name is used here.
            $to = Join-Path $data (Join-Path $found.Directory.Parent.Parent.Name 'storage\settings')
            New-Item -ItemType Directory -Force -Path $to | Out-Null
            Copy-Item -LiteralPath $found.FullName -Destination (Join-Path $to 'settings.xml')
            Write-Host "Menu size: the game had no settings file in this saves folder yet. A copy of the one in $place was put in."
            $files = @(Get-ChildItem (Join-Path $data '*\storage\settings\settings.xml') -ErrorAction SilentlyContinue)
        } catch {
            Write-Host "Menu size: the game's settings file could not be copied from ${place}: $_"
        }
    }
}
if (-not $files.Count) {
    # With the Series X profile's own 3840x2160 picture the game's defaults fit.
    if (-not ($env:LEONIDA_OUTPUT -or $env:LM_CONSOLE -eq 'series-s')) { exit 0 }
    # Measured on 2 December 2026: the game does NOT write this file when it is quit with Alt+F4 (a file it had
    # kept its time through an Alt+F4 quit, and a PC without one still had none after one). So a PC that never had
    # the file never gets one, and the menus stay laid out for 3840x2160 ("all GUI/Menu are too big"). A small
    # file with only the menu size is written instead: the game started with one (Series S profile, 1920x1080)
    # and its menus came out the size of the picture. LM_NO_SETTINGS_MAKE=1 leaves it out.
    $games = @(Get-ChildItem -LiteralPath $data -Directory -ErrorAction SilentlyContinue | Where-Object {
            (Test-Path -LiteralPath (Join-Path $_.FullName 'storage')) -or (Test-Path -LiteralPath (Join-Path $_.FullName 'saves')) })
    # The very first start on a PC: the game has no folder here yet. The runtime names it after the title's ID
    # (its window prints "title 7952987A, storage ...\7952987A/storage"; LM_TITLE_ID names another), so it is
    # made now and the file put in, and the menus are right from the first start (before, the player had to quit
    # with Alt+F4 and start again).
    if (-not $games.Count -and $env:LM_NO_SETTINGS_MAKE -ne '1') {
        $id = if ($env:LM_TITLE_ID -match '^[0-9A-Fa-f]{8}$') { $env:LM_TITLE_ID } else { '7952987A' }
        try { $games = @(New-Item -ItemType Directory -Force -Path (Join-Path $data "$id\storage")) | ForEach-Object { $_.Parent } } catch { $games = @() }
    }
    if ($env:LM_NO_SETTINGS_MAKE -eq '1' -or -not $games.Count) {
        Write-Host ''
        Write-Host 'MENU SIZE: the game has no settings file on this computer yet, so in THIS session its menus can be too big.'
        if (-not $games.Count) {
            Write-Host '  The game makes its folder on this computer the first time it runs. Quit it with Alt+F4 and start'
            Write-Host "  again: the launcher then writes the menu size (${outW}x$outH) before every start."
        }
        Write-Host ''
        # 3 tells Play.cmd to wait for a key, so that this is read before the game covers the screen.
        exit 3
    }
    $made = @"
<?xml version="1.0" encoding="UTF-8"?>

<rage__fwSystemSettingsCollection>
  <versionMajor value="6" />
  <versionMinor value="0" />
  <video>
    <versionMajor value="6" />
    <versionMinor value="0" />
    <uiResolution>
      <width value="$outW" />
      <height value="$outH" />
    </uiResolution>
    <resolutionFullscreen>
      <width value="$outW" />
      <height value="$outH" />
    </resolutionFullscreen>
  </video>
</rage__fwSystemSettingsCollection>
"@
    foreach ($g in $games) {
        try {
            $to = Join-Path $g.FullName 'storage\settings'
            New-Item -ItemType Directory -Force -Path $to | Out-Null
            [IO.File]::WriteAllText((Join-Path $to 'settings.xml'), ($made -replace "`r?`n", "`r`n"), (New-Object Text.UTF8Encoding $false))
            Write-Host "Menu size: the game had no settings file here (it does not write one when quit with Alt+F4). A small one with only the menu size (${outW}x$outH) was written: $to\settings.xml"
        } catch {
            Write-Host "Menu size: a settings file could not be written to ${to}: $_"
        }
    }
    $files = @(Get-ChildItem (Join-Path $data '*\storage\settings\settings.xml') -ErrorAction SilentlyContinue)
    if (-not $files.Count) { exit 0 }
}
foreach ($entry in $files) {
    try {
        $file = $entry.FullName
        $text = [IO.File]::ReadAllText($file)
        $new = $text
        foreach ($block in 'uiResolution', 'resolutionFullscreen') {
            $new = [regex]::Replace($new, "(<$block>\s*<width value=`")[^`"]*(`" />\s*<height value=`")[^`"]*(`" />)", "`${1}$outW`${2}$outH`${3}")
        }
        if ($new -ne $text) {
            if (-not (Test-Path -LiteralPath "$file.original")) { Copy-Item -LiteralPath $file -Destination "$file.original" }
            [IO.File]::WriteAllText($file, $new, (New-Object Text.UTF8Encoding $false))
            Write-Host "Menu size: ${outW}x$outH written to the game's settings (the first file is kept as $file.original)."
        } elseif ($text -match "<uiResolution>\s*<width value=`"$outW`" />\s*<height value=`"$outH`" />") {
            Write-Host "Menu size: the game's settings already say ${outW}x$outH ($file)."
        } else {
            Write-Host "Menu size: NOT set. The game's settings file has no menu-size entry this launcher knows ($file)."
        }
    } catch {
        Write-Host "The menu size could not be written to $($entry.FullName): $_"
    }
}
exit 0
