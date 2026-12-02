# Starts the built Sol.exe on Windows and checks it (CI's smoke_windows job):
#   ./tools/windows_smoke.ps1 -Exe exe/Sol.exe -Icon game/assets/icon.ico -Version 1.3.N.0
#   ./tools/windows_smoke.ps1 -Exe exe/Sol.exe -Windowed     (logged only)
# Checks the fingerprint, the file details and the icon, then runs
# `Sol.exe [--headless] -- --smoke-exit`: the game loads, logs the screen,
# DPI and scale, saves to %APPDATA%\Sol and quits (game/scripts/exe_smoke.gd).
# Passes only on exit code 0 with "SMOKE OK" in %APPDATA%\Sol\smoke.txt and
# no script errors in the log. Never run by players.
#   ./tools/windows_smoke.ps1 -Exe exe/Sol.exe -SelfUpdate
# proves the in-place update on real Windows, twice, in a folder with a space
# in its name: Sol.exe copied as "Sol 1.0.0.exe" (or as Sol.exe itself) with
# another copy planted as "Sol.exe.new". `-- --smoke-selfupdate` is the
# Restart click (the file's SHA-256 is checked, the helper in %APPDATA%\Sol
# checks it again and swaps, then the new Sol.exe starts with
# --smoke-relaunched and writes %APPDATA%\Sol\relaunched.txt). Closing Sol
# never swaps (only a click does). Afterwards Sol.exe must be the planted
# file, and "Sol 1.0.0.exe", Sol.exe.new, Sol.exe.old and the helper gone.
# The --smoke-* flags only work where GITHUB_ACTIONS=true (GitHub's runners).
param(
    [Parameter(Mandatory = $true)][string]$Exe,
    [string]$Icon = "",
    [string]$Version = "",
    [switch]$Windowed,
    [switch]$SelfUpdate,
    [int]$TimeoutSec = 120
)
$ErrorActionPreference = "Stop"
$Exe = (Resolve-Path $Exe).Path
$dir = Join-Path $env:APPDATA "Sol"
$fail = @()

