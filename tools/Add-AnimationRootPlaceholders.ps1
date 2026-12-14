<#
.SYNOPSIS
    Adds placeholders to missing Project Zomboid animation roots reported by a client log.

.DESCRIPTION
    Reads a client console log or console/log_1.txt from the Zomboid logs.zip archive.
    By default, previews changes. Use -Apply to create the folders and their text files.

.EXAMPLE
    .\Add-AnimationRootPlaceholders.ps1 -Verbose

.EXAMPLE
    .\Add-AnimationRootPlaceholders.ps1 -LogPath "$env:USERPROFILE\Zomboid\console.txt" -Apply
#>

[CmdletBinding()]
param(
    [string]$LogPath = (Join-Path $env:USERPROFILE 'Zomboid\logs.zip'),
    [switch]$Apply
)

$ErrorActionPreference = 'Stop'
$logFile = Get-Item -LiteralPath $LogPath
$archive = $null
$reader = $null
$folders = [System.Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
$missingRootPattern = 'NoSuchFileException:\s+(?<folder>[A-Za-z]:[\\/].+[\\/]mods[\\/][^\\/]+[\\/](?:common|\d+(?:\.\d+)*)[\\/]media[\\/](?:AnimSets|actiongroups))\s+at\s'

try {
    if ($logFile.Extension -ieq '.zip') {
        Add-Type -AssemblyName System.IO.Compression.FileSystem
        $archive = [IO.Compression.ZipFile]::OpenRead($logFile.FullName)
        $entry = $archive.GetEntry('console/log_1.txt')
        if ($null -eq $entry) {
            throw "Client log console/log_1.txt is missing from $($logFile.FullName)"
        }
        $reader = [IO.StreamReader]::new($entry.Open())
    } else {
        $stream = [IO.File]::Open($logFile.FullName, 'Open', 'Read', 'ReadWrite, Delete')
        $reader = [IO.StreamReader]::new($stream)
    }

    while ($null -ne ($line = $reader.ReadLine())) {
        if ($line.Contains('AdvancedAnimator$1.visitFileFailed') -and $null -ne ($detail = $reader.ReadLine())) {
            if ($detail -match $missingRootPattern) {
                $reportedPath = $Matches.folder
                $fullPath = [IO.Path]::GetFullPath($reportedPath)
                if ($fullPath -ieq $reportedPath.Replace('/', '\')) {
                    [void]$folders.Add($fullPath)
                }
            }
        }
    }
} finally {
    if ($null -ne $reader) {
        $reader.Dispose()
    }
    if ($null -ne $archive) {
        $archive.Dispose()
    }
}

$existing = 0
$unavailable = 0
$pending = 0
$created = 0
$failed = 0

foreach ($folder in ($folders | Sort-Object)) {
    if ([IO.Directory]::Exists($folder)) {
        $existing++
        continue
    }

    $modDirectory = Split-Path -Parent (Split-Path -Parent (Split-Path -Parent $folder))
    if (-not [IO.Directory]::Exists($modDirectory)) {
        Write-Verbose "Skipped because the mod directory is absent: $folder"
        $unavailable++
        continue
    }

    if (-not $Apply) {
        Write-Verbose "Would create: $folder"
        $pending++
        continue
    }

    try {
        [void][IO.Directory]::CreateDirectory($folder)
        $placeholder = Join-Path $folder 'ApocalipseBR-AnimationRoot.txt'
        $file = [IO.File]::Open($placeholder, 'CreateNew', 'Write')
        try {
            $content = [Text.Encoding]::UTF8.GetBytes("Keeps this optional Project Zomboid animation folder in the mod package.`r`n")
            $file.Write($content, 0, $content.Length)
        } finally {
            $file.Dispose()
        }
        Write-Verbose "Created: $folder"
        $created++
    } catch {
        Write-Warning "$folder - $($_.Exception.Message)"
        $failed++
    }
}

if ($Apply) {
    Write-Host "Created $created folder(s) with placeholders. $existing already existed, $unavailable belonged to absent mods, and $failed failed."
} else {
    Write-Host "Preview found $pending folder(s) to create. $existing already existed and $unavailable belonged to absent mods. Use -Apply to make changes."
}

if ($failed -gt 0) {
    throw "Could not create all animation folder placeholders."
}
