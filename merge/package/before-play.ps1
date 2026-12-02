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
#    Also added here: the game writes its settings file only when it is quit properly (Alt+F4, or its own window
#    closed). Where the saves folder has none yet, a copy of the one another build's folder on this computer
#    has is put in; where there is none anywhere, the player is told how to get one (exit code 3: Play.cmd then
#    waits for a key). Every start prints one line that says what was done about the menu size.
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
    # The game writes its settings file only when it is quit properly (Alt+F4, or its own window closed): a
    # game that was only ever cut off (this launcher's window closed) never wrote one, and then there is nothing
    # to write the size into. If another build's folder on this computer has the file, a copy of it is put in.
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
    # With the Series X profile's own 3840x2160 picture the game's defaults fit; otherwise the player is told.
    if ($env:LEONIDA_OUTPUT -or $env:LM_CONSOLE -eq 'series-s') {
        Write-Host ''
        Write-Host 'MENU SIZE: the game has no settings file on this computer yet, so in THIS session its menus can be too big.'
        Write-Host '  The game writes that file when you quit it properly: press Alt+F4 in the game (do not close this window).'
        Write-Host "  Then start again: from then on the menu size (${outW}x$outH) is set before every start."
        Write-Host ''
        # 3 tells Play.cmd to wait for a key, so that this is read before the game covers the screen.
        exit 3
    }
    exit 0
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
