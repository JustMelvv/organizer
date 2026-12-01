param(
    [switch]$SkipFlutterBuild,
    [string]$Version = ""
)

$ErrorActionPreference = 'Stop'
$projectRoot = Split-Path -Parent $PSScriptRoot
Push-Location $projectRoot

try {
    if ([string]::IsNullOrWhiteSpace($Version)) {
        $pubspec = Get-Content (Join-Path $projectRoot "pubspec.yaml") -Raw
        if ($pubspec -match '(?m)^version:\s*([0-9]+\.[0-9]+\.[0-9]+)') {
            $Version = $Matches[1]
        } else {
            $Version = "1.1.0"
        }
    }
    if (-not $SkipFlutterBuild) {
        Write-Host "Building Flutter Windows release..."
        flutter build windows --release
        if ($LASTEXITCODE -ne 0) {
            throw "flutter build windows --release failed with exit code $LASTEXITCODE"
        }
    }

    $candidates = @(
        "C:\Program Files (x86)\Inno Setup 6\ISCC.exe",
        "C:\Program Files\Inno Setup 6\ISCC.exe",
        (Join-Path $env:LOCALAPPDATA "Programs\Inno Setup 6\ISCC.exe")
    )
    $iscc = $candidates | Where-Object { Test-Path $_ } | Select-Object -First 1
    if (-not $iscc) {
        $cmd = Get-Command iscc -ErrorAction SilentlyContinue
        if ($cmd) { $iscc = $cmd.Source }
    }
    if (-not $iscc) {
        throw "Inno Setup 6 (ISCC.exe) not found. Install via: winget install -e --id JRSoftware.InnoSetup"
    }

    $issPath = Join-Path $PSScriptRoot "organizer.iss"
    Write-Host "Compiling installer with $iscc ..."
    & $iscc "/DMyAppVersion=$Version" $issPath
    if ($LASTEXITCODE -ne 0) {
        throw "ISCC.exe failed with exit code $LASTEXITCODE"
    }

    $setupExe = Join-Path $projectRoot "build\windows\installer\OrganizerSetup-$Version.exe"
    if (-not (Test-Path $setupExe)) {
        throw "Expected installer not found at $setupExe"
    }
    Write-Host "Installer built: $setupExe"
} finally {
    Pop-Location
}
