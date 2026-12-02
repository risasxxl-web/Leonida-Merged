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
    # Only with a picture size of our own: with the console's own size the game's defaults fit.
    if ($env:LEONIDA_OUTPUT) {
        Write-Host "The game has not written its settings file yet. In this first session its menus can come out too big:"
        Write-Host "leave the game through its own menu once, and the next start sets the menu size (${outW}x$outH)."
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
        }
    } catch {
        Write-Host "The menu size could not be written to $($entry.FullName): $_"
    }
}
exit 0
