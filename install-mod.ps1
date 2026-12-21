# Build the Ping & TPS native mod server export and attach it to an existing Horizon server.
# This script does NOT create a server and does NOT install game files.
[CmdletBinding()]
param(
    [string]$ServerDir,
    [string]$ModDir,
    [string[]]$WithMod = @(),
    [string]$Version = $(if ($env:HORIZON_VERSION) { $env:HORIZON_VERSION } else { "nightly-2026-12-20-c666da0" }),
    [string]$ExportDir,
    [string]$Launcher = $env:HORIZON_LAUNCHER,
    [string]$HorizonServer = $env:HORIZON_SERVER,
    [switch]$Rebuild,
    [switch]$Restart,
    [switch]$NoConfig,
    [switch]$Help
)

$ErrorActionPreference = "Stop"
if (-not $ModDir) { $ModDir = $PSScriptRoot }

if ($Help) {
    @"
Usage: .\install-mod.ps1 [options]

Builds the Ping & TPS standalone server export with horizon-launcher and
points an existing Horizon server's engine.path at the exported engine.

Options:
  -ServerDir DIR     Existing server folder containing server.toml
                     (default: current folder if it has server.toml; otherwise pass -ServerDir)
  -ModDir DIR        Mod source folder (default: folder containing this script)
  -WithMod DIR       Also build another native mod into the same export (repeatable).
                     Use this to keep an already installed server mod such as SkinsRestorer.
  -Version TAG       Horizon version/tag to build against
                     (default: nightly-2026-12-20-c666da0 or `$env:HORIZON_VERSION)
  -ExportDir DIR     Export folder
                     (default: ~\horizon-ping-tps-export-<short-commit>)
  -Launcher PATH     horizon-launcher.exe (default: auto-detect on PATH)
  -HorizonServer PATH horizon-server.exe (default: auto-detect on PATH or %LOCALAPPDATA%\Horizon)
  -Rebuild           Build again even if the exported engine already exists
  -Restart           Restart the server after updating engine.path
  -NoConfig          Only build the export; do not edit server config
  -Help              Show this help

Examples:
  .\install-mod.ps1 -ServerDir C:\servers\my-server -Restart
  .\install-mod.ps1 -ServerDir C:\servers\my-server -WithMod C:\path\to\horizon-skinsrestorer -Restart
"@ | Write-Host
    exit 0
}

function Fail([string]$Message) {
    Write-Error $Message
    exit 1
}

function Resolve-Executable {
    param([string]$Name, [string[]]$Candidates)
    $cmd = Get-Command $Name -ErrorAction SilentlyContinue
    if ($cmd) { return $cmd.Source }
    foreach ($candidate in $Candidates) {
        if ($candidate -and (Test-Path -LiteralPath $candidate)) { return $candidate }
    }
    return $null
}

$ModDir = (Resolve-Path -LiteralPath $ModDir).Path
if (-not (Test-Path -LiteralPath (Join-Path $ModDir "horizon-mod.toml")) -or
    -not (Test-Path -LiteralPath (Join-Path $ModDir "Cargo.toml"))) {
    Fail "$ModDir does not look like the Ping & TPS mod source folder"
}
if (-not (Test-Path -LiteralPath (Join-Path $ModDir "Cargo.lock"))) {
    Write-Warning "Cargo.lock is missing; native-lock will recreate it"
}

$ExtraMods = @()
$ModDirs = @($ModDir)
foreach ($item in @($WithMod)) {
    if (-not $item) { continue }
    if (-not (Test-Path -LiteralPath $item)) {
        Fail "with-mod folder not found: $item"
    }
    $resolved = (Resolve-Path -LiteralPath $item).Path
    if (-not (Test-Path -LiteralPath (Join-Path $resolved "horizon-mod.toml")) -or
        -not (Test-Path -LiteralPath (Join-Path $resolved "Cargo.toml"))) {
        Fail "$resolved does not look like a native mod source folder"
    }
    $ExtraMods += $resolved
    $ModDirs += $resolved
}

if (-not $Launcher) {
    $Launcher = Resolve-Executable "horizon-launcher.exe" @(
        (Join-Path $env:LOCALAPPDATA "Horizon\horizon-launcher.exe")
    )
    if (-not $Launcher) { $Launcher = Resolve-Executable "horizon-launcher" @() }
}
if (-not $Launcher) {
    Fail "horizon-launcher not found; install it from https://playhorizon.dev/download and put it on PATH, or pass -Launcher PATH"
}

if (-not $ExportDir) {
    $short = ($Version -split '-')[-1]
    $ExportDir = Join-Path $HOME "horizon-ping-tps-export-$short"
}
$ExportDir = [System.IO.Path]::GetFullPath($ExportDir)
$Engine = Join-Path $ExportDir "horizon-engine.exe"

if (-not $NoConfig) {
    if (-not $ServerDir) {
        if (Test-Path -LiteralPath (Join-Path (Get-Location) "server.toml")) {
            $ServerDir = (Get-Location).Path
        }
    }
    if (-not $ServerDir) {
        Fail "server folder not found; pass -ServerDir DIR (must contain server.toml)"
    }
    $ServerDir = (Resolve-Path -LiteralPath $ServerDir).Path
    if (-not (Test-Path -LiteralPath (Join-Path $ServerDir "server.toml"))) {
        Fail "$ServerDir\server.toml not found"
    }

    if (-not $HorizonServer) {
        $HorizonServer = Resolve-Executable "horizon-server.exe" @(
            (Join-Path $env:LOCALAPPDATA "Horizon\horizon-server.exe")
        )
        if (-not $HorizonServer) { $HorizonServer = Resolve-Executable "horizon-server" @() }
    }
    if (-not $HorizonServer) {
        Fail "horizon-server not found; install it or add it to PATH"
    }
}

if (-not (Test-Path -LiteralPath $Engine) -or $Rebuild) {
    Write-Host "==> Building Ping & TPS export ($Version)"
    Write-Host "    mod:    $ModDir"
    foreach ($extra in $ExtraMods) {
        Write-Host "    also:   $extra"
    }
    Write-Host "    export: $ExportDir"
    $parent = Split-Path -Parent $ExportDir
    if ($parent -and -not (Test-Path -LiteralPath $parent)) {
        New-Item -ItemType Directory -Path $parent -Force | Out-Null
    }

    $BuildDir = $ModDir
    $StageDir = $null
    if ($ExtraMods.Count -gt 0) {
        $StageDir = Join-Path ([System.IO.Path]::GetTempPath()) ("horizon-ping-tps-" + [Guid]::NewGuid().ToString("N"))
        New-Item -ItemType Directory -Path $StageDir -Force | Out-Null
        for ($i = 0; $i -lt $ModDirs.Count; $i++) {
            $dest = Join-Path $StageDir "mod-$i"
            New-Item -ItemType Directory -Path $dest -Force | Out-Null
            & robocopy.exe $ModDirs[$i] $dest /E /XD .git .horizon target /NFL /NDL /NJH /NJS /NP | Out-Null
            if ($LASTEXITCODE -ge 8) {
                throw "failed to stage $($ModDirs[$i]) (robocopy exit $LASTEXITCODE)"
            }
        }
        $BuildDir = $StageDir
    }

    $buildError = $null
    try {
        foreach ($dir in $ModDirs) {
            & $Launcher native-lock $dir --update-lock
            $lockExit = $LASTEXITCODE
            if ($lockExit -ne 0) {
                $buildError = "horizon-launcher native-lock failed for ${dir} (exit $lockExit)"
                break
            }
        }

        if (-not $buildError) {
            & $Launcher native-build $BuildDir `
                --server-output $ExportDir `
                --version $Version `
                --trust-native-code
            $buildExit = $LASTEXITCODE
            if ($buildExit -ne 0) {
                $buildError = "horizon-launcher native-build failed (exit $buildExit)"
            }
        }
    } catch {
        $buildError = $_.Exception.Message
    } finally {
        if ($StageDir -and (Test-Path -LiteralPath $StageDir)) {
            Remove-Item -LiteralPath $StageDir -Recurse -Force -ErrorAction SilentlyContinue
        }
    }

    if ($buildError) {
        Fail $buildError
    }
} else {
    Write-Host "==> Using existing export: $Engine (pass -Rebuild to rebuild)"
}

if (-not (Test-Path -LiteralPath $Engine)) {
    Fail "export did not produce $Engine"
}

if ($NoConfig) {
    Write-Host "==> Export ready: $Engine"
    Write-Host "    Set engine.path in your server config to this file."
    exit 0
}

Write-Host "==> Updating server config: $ServerDir"
& $HorizonServer --dir $ServerDir config set "engine.path=$Engine"
if ($LASTEXITCODE -ne 0) { Fail "horizon-server config set failed (exit $LASTEXITCODE)" }

if ($Restart) {
    Write-Host "==> Restarting server"
    & $HorizonServer --dir $ServerDir restart
    if ($LASTEXITCODE -ne 0) { Fail "horizon-server restart failed (exit $LASTEXITCODE)" }
} else {
    Write-Host "==> Done. Restart the server to load the mod:"
    Write-Host "    horizon-server --dir `"$ServerDir`" restart"
}