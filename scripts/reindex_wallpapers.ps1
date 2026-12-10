Add-Type -AssemblyName System.Drawing

$ErrorActionPreference = 'Stop'

$repoRoot = Split-Path -Parent $PSScriptRoot
$jsonPath = Join-Path $repoRoot 'assets\wallpapers.json'

$wallpapers = Get-Content -Path $jsonPath -Raw -Encoding UTF8 | ConvertFrom-Json

$gridSize = 48
$tagCounts = @{}

function Get-DominantColorTags {
    param(
        [string]$ImageFilePath
    )

    $bitmap = [System.Drawing.Bitmap]::FromFile($ImageFilePath)
    try {
        $w = $bitmap.Width
        $h = $bitmap.Height

        $totalPixels = 0
        $chromaticPixels = 0
        $amoledPixels = 0
        $darkPixels = 0
        $lightPixels = 0
        $neutralPixels = 0
        $sumLuminance = 0.0

        $hueBuckets = @{
            'red'    = 0
            'orange' = 0
            'yellow' = 0
            'green'  = 0
            'cyan'   = 0
            'blue'   = 0
            'purple' = 0
            'pink'   = 0
        }

        for ($gx = 0; $gx -lt $gridSize; $gx++) {
            $px = [int](($gx + 0.5) * $w / $gridSize)
            if ($px -ge $w) { $px = $w - 1 }
            for ($gy = 0; $gy -lt $gridSize; $gy++) {
                $py = [int](($gy + 0.5) * $h / $gridSize)
                if ($py -ge $h) { $py = $h - 1 }

                $c = $bitmap.GetPixel($px, $py)
                $r = $c.R / 255.0
                $g = $c.G / 255.0
                $b = $c.B / 255.0

                $max = [Math]::Max($r, [Math]::Max($g, $b))
                $min = [Math]::Min($r, [Math]::Min($g, $b))
                $delta = $max - $min

                $v = $max
                $s = if ($max -eq 0) { 0.0 } else { $delta / $max }
                $lum = 0.2126 * $r + 0.7152 * $g + 0.0722 * $b

                $totalPixels++
                $sumLuminance += $lum

                if ($lum -lt 0.05) { $amoledPixels++ }
                if ($lum -lt 0.25) { $darkPixels++ }
                if ($lum -gt 0.72) { $lightPixels++ }
                if ($s -lt 0.15) { $neutralPixels++ }

                if ($s -ge 0.18 -and $v -ge 0.12 -and $delta -gt 0.001) {
                    $chromaticPixels++
                    if ($max -eq $r) {
                        $hue = 60.0 * ((($g - $b) / $delta) % 6)
                    } elseif ($max -eq $g) {
                        $hue = 60.0 * ((($b - $r) / $delta) + 2)
                    } else {
                        $hue = 60.0 * ((($r - $g) / $delta) + 4)
                    }
                    if ($hue -lt 0) { $hue += 360.0 }

                    if ($hue -lt 15 -or $hue -ge 340) {
                        $hueBuckets['red']++
                    } elseif ($hue -lt 42) {
                        $hueBuckets['orange']++
                    } elseif ($hue -lt 68) {
                        $hueBuckets['yellow']++
                    } elseif ($hue -lt 165) {
                        $hueBuckets['green']++
                    } elseif ($hue -lt 195) {
                        $hueBuckets['cyan']++
                    } elseif ($hue -lt 258) {
                        $hueBuckets['blue']++
                    } elseif ($hue -lt 300) {
                        $hueBuckets['purple']++
                    } else {
                        $hueBuckets['pink']++
                    }
                }
            }
        }

        $avgLum = $sumLuminance / $totalPixels
        $amoledRatio = $amoledPixels / $totalPixels
        $darkRatio = $darkPixels / $totalPixels
        $lightRatio = $lightPixels / $totalPixels
        $neutralRatio = $neutralPixels / $totalPixels
        $chromaticRatio = $chromaticPixels / $totalPixels

        $tags = [System.Collections.Generic.List[string]]::new()

        # Chromatic dominant colors (only when image has meaningful color presence)
        if ($chromaticRatio -ge 0.15 -and $chromaticPixels -gt 0) {
            $sortedHues = $hueBuckets.GetEnumerator() | Sort-Object -Property Value -Descending
            $top = $sortedHues[0]
            if ($top.Value -gt 0 -and ($top.Value / $chromaticPixels) -ge 0.28) {
                $tags.Add($top.Key)
                if ($sortedHues.Count -gt 1) {
                    $second = $sortedHues[1]
                    if ($second.Value -gt 0 -and ($second.Value / $chromaticPixels) -ge 0.28 -and $second.Value -ge ($top.Value * 0.55)) {
                        $tags.Add($second.Key)
                    }
                }
            }
        }

        # Brightness / tone tags (strict thresholds so bright colored images aren't tagged dark)
        if ($amoledRatio -ge 0.45) {
            $tags.Add('amoled')
        }
        if ($avgLum -le 0.26 -or ($darkRatio -ge 0.65 -and $avgLum -le 0.35)) {
            $tags.Add('dark')
        } elseif ($avgLum -ge 0.68 -and $lightRatio -ge 0.45) {
            $tags.Add('light')
        }

        if ($neutralRatio -ge 0.85) {
            $tags.Add('monochrome')
        }

        # Fallback if no tag met strict thresholds (e.g., balanced multi-color mid-tone)
        if ($tags.Count -eq 0) {
            if ($chromaticPixels -gt 0) {
                $top = ($hueBuckets.GetEnumerator() | Sort-Object -Property Value -Descending)[0]
                if ($top.Value -gt 0) {
                    $tags.Add($top.Key)
                }
            }
            if ($tags.Count -eq 0) {
                if ($avgLum -lt 0.45) {
                    $tags.Add('dark')
                } else {
                    $tags.Add('light')
                }
            }
        }

        return ,$tags.ToArray()
    } finally {
        $bitmap.Dispose()
    }
}

foreach ($item in $wallpapers) {
    $imgFile = Join-Path $repoRoot ($item.imagePath -replace '/', '\')
    if (-not (Test-Path $imgFile)) {
        Write-Warning "Missing image: $imgFile"
        continue
    }
    $newTags = Get-DominantColorTags -ImageFilePath $imgFile
    $item.tags = $newTags
    foreach ($t in $newTags) {
        if (-not $tagCounts.ContainsKey($t)) { $tagCounts[$t] = 0 }
        $tagCounts[$t]++
    }
}

$jsonOut = $wallpapers | ConvertTo-Json -Depth 5
[System.IO.File]::WriteAllText($jsonPath, $jsonOut, [System.Text.UTF8Encoding]::new($false))

Write-Output "Re-indexed $($wallpapers.Count) wallpapers."
Write-Output "Tag distribution:"
$tagCounts.GetEnumerator() | Sort-Object -Property Value -Descending | ForEach-Object {
    Write-Output "  $($_.Key): $($_.Value)"
}
