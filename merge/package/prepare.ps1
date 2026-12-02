# Run by Play.cmd before the game starts, and by "Prepare only (without starting the game).cmd". It makes, before
# the game runs, what the game would otherwise make while you play (which is what shows as stutter):
#
# 1. Shaders. Every shader of the game is translated into the cache: minutes the first time on a computer,
#    seconds after. They are read from shaders.rpf beside the game's .exe, or from every file of the game's
#    folder if that file is not there.
# 2. Pipelines. The pipelines earlier sessions drew with are made: nothing before the first session, seconds
#    when there is nothing new, minutes after a session in new places, after a new graphics driver, or after
#    the graphics driver's shader cache was emptied.
#
# What it cannot do: which pipelines a place needs is known only once the game has drawn that place on this
# computer. A place seen for the first time still makes its pipelines while you play, once.
#
# This is the precompile step of the original project's scripts/play-nvidia.ps1 (GPL-3.0-or-later), with its
# check of NVIDIA's shader cache files. Added here: the pipelines part is left out, with a line that says so,
# while no session has written the list of pipelines yet (the program ends with an error in that case).
#
#   LM_NO_PREPARE=1 before starting   leaves the whole step out (the game then makes everything while it runs)
#   LM_NO_WARM=1 before starting      leaves the pipelines part out
if ($env:LM_NO_PREPARE -eq '1') { exit 0 }
$leonida = $env:EXE
$game = $env:GAME
if (-not $leonida -or -not $game) { exit 0 }
$gameDir = [IO.Path]::GetDirectoryName($game)
if (-not $gameDir) { exit 0 }
$archive = Join-Path $gameDir 'shaders.rpf'
$whole = -not (Test-Path -LiteralPath $archive)
$from = if ($whole) { $gameDir } else { $archive }
# The cache folder: the variable, else the runtime's standard place.
$cacheRoot = $env:LEONIDA_CACHE_DIR
if (-not $cacheRoot) { $cacheRoot = Join-Path $env:LOCALAPPDATA 'leonida\cache' }
$pipelineDir = Join-Path $cacheRoot 'pipelines'
if ($env:LM_HOME -and (Test-Path -LiteralPath $env:LM_HOME)) { Set-Location -LiteralPath $env:LM_HOME }
# Only what the two commands print themselves (their log goes to the error stream: quiet for these, and no
# redirection of it, which Windows PowerShell 5.1 turns into errors).
$logWas = $env:LEONIDA_LOG; $env:LEONIDA_LOG = 'error'
$ErrorActionPreference = 'Continue'
try {
    Write-Host "Getting the game's shaders ready: minutes the first time on this computer, seconds after ..."
    if ($whole) {
        Write-Host "  shaders.rpf is not beside the game's .exe: every file in $gameDir"
        Write-Host '  is searched for shaders instead, at every start, which takes longer.'
    }
    & $leonida shaders $from | Where-Object { $_ -match 'shaders in the cache|do not translate' } |
        ForEach-Object { Write-Host "  $_" }
    if ($LASTEXITCODE) {
        Write-Host "  That step ended with an error (code $LASTEXITCODE): the game translates what is missing while it runs."
    }
    if ($env:LM_NO_WARM -eq '1') {
        # Left out on request.
    } elseif (-not (Test-Path -LiteralPath (Join-Path $pipelineDir 'known-pipelines.bin'))) {
        Write-Host 'Pipelines: none are known on this computer yet (the game has not run here with this build).'
        Write-Host '  In the first session they are made while you play, which shows as stutter. From the next'
        Write-Host '  start on, the ones a session drew with are made here, before the game starts.'
    } else {
        Write-Host 'Making the pipelines earlier sessions drew with: seconds when nothing is new, minutes after new places ...'
        # The driver keeps what these processes compile in its own files, of at most its "Shader Cache Size" each
        # (4 GB unless raised). A full one keeps nothing new: every start then compiles in the game again.
        # Which files are this game's is told by which ones the precompile touches.
        $dxCache = Join-Path $env:LOCALAPPDATA 'NVIDIA\DXCache'
        $dxBefore = @{}
        Get-ChildItem $dxCache -Filter '*.nvph' -ErrorAction SilentlyContinue | ForEach-Object { $dxBefore[$_.Name] = $_.LastWriteTimeUtc }
        # The pipelines made before are not made again (warm-done.txt), so a driver cache emptied since (by hand,
        # or a full one moved aside) would leave them all to be compiled in the game. The files the last
        # precompile wrote are noted with their sizes; if one of them is gone, or smaller than it was, every
        # pipeline is made again. (Gone alone does not tell it: the driver makes a file of that name anew, small.)
        $dxNoted = Join-Path $pipelineDir 'driver-cache-files.txt'
        $warmArgs = @('warm', '--used')
        $gone = @()
        if (Test-Path -LiteralPath $dxNoted) {
            # Lines are "<file>" or "<file> <bytes>".
            $gone = @(Get-Content -LiteralPath $dxNoted | Where-Object { $_ } | Where-Object {
                    $name, $bytes = $_ -split ' ', 2
                    $file = Get-Item -LiteralPath (Join-Path $dxCache $name) -ErrorAction SilentlyContinue
                    -not $file -or ($bytes -and $file.Length -lt [int64]$bytes)
                } | ForEach-Object { ($_ -split ' ', 2)[0] })
            if ($gone.Count) {
                Write-Host "  NVIDIA's shader cache for this game was emptied ($($gone -join ', ')): its pipelines are made again (minutes)."
                $warmArgs += '--again'
            }
        }
        & $leonida @warmArgs | Where-Object { $_ -match 'pipelines known|^\d+ of |made in|pipeline library' } |
            ForEach-Object { Write-Host "  $_" }
        if ($LASTEXITCODE) {
            Write-Host "  That step ended with an error (code $LASTEXITCODE): the game makes what is missing while it runs."
        }
        # The files this precompile wrote, at their sizes now, and those noted before that it left alone. After
        # pipelines made again, the old note goes.
        $noted = [ordered]@{}
        if (-not $gone.Count -and (Test-Path -LiteralPath $dxNoted)) {
            Get-Content -LiteralPath $dxNoted | Where-Object { $_ } | ForEach-Object { $name, $bytes = $_ -split ' ', 2; $noted[$name] = $bytes }
        }
        Get-ChildItem $dxCache -Filter '*.nvph' -ErrorAction SilentlyContinue | Where-Object { $dxBefore[$_.Name] -ne $_.LastWriteTimeUtc } |
            ForEach-Object { $noted[$_.Name] = $_.Length }
        if ($noted.Count) {
            $noted.GetEnumerator() | ForEach-Object { "$($_.Key) $($_.Value)".TrimEnd() } | Set-Content -LiteralPath $dxNoted -Encoding ascii
        } elseif ($gone.Count) {
            # Added here: made again, and the driver wrote none of its files (its cache is off, or kept somewhere
            # else now). Without this the old note would have every later start make all of them again.
            Remove-Item -LiteralPath $dxNoted -ErrorAction SilentlyContinue
        }
        $dxFull = @(Get-ChildItem $dxCache -Filter '*.nvph' -ErrorAction SilentlyContinue | Where-Object {
                $_.Length -ge 4GB -and $dxBefore[$_.Name] -ne $_.LastWriteTimeUtc })
        if ($dxFull.Count) {
            Write-Host "  NVIDIA's shader cache for this game is full ($($dxFull[0].FullName), 4 GB): what was made just now"
            Write-Host '  is not kept, and the game will make it again while it runs. Set "Shader Cache Size" to Unlimited in the'
            Write-Host '  NVIDIA Control Panel (Manage 3D settings), or delete that file while the game is closed.'
        }
    }
} catch {
    Write-Host "  The preparing step stopped ($_): the game makes what is missing while it runs."
} finally {
    if ($null -eq $logWas) { Remove-Item Env:LEONIDA_LOG -ErrorAction SilentlyContinue } else { $env:LEONIDA_LOG = $logWas }
}
exit 0
