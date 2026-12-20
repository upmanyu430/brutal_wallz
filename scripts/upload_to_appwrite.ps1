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

if (-not $DryRun -and [string]::IsNullOrWhiteSpace($env:APPWRITE_API_KEY)) {
    Write-Error @"
APPWRITE_API_KEY is not set.
Create a temporary API key in Appwrite Console (Overview -> Integrations -> API Keys)
with the 'files.write' scope, then run:
  `$env:APPWRITE_API_KEY = '<your-key>'
  .\scripts\upload_to_appwrite.ps1
Delete the API key from the Appwrite Console when done.
"@
    exit 1
}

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
    $previewUrl = "$Endpoint/storage/buckets/$BucketId/files/$fileId/preview?project=$ProjectId&width=$PreviewWidth&quality=$PreviewQuality&output=webp"

    if ($DryRun) {
        Write-Host "[$n/$total] DRY-RUN: $($item.imagePath) -> fileId='$fileId'"
        continue
    }

    $uploadUrl = "$Endpoint/storage/buckets/$BucketId/files"
    $httpCode = & curl.exe -sS -o "$env:TEMP\appwrite_upload_resp.json" -w "%{http_code}" `
        -X POST "$uploadUrl" `
        -H "X-Appwrite-Project: $ProjectId" `
        -H "X-Appwrite-Key: $($env:APPWRITE_API_KEY)" `
        -F "fileId=$fileId" `
        -F "file=@$localPath"

    if ($httpCode -eq '201' -or $httpCode -eq '409') {
        $status = if ($httpCode -eq '201') { 'UPLOADED' } else { 'EXISTS' }
        $item.imagePath = $viewUrl
        $item.thumbnailPath = $previewUrl
        Write-Host "[$n/$total] $status ($fileId)"
        if ($httpCode -eq '201') { $uploaded++ } else { $skipped++ }
    } else {
        $resp = if (Test-Path "$env:TEMP\appwrite_upload_resp.json") {
            Get-Content "$env:TEMP\appwrite_upload_resp.json" -Raw
        } else { '' }
        Write-Warning "[$n/$total] FAILED ($httpCode) for $($item.imagePath): $resp"
        $failed++
    }
}

if (-not $DryRun) {
    $jsonOut = $wallpapers | ConvertTo-Json -Depth 5
    [System.IO.File]::WriteAllText($jsonPath, $jsonOut, [System.Text.UTF8Encoding]::new($false))
    if (Test-Path "$env:TEMP\appwrite_upload_resp.json") {
        Remove-Item "$env:TEMP\appwrite_upload_resp.json" -Force
    }
    Write-Output ""
    Write-Output "Done. Uploaded: $uploaded | Skipped/Existing: $skipped | Failed: $failed | Total: $total"
} else {
    Write-Output ""
    Write-Output "Dry-run complete for $total wallpapers. Unique fileIds: $($usedIds.Count)"
}
