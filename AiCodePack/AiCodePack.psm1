function Export-AiCodebase {
    <#
    .SYNOPSIS
        Packs a project directory tree into structured text files for LLM context analysis.
    .DESCRIPTION
        Scans the current working directory, generates a full file tree (00_Structure.txt),
        and bundles source files into structured text chunks grouped by top-level directories
        or into a single stream, automatically splitting oversized bundles into numbered parts.
    .PARAMETER OutputDir
        Target output directory name or relative path. Defaults to '_ai-codebase'.
    .PARAMETER ConfigPath
        Path to the JSON configuration file. Defaults to 'aipack.config.json' in the current directory.
    .PARAMETER MaxFileSizeKB
        Maximum size of a single output bundle in KB before splitting into _001, _002 parts. 0 disables limit.
    .PARAMETER MaxFilesPerChunk
        Maximum number of source files per output bundle before splitting. 0 disables limit.
    .PARAMETER SingleFile
        If specified, packs all matching files into a unified stream (codebase_All.txt / codebase_All_001.txt).
    .PARAMETER Init
        Generates a default 'aipack.config.json' file in the current working directory and exits.
    .EXAMPLE
        Export-AiCodebase
    .EXAMPLE
        aipack -MaxFileSizeKB 150 -MaxFilesPerChunk 25
    #>
    [CmdletBinding()]
    param (
        [string]$OutputDir = "_ai-codebase",
        [string]$ConfigPath = "aipack.config.json",
        [int]$MaxFileSizeKB = 250,
        [int]$MaxFilesPerChunk = 40,
        [switch]$SingleFile,
        [switch]$Init
    )

    $rootPath = $PWD.Path

    # Default configuration
    $config = [ordered]@{
        outputDir         = $OutputDir
        maxFileSizeKB     = $MaxFileSizeKB
        maxFilesPerChunk  = $MaxFilesPerChunk
        excludeDirs       = @(
            "bin", "obj", ".vs", ".git", ".github", ".idea",
            "node_modules", "packages", "TestResults", "logs", "_temp"
        )
        excludePaths      = @(
            "wwwroot/lib"
        )
        includeExts       = @(
            ".cs", ".cshtml", ".razor", ".csproj", ".sln", ".slnx",
            ".props", ".targets", ".json", ".xml",
            ".resx", ".js", ".css", ".scss", ".ts", ".html", ".md",
            ".ps1", ".psm1", ".psd1"
        )
        excludeExts       = @(
            ".dll", ".exe", ".pdb", ".map"
        )
        excludePatterns   = @(
            "*.Designer.cs", "*.g.cs", "*.g.i.cs", "*.min.js", "*.min.css"
        )
        forceIncludeNames = @(
            "llms.txt", ".editorconfig"
        )
        forceExcludeNames = @(
            "package-lock.json", "yarn.lock", "aipack.config.json", "aipack.cmd"
        )
    }

    $fullConfigPath = if ([System.IO.Path]::IsPathRooted($ConfigPath)) {
        $ConfigPath
    }
    else {
        Join-Path $rootPath $ConfigPath
    }

    # Handle -Init switch
    if ($Init) {
        if (Test-Path $fullConfigPath) {
            Write-Warning "Configuration file already exists: $fullConfigPath"
            return
        }
        $config | ConvertTo-Json -Depth 5 | Out-File -FilePath $fullConfigPath -Encoding utf8
        Write-Host "Created default configuration: $fullConfigPath" -ForegroundColor Green
        return
    }

    # Load and merge user config if present
    if (Test-Path $fullConfigPath) {
        try {
            $userConfig = Get-Content -Path $fullConfigPath -Raw -Encoding utf8 | ConvertFrom-Json
            foreach ($prop in $userConfig.PSObject.Properties) {
                if ($config.Contains($prop.Name)) {
                    $config[$prop.Name] = $prop.Value
                }
            }
            Write-Host "Loaded configuration from: $ConfigPath" -ForegroundColor Cyan
        }
        catch {
            Write-Error "Failed to parse configuration file '$fullConfigPath': $_"
            return
        }
    }

    # CLI parameters override config values if explicitly passed
    $effectiveOutDirName = if ($PSBoundParameters.ContainsKey('OutputDir')) { $OutputDir } else { $config.outputDir }
    $effectiveMaxKB = if ($PSBoundParameters.ContainsKey('MaxFileSizeKB')) { $MaxFileSizeKB } else { [int]$config.maxFileSizeKB }
    $effectiveMaxFiles = if ($PSBoundParameters.ContainsKey('MaxFilesPerChunk')) { $MaxFilesPerChunk } else { [int]$config.maxFilesPerChunk }
    $maxBytes = $effectiveMaxKB * 1024

    $outDirFullPath = if ([System.IO.Path]::IsPathRooted($effectiveOutDirName)) {
        $effectiveOutDirName
    }
    else {
        Join-Path $rootPath $effectiveOutDirName
    }

    # Prepare exclusion lists
    $allExcludeDirNames = @($config.excludeDirs)
    if (-not [System.IO.Path]::IsPathRooted($effectiveOutDirName)) {
        $topOutSegment = $effectiveOutDirName.Trim([char[]]@('\', '/')).Split([char[]]@('\', '/'))[0]
        if ($topOutSegment -and ($allExcludeDirNames -notcontains $topOutSegment)) {
            $allExcludeDirNames += $topOutSegment
        }
    }

    $normalizedExcludePaths = @($config.excludePaths) | ForEach-Object {
        $_.Trim([char[]]@('\', '/')).Replace('/', '\')
    } | Where-Object { $_ -ne '' }

    function Test-IsExcludedPath {
        param ([string]$FullPath)

        if ($FullPath.StartsWith($outDirFullPath, [System.StringComparison]::OrdinalIgnoreCase)) {
            return $true
        }

        $relPath = $FullPath.Replace($rootPath + "\", "")
        $segments = $relPath.Split('\')

        foreach ($segment in $segments) {
            if ($allExcludeDirNames -contains $segment) { return $true }
        }

        foreach ($exPath in $normalizedExcludePaths) {
            if ($relPath -eq $exPath -or $relPath.StartsWith("$exPath\", [System.StringComparison]::OrdinalIgnoreCase)) {
                return $true
            }
        }

        return $false
    }

    function Test-ShouldIncludeFile {
        param ([System.IO.FileInfo]$File)

        if (Test-IsExcludedPath $File.FullName) { return $false }

        $name = $File.Name
        $ext = $File.Extension

        if ($config.forceExcludeNames -contains $name) { return $false }

        foreach ($pattern in $config.excludePatterns) {
            if ($name -like $pattern) { return $false }
        }

        if ($config.forceIncludeNames -contains $name) { return $true }

        if ($config.excludeExts -contains $ext) { return $false }

        return ($config.includeExts -contains $ext)
    }

    function Write-ChunkedFiles {
        param (
            [System.IO.FileInfo[]]$Files,
            [string]$BaseName
        )

        if (-not $Files -or $Files.Count -eq 0) { return }

        $chunkIndex = 1
        $currentFilesCount = 0
        $currentBytes = 0
        $isSplit = $false
        $currentOutFile = Join-Path $outDirFullPath "$BaseName.txt"

        foreach ($file in $Files) {
            $relPath = $file.FullName.Replace($rootPath + "\", "")
            $rawContent = Get-Content -Path $file.FullName -Raw -Encoding utf8
            if ($null -eq $rawContent) { $rawContent = "" }

            $header = "`n================================================================================`nFILE: $relPath`n================================================================================"
            $entryText = "$header`n$rawContent"
            $entryBytes = [System.Text.Encoding]::UTF8.GetByteCount($entryText)

            $exceedsSize = ($maxBytes -gt 0) -and (($currentBytes + $entryBytes) -gt $maxBytes)
            $exceedsCount = ($effectiveMaxFiles -gt 0) -and (($currentFilesCount + 1) -gt $effectiveMaxFiles)

            if ($currentFilesCount -gt 0 -and ($exceedsSize -or $exceedsCount)) {
                if (-not $isSplit) {
                    $firstChunkPath = Join-Path $outDirFullPath ("{0}_001.txt" -f $BaseName)
                    Move-Item -Path $currentOutFile -Destination $firstChunkPath -Force
                    $isSplit = $true
                }

                $chunkIndex++
                $currentOutFile = Join-Path $outDirFullPath ("{0}_{1:D3}.txt" -f $BaseName, $chunkIndex)
                $currentFilesCount = 0
                $currentBytes = 0
            }

            $header | Out-File -FilePath $currentOutFile -Append -Encoding utf8
            $rawContent | Out-File -FilePath $currentOutFile -Append -Encoding utf8

            $currentFilesCount++
            $currentBytes += $entryBytes
        }
    }

    # Prepare output directory
    if (Test-Path $outDirFullPath) {
        Remove-Item -Path "$outDirFullPath\*" -Force -Recurse
    }
    else {
        New-Item -ItemType Directory -Path $outDirFullPath | Out-Null
    }

    # 1. Project structure map
    $structFile = Join-Path $outDirFullPath "00_Structure.txt"
    Get-ChildItem -Path $rootPath -Recurse -File | Where-Object { -not (Test-IsExcludedPath $_.FullName) } | ForEach-Object {
        $_.FullName.Replace($rootPath + "\", "")
    } | Out-File -FilePath $structFile -Encoding utf8

    if ($SingleFile) {
        $allFiles = @(Get-ChildItem -Path $rootPath -Recurse -File | Where-Object { Test-ShouldIncludeFile $_ })
        Write-ChunkedFiles -Files $allFiles -BaseName "codebase_All"
    }
    else {
        # 2. Root files
        $rootFiles = @(Get-ChildItem -Path $rootPath -File | Where-Object { Test-ShouldIncludeFile $_ })
        Write-ChunkedFiles -Files $rootFiles -BaseName "codebase_00_Root"

        # 3. Top-level directories
        Get-ChildItem -Path $rootPath -Directory | Where-Object { -not (Test-IsExcludedPath $_.FullName) } | ForEach-Object {
            $dirName = $_.Name
            $dirFiles = @(Get-ChildItem -Path $_.FullName -Recurse -File | Where-Object { Test-ShouldIncludeFile $_ })
            Write-ChunkedFiles -Files $dirFiles -BaseName "codebase_$dirName"
        }
    }

    Write-Host "Done! Codebase packed into: $outDirFullPath" -ForegroundColor Green
}

New-Alias -Name "aipack" -Value "Export-AiCodebase" -Force

Export-ModuleMember -Function Export-AiCodebase -Alias aipack
