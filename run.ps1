# Parent launcher: make sure Python exists, then start the watcher.
$ErrorActionPreference = "Stop"

$scriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$child = Join-Path $scriptDir "watch_tabs.py"

function Test-PythonExe {
    param([string]$Exe, [string[]]$PrefixArgs = @())
    if (-not $Exe) { return $false }
    if ($Exe -like "*\WindowsApps\*") { return $false }
    try {
        $out = & $Exe @PrefixArgs -c "import sys; print(sys.executable)" 2>$null
        return ($LASTEXITCODE -eq 0 -and $out -and (Test-Path ($out | Select-Object -Last 1).Trim()))
    } catch {
        return $false
    }
}

function Resolve-Python {
    $py = Get-Command py -ErrorAction SilentlyContinue
    if ($py -and (Test-PythonExe $py.Source @("-3"))) {
        $out = & $py.Source -3 -c "import sys; print(sys.executable)"
        return @{ Exe = ($out | Select-Object -Last 1).Trim(); Prefix = @() }
    }

    foreach ($name in @("python", "python3")) {
        $cmd = Get-Command $name -ErrorAction SilentlyContinue
        if ($cmd -and (Test-PythonExe $cmd.Source)) {
            return @{ Exe = $cmd.Source; Prefix = @() }
        }
    }

    $roots = @()
    $local = Join-Path $env:LOCALAPPDATA "Programs\Python"
    if (Test-Path $local) {
        $roots += Get-ChildItem $local -Directory -ErrorAction SilentlyContinue
    }
    foreach ($pf in @($env:ProgramFiles, ${env:ProgramFiles(x86)})) {
        if ($pf -and (Test-Path $pf)) {
            $roots += Get-ChildItem $pf -Directory -Filter "Python*" -ErrorAction SilentlyContinue
        }
    }
    $found = foreach ($dir in $roots) {
        $exe = Join-Path $dir.FullName "python.exe"
        if (Test-Path $exe) { Get-Item $exe }
    }
    $best = $found | Sort-Object FullName -Descending | Select-Object -First 1
    if ($best) {
        return @{ Exe = $best.FullName; Prefix = @() }
    }
    return $null
}

function Install-Python {
    $winget = Get-Command winget -ErrorAction SilentlyContinue
    if (-not $winget) {
        throw "Python is not installed and winget is not available. Install Python from https://www.python.org/downloads/ and run this again."
    }

    $ids = @("Python.Python.3.13", "Python.Python.3.12", "Python.Python.3.14")
    foreach ($id in $ids) {
        Write-Host "Python not found. Installing $id for the current user..."
        & winget install -e --id $id --scope user --accept-package-agreements --accept-source-agreements --disable-interactivity
        if ($LASTEXITCODE -eq 0) {
            return
        }
        Write-Host "winget could not install $id (exit $LASTEXITCODE). Trying another version."
    }
    throw "Could not install Python with winget."
}

if (-not (Test-Path $child)) {
    throw "Missing watcher script: $child"
}

$python = Resolve-Python
if (-not $python) {
    Install-Python
    $python = Resolve-Python
}
if (-not $python) {
    throw "Python was installed but python.exe still could not be found. Open a new terminal and run this again."
}

Write-Host "Using $($python.Exe)"
& $python.Exe @($python.Prefix) $child
exit $LASTEXITCODE
