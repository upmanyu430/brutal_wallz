param(
    [string]$Endpoint = 'https://sgp.cloud.appwrite.io/v1',
    [string]$ProjectId = '6b280bb3003053c7a374',
    [string]$BucketId = 'wallpapers',
    [int]$PreviewWidth = 600,
    [int]$PreviewQuality = 75,
    [switch]$DryRun
)

$ErrorActionPreference = 'Stop'

$repoRoot = Split-Path -Parent $PSScriptRoot
$jsonPath = Join-Path $repoRoot 'assets\wallpapers.json'

function Get-AppwriteFileId {
    param([string]$RawId)

    # Appwrite fileId rules: max 36 chars, [a-zA-Z0-9._-], cannot start with special char.
    $clean = ($RawId -replace '[^a-zA-Z0-9._-]', '_').TrimStart('.', '-', '_')
    $clean = $clean -replace '_+', '_'
    if ([string]::IsNullOrWhiteSpace($clean)) {
        $clean = 'wall_' + [Guid]::NewGuid().ToString('N').Substring(0, 12)
    }
    if ($clean.Length -gt 36) {
        $clean = $clean.Substring(0, 36).TrimEnd('.', '-', '_')
    }
    return $clean.ToLowerInvariant()
}

$wallpapers = Get-Content -Path $jsonPath -Raw -Encoding UTF8 | ConvertFrom-Json
$total = $wallpapers.Count
$uploaded = 0
$skipped = 0
$failed = 0
$usedIds = @{}

for ($i = 0; $i -lt $total; $i++) {
    $item = $wallpapers[$i]
    $n = $i + 1

    if ($item.imagePath -match '^https?://') {
        Write-Host "[$n/$total] SKIP (already remote): $($item.id)"
        $skipped++
        continue
    }

    $localPath = Join-Path $repoRoot ($item.imagePath -replace '/', '\')
    if (-not (Test-Path -LiteralPath $localPath)) {
        Write-Warning "[$n/$total] MISSING local file: $localPath"
        $failed++
        continue
    }

    $fileId = Get-AppwriteFileId -RawId $item.id
    if ($usedIds.ContainsKey($fileId)) {
        $suffix = "_$i"
        $maxBase = 36 - $suffix.Length
        $fileId = $fileId.Substring(0, [Math]::Min($fileId.Length, $maxBase)) + $suffix
    }
    $usedIds[$fileId] = $true

    $viewUrl = "$Endpoint/storage/buckets/$BucketId/files/$fileId/view?project=$ProjectId"
    # Appwrite Free plan blocks /preview image transformations (403 storage_image_transformations_blocked).
    $previewUrl = $viewUrl

    if ($DryRun) {
        Write-Host "[$n/$total] DRY-RUN: $($item.imagePath) -> fileId='$fileId'"
        continue
    }

    $prevEap = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    $out = & appwrite storage create-file --bucket-id $BucketId --file-id $fileId --file $localPath --json 2>&1 | Out-String
    $exitCode = $LASTEXITCODE
    $ErrorActionPreference = $prevEap

    if ($exitCode -eq 0 -or $out -match 'already exists|storage_file_already_exists|409') {
        $status = if ($exitCode -eq 0) { 'UPLOADED' } else { 'EXISTS' }
        $item.imagePath = $viewUrl
        $item.thumbnailPath = $previewUrl
        Write-Host "[$n/$total] $status ($fileId)"
        if ($exitCode -eq 0) { $uploaded++ } else { $skipped++ }

        # Persist progress every 10 items and on the last item
        if (($n % 10 -eq 0) -or ($n -eq $total)) {
            $jsonOut = $wallpapers | ConvertTo-Json -Depth 5
            [System.IO.File]::WriteAllText($jsonPath, $jsonOut, [System.Text.UTF8Encoding]::new($false))
        }
    } else {
        Write-Warning "[$n/$total] FAILED ($exitCode) for $($item.imagePath): $($out.Trim())"
        $failed++
    }
}

if (-not $DryRun) {
    $jsonOut = $wallpapers | ConvertTo-Json -Depth 5
    [System.IO.File]::WriteAllText($jsonPath, $jsonOut, [System.Text.UTF8Encoding]::new($false))
    Write-Output ""
    Write-Output "Done. Uploaded: $uploaded | Skipped/Existing: $skipped | Failed: $failed | Total: $total"
} else {
    Write-Output ""
    Write-Output "Dry-run complete for $total wallpapers. Unique fileIds: $($usedIds.Count)"
}
