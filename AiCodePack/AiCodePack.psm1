function Export-AiCodebase {
    <#
    .SYNOPSIS
        Packs a project directory tree into structured text files for LLM context analysis.
    .DESCRIPTION
        Scans the current working directory, generates a full file tree (00_Structure.txt),
        and bundles source files into structured text chunks grouped by top-level directories
        or into a single stream. Supports .gitignore rules, aipack.config.json, external files,
        auto-chunking, and approximate token estimation.
    .PARAMETER OutputDir
        Target output directory name or relative path. Defaults to '_ai-codebase'.
    .PARAMETER ConfigPath
        Path to the JSON configuration file. Defaults to 'aipack.config.json' in the current directory.
    .PARAMETER ExternalFiles
        Optional list of relative paths to external files outside the current directory (e.g. '../Directory.Build.props').
    .PARAMETER MaxFileSizeKB
        Maximum size of a single output bundle in KB before splitting into _001, _002 parts. 0 disables limit.
    .PARAMETER MaxFilesPerChunk
        Maximum number of source files per output bundle before splitting. 0 disables limit.
    .PARAMETER SingleFile
        If specified, packs all matching files into a unified stream (codebase_All.txt / codebase_All_001.txt).
    .PARAMETER NoGitignore
        If specified, ignores the root .gitignore file even if useGitignore is enabled in config.
    .PARAMETER Init
        Generates a default 'aipack.config.json' file in the current working directory and exits.
    .EXAMPLE
        Export-AiCodebase
    .EXAMPLE
        aipack -ExternalFiles "../Directory.Build.props", "../Directory.Packages.props"
    #>
    [CmdletBinding()]
    param (
        [string]$OutputDir = "_ai-codebase",
        [string]$ConfigPath = "aipack.config.json",
        [string[]]$ExternalFiles = @(),
        [int]$MaxFileSizeKB = 250,
        [int]$MaxFilesPerChunk = 40,
        [switch]$SingleFile,
        [switch]$NoGitignore,
        [switch]$Init
    )

    $rootPath = $PWD.Path

    # Default configuration
    $config = [ordered]@{
        outputDir         = $OutputDir
        maxFileSizeKB     = $MaxFileSizeKB
        maxFilesPerChunk  = $MaxFilesPerChunk
        useGitignore      = $true
        externalFiles     = @()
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
            "package-lock.json", "yarn.lock", "aipack.cmd"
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
    $effectiveUseGitignore = if ($NoGitignore) { $false } else { [bool]$config.useGitignore }
    $maxBytes = $effectiveMaxKB * 1024

    $effectiveExternalPaths = @($config.externalFiles)
    if ($PSBoundParameters.ContainsKey('ExternalFiles')) {
        $effectiveExternalPaths += $ExternalFiles
    }

    $outDirFullPath = if ([System.IO.Path]::IsPathRooted($effectiveOutDirName)) {
        $effectiveOutDirName
    }
    else {
        Join-Path $rootPath $effectiveOutDirName
    }

    # Helper to compute clean relative path (supports ../ for parent directories)
    function Get-RelativePathFromRoot {
        param ([string]$TargetFullPath)
        $rootUri = New-Object System.Uri(($rootPath.TrimEnd('\') + '\'))
        $targetUri = New-Object System.Uri($TargetFullPath)
        return [System.Uri]::UnescapeDataString($rootUri.MakeRelativeUri($targetUri).ToString()).Replace('/', '\')
    }

    # Resolve external files
    $resolvedExternalFiles = [System.Collections.Generic.List[System.IO.FileInfo]]::new()
    $seenExternalFullPaths = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::OrdinalIgnoreCase)

    foreach ($extRel in $effectiveExternalPaths) {
        if ([string]::IsNullOrWhiteSpace($extRel)) { continue }
        $candidateFull = [System.IO.Path]::GetFullPath((Join-Path $rootPath $extRel))
        if ((Test-Path $candidateFull -PathType Leaf) -and $seenExternalFullPaths.Add($candidateFull)) {
            $resolvedExternalFiles.Add((Get-Item $candidateFull))
        }
        else {
            Write-Warning "External file not found: $extRel"
        }
    }

    # Parse .gitignore rules if enabled
    $gitignoreRules = @()
    $gitignorePath = Join-Path $rootPath ".gitignore"
    if ($effectiveUseGitignore -and (Test-Path $gitignorePath)) {
        $rawLines = Get-Content -Path $gitignorePath -Encoding utf8
        foreach ($line in $rawLines) {
            $trimmed = $line.Trim()
            if ([string]::IsNullOrWhiteSpace($trimmed) -or $trimmed.StartsWith("#")) { continue }

            $isNegation = $false
            if ($trimmed.StartsWith("!")) {
                $isNegation = $true
                $trimmed = $trimmed.Substring(1).Trim()
            }

            $dirOnly = $trimmed.EndsWith("/")
            $cleanPattern = $trimmed.Trim([char[]]@('\', '/')).Replace('\', '/')
            if ([string]::IsNullOrWhiteSpace($cleanPattern)) { continue }

            $isAnchored = $trimmed.StartsWith("/") -or ($cleanPattern.IndexOf('/') -ge 0)

            $regexBody = [regex]::Escape($cleanPattern)
            $regexBody = $regexBody.Replace('\*\*/', '(.+/)?').Replace('/\*\*', '(/.+)?').Replace('\*\*', '.*')
            $regexBody = $regexBody.Replace('\*', '[^/]*').Replace('\?', '[^/]')

            $fullRegex = if ($isAnchored) {
                "^$regexBody(/.*)?$"
            }
            else {
                "(^|.*/)$regexBody(/.*)?$"
            }

            $gitignoreRules += [PSCustomObject]@{
                Regex      = $fullRegex
                IsNegation = $isNegation
                DirOnly    = $dirOnly
            }
        }
        Write-Host "Applied .gitignore rules ($($gitignoreRules.Count) patterns)" -ForegroundColor Cyan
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

    $configFileName = [System.IO.Path]::GetFileName($fullConfigPath)

    function Test-IsExcludedPath {
        param (
            [string]$FullPath,
            [bool]$IsDirectory = $false
        )

        if ($FullPath.StartsWith($outDirFullPath, [System.StringComparison]::OrdinalIgnoreCase)) {
            return $true
        }

        if ($FullPath.Equals($fullConfigPath, [System.StringComparison]::OrdinalIgnoreCase)) {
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

        if ($gitignoreRules.Count -gt 0) {
            $unixRelPath = $relPath.Replace('\', '/')
            $ignoredByGit = $false
            foreach ($rule in $gitignoreRules) {
                if ($rule.DirOnly -and (-not $IsDirectory)) {
                    $parentDir = [System.IO.Path]::GetDirectoryName($unixRelPath)
                    if ([string]::IsNullOrEmpty($parentDir)) { continue }
                    if ($parentDir.Replace('\', '/') -match $rule.Regex) {
                        $ignoredByGit = -not $rule.IsNegation
                    }
                }
                else {
                    if ($unixRelPath -match $rule.Regex) {
                        $ignoredByGit = -not $rule.IsNegation
                    }
                }
            }
            if ($ignoredByGit) { return $true }
        }

        return $false
    }

    function Test-IsExcludedFile {
        param ([System.IO.FileInfo]$File)

        if (Test-IsExcludedPath -FullPath $File.FullName -IsDirectory $false) { return $true }

        $name = $File.Name
        $ext = $File.Extension

        if ($name -ieq $configFileName -or $name -ieq "aipack.config.json") { return $true }
        if ($config.forceExcludeNames -contains $name) { return $true }

        foreach ($pattern in $config.excludePatterns) {
            if ($name -like $pattern) { return $true }
        }

        if ($config.forceIncludeNames -contains $name) { return $false }

        if ($config.excludeExts -contains $ext) { return $true }

        return $false
    }

    function Test-ShouldIncludeFile {
        param ([System.IO.FileInfo]$File)

        if (Test-IsExcludedFile -File $File) { return $false }

        if ($config.forceIncludeNames -contains $File.Name) { return $true }

        return ($config.includeExts -contains $File.Extension)
    }

    function Get-EstimatedTokens {
        param ([string]$Text)
        if ([string]::IsNullOrEmpty($Text)) { return 0 }
        return [int][Math]::Ceiling($Text.Length / 3.8)
    }

    # Prepare output directory
    if (Test-Path $outDirFullPath) {
        Remove-Item -Path "$outDirFullPath\*" -Force -Recurse
    }
    else {
        New-Item -ItemType Directory -Path $outDirFullPath | Out-Null
    }

    $script:bundleStats = @()

    function Write-ChunkedFiles {
        param (
            [System.IO.FileInfo[]]$Files,
            [string]$BaseName
        )

        if (-not $Files -or $Files.Count -eq 0) { return }

        $chunkIndex = 1
        $currentFilesCount = 0
        $currentBytes = 0
        $currentTokens = 0
        $isSplit = $false
        $currentOutFile = Join-Path $outDirFullPath "$BaseName.txt"

        foreach ($file in $Files) {
            $relPath = Get-RelativePathFromRoot -TargetFullPath $file.FullName
            $rawContent = Get-Content -Path $file.FullName -Raw -Encoding utf8
            if ($null -eq $rawContent) { $rawContent = "" }

            $header = "`n================================================================================`nFILE: $relPath`n================================================================================"
            $entryText = "$header`n$rawContent"
            $entryBytes = [System.Text.Encoding]::UTF8.GetByteCount($entryText)
            $entryTokens = Get-EstimatedTokens -Text $entryText

            $exceedsSize = ($maxBytes -gt 0) -and (($currentBytes + $entryBytes) -gt $maxBytes)
            $exceedsCount = ($effectiveMaxFiles -gt 0) -and (($currentFilesCount + 1) -gt $effectiveMaxFiles)

            if ($currentFilesCount -gt 0 -and ($exceedsSize -or $exceedsCount)) {
                $script:bundleStats += [PSCustomObject]@{
                    Bundle   = [System.IO.Path]::GetFileName($(if (-not $isSplit) { "$BaseName`_001.txt" } else { $currentOutFile }))
                    Files    = $currentFilesCount
                    SizeKB   = [Math]::Round($currentBytes / 1KB, 1)
                    EstToken = $currentTokens
                }

                if (-not $isSplit) {
                    $firstChunkPath = Join-Path $outDirFullPath ("{0}_001.txt" -f $BaseName)
                    Move-Item -Path $currentOutFile -Destination $firstChunkPath -Force
                    $isSplit = $true
                }

                $chunkIndex++
                $currentOutFile = Join-Path $outDirFullPath ("{0}_{1:D3}.txt" -f $BaseName, $chunkIndex)
                $currentFilesCount = 0
                $currentBytes = 0
                $currentTokens = 0
            }

            $header | Out-File -FilePath $currentOutFile -Append -Encoding utf8
            $rawContent | Out-File -FilePath $currentOutFile -Append -Encoding utf8

            $currentFilesCount++
            $currentBytes += $entryBytes
            $currentTokens += $entryTokens
        }

        if ($currentFilesCount -gt 0) {
            $script:bundleStats += [PSCustomObject]@{
                Bundle   = [System.IO.Path]::GetFileName($currentOutFile)
                Files    = $currentFilesCount
                SizeKB   = [Math]::Round($currentBytes / 1KB, 1)
                EstToken = $currentTokens
            }
        }
    }

    # 1. Collect structure map
    $structFile = Join-Path $outDirFullPath "00_Structure.txt"
    $externalTreeLines = @($resolvedExternalFiles | ForEach-Object { Get-RelativePathFromRoot -TargetFullPath $_.FullName })
    $localTreeLines = @(Get-ChildItem -Path $rootPath -Recurse -File | Where-Object { -not (Test-IsExcludedFile -File $_) } | ForEach-Object {
            $_.FullName.Replace($rootPath + "\", "")
        })
    $treeLines = $externalTreeLines + $localTreeLines

    if ($SingleFile) {
        $localFiles = @(Get-ChildItem -Path $rootPath -Recurse -File | Where-Object { Test-ShouldIncludeFile $_ })
        $allFiles = @($resolvedExternalFiles) + $localFiles
        Write-ChunkedFiles -Files $allFiles -BaseName "codebase_All"
    }
    else {
        # 2. External files
        if ($resolvedExternalFiles.Count -gt 0) {
            Write-ChunkedFiles -Files $resolvedExternalFiles.ToArray() -BaseName "codebase_00_External"
        }

        # 3. Root files
        $rootFiles = @(Get-ChildItem -Path $rootPath -File | Where-Object { Test-ShouldIncludeFile $_ })
        Write-ChunkedFiles -Files $rootFiles -BaseName "codebase_00_Root"

        # 4. Top-level directories
        Get-ChildItem -Path $rootPath -Directory | Where-Object { -not (Test-IsExcludedPath -FullPath $_.FullName -IsDirectory $true) } | ForEach-Object {
            $dirName = $_.Name
            $dirFiles = @(Get-ChildItem -Path $_.FullName -Recurse -File | Where-Object { Test-ShouldIncludeFile $_ })
            Write-ChunkedFiles -Files $dirFiles -BaseName "codebase_$dirName"
        }
    }

    # Write 00_Structure.txt with summary header
    $totalFiles = ($script:bundleStats | Measure-Object -Property Files -Sum).Sum
    $totalTokens = ($script:bundleStats | Measure-Object -Property EstToken -Sum).Sum
    $summaryHeader = @(
        "# AI CODEBASE SUMMARY"
        "# Packed files: $totalFiles | Estimated tokens: ~$totalTokens"
        "# ================================================================================"
        ""
    )
    ($summaryHeader + $treeLines) | Out-File -FilePath $structFile -Encoding utf8

    # Print summary table to console
    if ($script:bundleStats.Count -gt 0) {
        $script:bundleStats | Format-Table -AutoSize
        Write-Host "Total packed files: $totalFiles | Estimated tokens: ~$totalTokens" -ForegroundColor Yellow
    }
    Write-Host "Done! Codebase packed into: $outDirFullPath" -ForegroundColor Green
}

New-Alias -Name "aipack" -Value "Export-AiCodebase" -Force

Export-ModuleMember -Function Export-AiCodebase -Alias aipack
