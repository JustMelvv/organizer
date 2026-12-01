param(
    [ValidateSet('patch', 'minor', 'major', 'none')]
    [string]$Bump = 'patch',
    [string]$Version = '',
    [switch]$SkipTests,
    [switch]$SkipPublish,
    [switch]$SkipWindows,
    [switch]$SkipAndroid,
    [string]$Notes = ''
)

$ErrorActionPreference = 'Stop'
$projectRoot = Split-Path -Parent $PSScriptRoot
Push-Location $projectRoot

function Resolve-GhExe {
    $cmd = Get-Command gh -ErrorAction SilentlyContinue
    if ($cmd) { return $cmd.Source }
    $fallback = "C:\Program Files\GitHub CLI\gh.exe"
    if (Test-Path $fallback) { return $fallback }
    throw "GitHub CLI (gh) not found. Install via: winget install --id GitHub.cli -e"
}

try {
    $pubspecPath = Join-Path $projectRoot "pubspec.yaml"
    $pubspecRaw = Get-Content $pubspecPath -Raw -Encoding UTF8
    if ($pubspecRaw -notmatch '(?m)^version:\s*([0-9]+)\.([0-9]+)\.([0-9]+)\+([0-9]+)') {
        throw "Could not parse version: X.Y.Z+BUILD in pubspec.yaml"
    }

    $major = [int]$Matches[1]
    $minor = [int]$Matches[2]
    $patch = [int]$Matches[3]
    $buildNumber = [int]$Matches[4]

    if (-not [string]::IsNullOrWhiteSpace($Version)) {
        if ($Version -notmatch '^([0-9]+)\.([0-9]+)\.([0-9]+)$') {
            throw "Invalid -Version '$Version'. Expected X.Y.Z"
        }
        $major = [int]$Matches[1]
        $minor = [int]$Matches[2]
        $patch = [int]$Matches[3]
        $buildNumber += 1
    } elseif ($Bump -ne 'none') {
        switch ($Bump) {
            'major' { $major += 1; $minor = 0; $patch = 0 }
            'minor' { $minor += 1; $patch = 0 }
            'patch' { $patch += 1 }
        }
        $buildNumber += 1
    }

    $newVersion = "$major.$minor.$patch"
    $newPubspecVersion = "$newVersion+$buildNumber"
    Write-Host "Release version: v$newVersion (build $buildNumber)"

    # 1. Sync version across pubspec.yaml, AppUpdateService, Inno Setup, Runner.rc
    $pubspecUpdated = $pubspecRaw -replace '(?m)^version:\s*[0-9]+\.[0-9]+\.[0-9]+\+[0-9]+', "version: $newPubspecVersion"
    [System.IO.File]::WriteAllText($pubspecPath, $pubspecUpdated, [System.Text.UTF8Encoding]::new($false))

    $updateSvcPath = Join-Path $projectRoot "lib\platform\updates\app_update_service.dart"
    $updateSvcRaw = Get-Content $updateSvcPath -Raw -Encoding UTF8
    $updateSvcUpdated = $updateSvcRaw -replace "static const String currentVersion = '[^']+';", "static const String currentVersion = '$newVersion';"
    [System.IO.File]::WriteAllText($updateSvcPath, $updateSvcUpdated, [System.Text.UTF8Encoding]::new($false))

    $issPath = Join-Path $projectRoot "installer\organizer.iss"
    $issRaw = Get-Content $issPath -Raw -Encoding UTF8
    $issUpdated = $issRaw -replace '#define MyAppVersion "[^"]+"', "#define MyAppVersion `"$newVersion`""
    [System.IO.File]::WriteAllText($issPath, $issUpdated, [System.Text.UTF8Encoding]::new($false))

    $rcPath = Join-Path $projectRoot "windows\runner\Runner.rc"
    $rcRaw = Get-Content $rcPath -Raw -Encoding UTF8
    $rcUpdated = ($rcRaw -replace '#define VERSION_AS_NUMBER [0-9]+,[0-9]+,[0-9]+,[0-9]+', "#define VERSION_AS_NUMBER $major,$minor,$patch,$buildNumber") `
        -replace '#define VERSION_AS_STRING "[^"]+"', "#define VERSION_AS_STRING `"$newVersion`""
    [System.IO.File]::WriteAllText($rcPath, $rcUpdated, [System.Text.UTF8Encoding]::new($false))

    if (-not $SkipTests) {
        Write-Host "Running flutter analyze..."
        flutter analyze
        if ($LASTEXITCODE -ne 0) { throw "flutter analyze failed" }

        Write-Host "Running flutter test..."
        flutter test
        if ($LASTEXITCODE -ne 0) { throw "flutter test failed" }
    }

    $assets = [System.Collections.Generic.List[string]]::new()

    if (-not $SkipWindows) {
        Write-Host "Building Windows installer v$newVersion..."
        & (Join-Path $projectRoot "installer\build_installer.ps1") -Version $newVersion
        $exePath = Join-Path $projectRoot "build\windows\installer\OrganizerSetup-$newVersion.exe"
        if (-not (Test-Path $exePath)) { throw "Missing Windows installer: $exePath" }
        $assets.Add($exePath)
    }

    if (-not $SkipAndroid) {
        Write-Host "Building Android split APKs v$newVersion..."
        flutter build apk --release --split-per-abi
        if ($LASTEXITCODE -ne 0) { throw "flutter build apk --split-per-abi failed" }

        Write-Host "Building Android universal APK v$newVersion..."
        flutter build apk --release
        if ($LASTEXITCODE -ne 0) { throw "flutter build apk --release failed" }

        $apkDir = Join-Path $projectRoot "build\app\outputs\flutter-apk"
        $apkCandidates = @(
            "app-arm64-v8a-release.apk",
            "app-armeabi-v7a-release.apk",
            "app-x86_64-release.apk",
            "app-release.apk"
        )
        foreach ($name in $apkCandidates) {
            $full = Join-Path $apkDir $name
            if (Test-Path $full) { $assets.Add($full) }
        }
    }

    if (-not $SkipPublish) {
        $gh = Resolve-GhExe
        & $gh auth status | Out-Null
        if ($LASTEXITCODE -ne 0) {
            throw "GitHub CLI is not authenticated. Run: `"$gh`" auth login"
        }

        $tag = "v$newVersion"
        git add -A
        git diff --cached --quiet
        if ($LASTEXITCODE -ne 0) {
            git commit -m "chore: release $tag"
            if ($LASTEXITCODE -ne 0) { throw "git commit failed" }
        }

        $existingTag = git tag -l $tag
        if ([string]::IsNullOrWhiteSpace($existingTag)) {
            git tag -a $tag -m "Organizer $tag"
            if ($LASTEXITCODE -ne 0) { throw "git tag failed" }
        }

        git push origin main --follow-tags
        if ($LASTEXITCODE -ne 0) { throw "git push failed" }

        if ([string]::IsNullOrWhiteSpace($Notes)) {
            $Notes = "Organizer $tag"
        }

        $prevPref = $ErrorActionPreference
        $ErrorActionPreference = 'Continue'
        & $gh release view $tag 2>$null | Out-Null
        $releaseExists = ($LASTEXITCODE -eq 0)
        $ErrorActionPreference = $prevPref
        if ($releaseExists) {
            Write-Host "Uploading assets to existing release $tag..."
            & $gh release upload $tag @assets --clobber
        } else {
            Write-Host "Creating GitHub release $tag..."
            & $gh release create $tag @assets --title "Organizer $tag" --notes $Notes --latest
        }
        if ($LASTEXITCODE -ne 0) { throw "gh release failed" }
        Write-Host "Published GitHub release $tag successfully!"
    } else {
        Write-Host "Builds ready (publish skipped):`n$($assets -join "`n")"
    }
} finally {
    Pop-Location
}