if ($SelfUpdate) {
    $want = (Get-FileHash $Exe -Algorithm SHA256).Hash
    $marker = Join-Path $dir "relaunched.txt"
    # The planted Sol.exe.new carries this date, so the Sol.exe left
    # afterwards is known to be that file (a move keeps the date).
    $stamp = Get-Date -Year 2001 -Month 2 -Day 3 -Hour 4 -Minute 5 -Second 6 -Millisecond 0
    $runs = @(
        @{ Mode = "selfupdate"; Name = "Sol 1.0.0.exe" },    # Restart from an odd-named copy
        @{ Mode = "selfupdate"; Name = "Sol.exe" }           # the everyday case: Sol.exe replaces itself
    )
    $n = 0
    foreach ($run in $runs) {
        $n++
        $mode = $run.Mode
        Write-Host "==== $mode from '$($run.Name)'"
        $work = Join-Path $env:RUNNER_TEMP "sol swap $n"
        Remove-Item -LiteralPath $work -Recurse -Force -ErrorAction SilentlyContinue
        New-Item -ItemType Directory -Path $work | Out-Null
        $oldExe = Join-Path $work $run.Name
        $newExe = Join-Path $work "Sol.exe"
        $helper = Join-Path $dir "Sol-update.ps1"   # the helper lives in the save folder
        $planted = Join-Path $work "Sol.exe.new"
        Copy-Item -LiteralPath $Exe -Destination $oldExe
        Copy-Item -LiteralPath $Exe -Destination $planted
        (Get-Item -LiteralPath $planted).LastWriteTime = $stamp
        Remove-Item -LiteralPath $marker -Force -ErrorAction SilentlyContinue
        $p = Start-Process -FilePath $oldExe -ArgumentList @("--headless", "--", "--smoke-$mode") -PassThru
        $null = $p.Handle
        if (-not $p.WaitForExit($TimeoutSec * 1000)) {
            $p.Kill()
            $fail += "${mode}: Sol 1.0.0.exe did not quit within $TimeoutSec s"
        } elseif ($p.ExitCode -ne 0) {
            $fail += "${mode}: exit code $($p.ExitCode)"
        }
        # The helper runs once the game has gone: give it time to finish.
        $deadline = (Get-Date).AddSeconds(90)
        while ((Get-Date) -lt $deadline) {
            $done = (Test-Path -LiteralPath $newExe) -and -not (Test-Path -LiteralPath $helper) -and -not (Test-Path -LiteralPath $planted)
            if ($mode -eq "selfupdate") { $done = $done -and (Test-Path -LiteralPath $marker) }
            if ($done) { break }
            Start-Sleep -Milliseconds 500
        }
        Start-Sleep -Seconds 3   # a restart that shouldn't happen would show by now
        Write-Host "Folder now:"
        Get-ChildItem -LiteralPath $work | ForEach-Object { Write-Host "  $($_.Name)" }
        if (-not (Test-Path -LiteralPath $newExe)) { $fail += "${mode}: no Sol.exe after the swap" }
        elseif ((Get-FileHash -LiteralPath $newExe -Algorithm SHA256).Hash -ne $want -or (Get-Item -LiteralPath $newExe).LastWriteTime -ne $stamp) {
            $fail += "${mode}: Sol.exe is not the new file"
        }
        if (Test-Path -LiteralPath $helper) { $fail += "${mode}: the helper is still in $dir" }
        foreach ($gone in @("Sol 1.0.0.exe", "Sol.exe.new", "Sol.exe.old", "Sol-update.ps1")) {
            if (Test-Path -LiteralPath (Join-Path $work $gone)) { $fail += "${mode}: '$gone' is still there" }
        }
        if ($mode -eq "selfupdate") {
            if (-not (Test-Path -LiteralPath $marker)) {
                $fail += "selfupdate: the new Sol.exe did not start (no relaunched.txt)"
            } else {
                $m = (Get-Content -LiteralPath $marker -Raw).Trim()
                Write-Host "Marker: $m"
                if (-not $m.StartsWith("RELAUNCHED") -or -not ($m -replace '/', '\').EndsWith("\Sol.exe")) {
                    $fail += "selfupdate: the game that started is not Sol.exe ($m)"
                }
            }
        }
        $gameLog = Join-Path $dir "logs\game.log"
        if (Test-Path $gameLog) {
            Write-Host "---- $gameLog"
            Get-Content $gameLog -Tail 30 | ForEach-Object { Write-Host $_ }
        }
        # Wait for any copy still running from the folder, then tidy it.
        $t = (Get-Date).AddSeconds(30)
        while ((Get-Process -Name "Sol*" -ErrorAction SilentlyContinue | Where-Object { $_.Path -and $_.Path.StartsWith($work) }) -and (Get-Date) -lt $t) {
            Start-Sleep -Milliseconds 500
        }
        Remove-Item -LiteralPath $work -Recurse -Force -ErrorAction SilentlyContinue
    }
    if ($fail.Count -gt 0) {
        $fail | ForEach-Object { Write-Host "::error::$_" }
        exit 1
    }
    Write-Host "Sol.exe swapped itself in place on Restart, checked, with the new one started."
    exit 0
}

# Fingerprint from the build job.
$sumFile = "$Exe.sha256"
if (Test-Path $sumFile) {
    $want = ((Get-Content $sumFile -Raw).Trim() -split '\s+')[0].ToLower()
    $got = (Get-FileHash $Exe -Algorithm SHA256).Hash.ToLower()
    Write-Host "SHA-256 $got"
    if ($want -ne $got) { $fail += "SHA-256 does not match Sol.exe.sha256" }
}

# File details (set by rcedit at export).
$vi = (Get-Item $Exe).VersionInfo
Write-Host ("Details: product '{0}', company '{1}', description '{2}', file version '{3}', product version '{4}'" -f `
    $vi.ProductName, $vi.CompanyName, $vi.FileDescription, $vi.FileVersion, $vi.ProductVersion)
if (-not $Windowed) {
    if ($vi.ProductName -ne "Sol") { $fail += "product name is '$($vi.ProductName)', not 'Sol'" }
    if ($vi.CompanyName -ne "Red Sun Holdings") { $fail += "company is '$($vi.CompanyName)'" }
    if ($Version -ne "" -and $vi.FileVersion -ne $Version) { $fail += "file version is '$($vi.FileVersion)', not '$Version'" }
}

# Icon: every picture in icon.ico must be inside the exe (rcedit copies them as they are).
if ($Icon -ne "" -and -not $Windowed) {
    $latin = [System.Text.Encoding]::GetEncoding(28591)
    $exeText = $latin.GetString([System.IO.File]::ReadAllBytes($Exe))
    $ico = [System.IO.File]::ReadAllBytes((Resolve-Path $Icon).Path)
    $count = [BitConverter]::ToUInt16($ico, 4)
    $missing = 0
    for ($i = 0; $i -lt $count; $i++) {
        $e = 6 + 16 * $i
        $size = [BitConverter]::ToInt32($ico, $e + 8)
        $offset = [BitConverter]::ToInt32($ico, $e + 12)
        $img = $latin.GetString($ico, $offset, $size)
        if ($exeText.IndexOf($img, [StringComparison]::Ordinal) -lt 0) { $missing++ }
    }
    Write-Host "Icon: $($count - $missing) of $count sizes inside Sol.exe"
    if ($missing -gt 0) { $fail += "the app icon is not set ($missing of $count sizes missing)" }
}

# Start it.
Remove-Item -Force -ErrorAction SilentlyContinue (Join-Path $dir "smoke.txt")
$gameArgs = @("--", "--smoke-exit")
if (-not $Windowed) { $gameArgs = @("--headless") + $gameArgs }
Write-Host "Running: Sol.exe $($gameArgs -join ' ')"
$p = Start-Process -FilePath $Exe -ArgumentList $gameArgs -PassThru `
    -RedirectStandardOutput "$env:RUNNER_TEMP\sol-out.txt" -RedirectStandardError "$env:RUNNER_TEMP\sol-err.txt"
$null = $p.Handle   # keeps the exit code readable after it ends
if (-not $p.WaitForExit($TimeoutSec * 1000)) {
    $p.Kill()
    $fail += "Sol.exe did not quit within $TimeoutSec s"
}
$code = $p.ExitCode
Write-Host "Exit code: $code"

foreach ($f in @("$env:RUNNER_TEMP\sol-out.txt", "$env:RUNNER_TEMP\sol-err.txt", (Join-Path $dir "smoke.txt"), (Join-Path $dir "logs\game.log"), (Join-Path $dir "logs\godot.log"))) {
    if (Test-Path $f) {
        Write-Host "---- $f"
        Get-Content $f -Tail 80 | ForEach-Object { Write-Host $_ }
    }
}

$smoke = Join-Path $dir "smoke.txt"
if ($code -ne 0) { $fail += "exit code $code" }
if (-not (Test-Path $smoke) -or -not (Select-String -Path $smoke -SimpleMatch "SMOKE OK" -Quiet)) {
    $fail += "no 'SMOKE OK' in $smoke"
}
if (-not (Test-Path (Join-Path $dir "save.json"))) { $fail += "no save in $dir" }
$godotLog = Join-Path $dir "logs\godot.log"
if ((Test-Path $godotLog) -and (Select-String -Path $godotLog -Pattern "SCRIPT ERROR" -SimpleMatch -Quiet)) {
    $fail += "script errors in godot.log"
}

if ($fail.Count -gt 0) {
    $fail | ForEach-Object { Write-Host "::error::$_" }
    exit 1
}
Write-Host "Sol.exe started, saved to $dir and quit cleanly."
exit 0
