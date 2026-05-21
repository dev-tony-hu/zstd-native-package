# ==========================================
# .NET Runtime bulk download by RID
# ==========================================

$BaseInstallDir = ".\dotnet-runtimes"
$ChannelVersion = "11.0"

# Options
$DeleteArchiveAfterExtract = $false
$ForceDownload = $false
$ExtractNameContains = "System.IO.Compression"         # Example: "hostfxr"
$ExtractDataBaseDir = ".\extractdata"

# Target RIDs to download. Uncomment what you need.
$Platforms = @(
     @{ Rid = 'win-x64';   FolderName = 'win-x64' },
     @{ Rid = 'linux-x64'; FolderName = 'linux-x64' },
     @{ Rid = 'osx-x64';   FolderName = 'osx-x64' },
    @{ Rid = 'osx-arm64'; FolderName = 'osx-arm64' }
)

if (-not (Test-Path $BaseInstallDir)) {
    New-Item -ItemType Directory -Path $BaseInstallDir | Out-Null
}

Write-Host "Loading .NET $ChannelVersion release metadata..." -ForegroundColor Cyan
$indexUrl = "https://dotnetcli.blob.core.windows.net/dotnet/release-metadata/releases-index.json"
$indexJson = Invoke-RestMethod -Uri $indexUrl

$channelInfo = $indexJson.'releases-index' |
    Where-Object { $_.'channel-version' -eq $ChannelVersion } |
    Select-Object -First 1

if (-not $channelInfo) {
    throw "Channel not found in release index: $ChannelVersion"
}

$releasesJson = Invoke-RestMethod -Uri $channelInfo.'releases.json'
$latestRelease = $releasesJson.'latest-release'
$release = $releasesJson.releases |
    Where-Object { $_.'release-version' -eq $latestRelease } |
    Select-Object -First 1

if (-not $release) {
    throw "Latest runtime release metadata not found for channel: $ChannelVersion"
}

$ShouldExtractData = -not [string]::IsNullOrWhiteSpace($ExtractNameContains)
if ($ShouldExtractData) {
    if (Test-Path $ExtractDataBaseDir) {
        Write-Host "Extract data is enabled, cleaning directory: $ExtractDataBaseDir" -ForegroundColor DarkYellow
        Remove-Item -Path $ExtractDataBaseDir -Recurse -Force
    }

    New-Item -ItemType Directory -Path $ExtractDataBaseDir -Force | Out-Null
}

foreach ($Plat in $Platforms) {
    $TargetDir = Join-Path -Path $BaseInstallDir -ChildPath $Plat.FolderName
    if (-not (Test-Path $TargetDir)) {
        New-Item -ItemType Directory -Path $TargetDir | Out-Null
    }

    Write-Host "`n---------------------------------------------------"
    Write-Host "Start download for platform: $($Plat.FolderName)" -ForegroundColor Yellow
    Write-Host "Output directory: $TargetDir"

    $candidates = $release.runtime.files | Where-Object {
        $_.rid -eq $Plat.Rid -and $_.name -like 'dotnet-runtime-*'
    }

    # Prefer archive formats that are easy to store and process.
    $asset = $candidates |
        Where-Object { $_.name -match '\.zip$|\.tar\.gz$' } |
        Select-Object -First 1

    if (-not $asset) {
        Write-Host "No downloadable runtime archive found for $($Plat.FolderName)." -ForegroundColor Red
        continue
    }

    $downloadPath = Join-Path -Path $TargetDir -ChildPath $asset.name

    try {
        if ((Test-Path $downloadPath) -and -not $ForceDownload) {
            Write-Host "Archive already exists, skip download: $downloadPath" -ForegroundColor DarkYellow
        }
        else {
            if ($ForceDownload -and (Test-Path $downloadPath)) {
                Write-Host "Force download enabled, overwrite archive: $downloadPath" -ForegroundColor DarkYellow
            }

            Write-Host "Downloading: $($asset.name)" -ForegroundColor Cyan
            Invoke-WebRequest -Uri $asset.url -OutFile $downloadPath
            Write-Host "Download completed: $downloadPath" -ForegroundColor Green
        }

        $extractedOk = $false

        if ($asset.name -match '\.zip$') {
            Write-Host "Extracting zip to: $TargetDir" -ForegroundColor Cyan
            Expand-Archive -Path $downloadPath -DestinationPath $TargetDir -Force
            $extractedOk = $true
            Write-Host "Extraction completed for $($Plat.FolderName)." -ForegroundColor Green
        }
        elseif ($asset.name -match '\.tar\.gz$') {
            Write-Host "Extracting tar.gz to: $TargetDir" -ForegroundColor Cyan
            tar -xzf $downloadPath -C $TargetDir
            if ($LASTEXITCODE -ne 0) {
                throw "tar extraction failed with exit code $LASTEXITCODE"
            }
            $extractedOk = $true
            Write-Host "Extraction completed for $($Plat.FolderName)." -ForegroundColor Green
        }
        else {
            Write-Host "Unknown archive format, skipped extraction: $($asset.name)" -ForegroundColor Yellow
        }

        if ($extractedOk -and $DeleteArchiveAfterExtract) {
            Remove-Item -Path $downloadPath -Force
            Write-Host "Archive deleted: $downloadPath" -ForegroundColor DarkGray
        }

        if ($extractedOk -and $ShouldExtractData) {
            $extractTargetDir = Join-Path -Path $ExtractDataBaseDir -ChildPath $Plat.FolderName
            if (-not (Test-Path $extractTargetDir)) {
                New-Item -ItemType Directory -Path $extractTargetDir -Force | Out-Null
            }

            $matchedFiles = Get-ChildItem -Path $TargetDir -Recurse -File |
                Where-Object {
                    $_.FullName -ne (Resolve-Path $downloadPath).Path -and
                    $_.Name -like "*$ExtractNameContains*"
                }

            $copiedCount = 0
            foreach ($file in $matchedFiles) {
                $destPath = Join-Path -Path $extractTargetDir -ChildPath $file.Name
                if (Test-Path $destPath) {
                    throw "File name conflict while copying extracted files: $($file.Name) already exists in $extractTargetDir"
                }

                Copy-Item -Path $file.FullName -Destination $destPath
                $copiedCount++
            }

            Write-Host "Matched files copied: $copiedCount -> $extractTargetDir" -ForegroundColor Green
        }
    }
    catch {
        Write-Host "Download failed for $($Plat.FolderName): $($_.Exception.Message)" -ForegroundColor Red
    }
}

Write-Host "`n=========================================="
Write-Host "All .NET runtime download tasks have finished." -ForegroundColor Cyan
Write-Host "Check files under: $BaseInstallDir"