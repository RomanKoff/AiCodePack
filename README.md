# AiCodePack

EN | [RU](README.ru.md)

A lightweight, fast, pure PowerShell tool (with zero Node.js or Python dependencies) for packing a project directory tree into structured text files ready for Large Language Model (LLM) context analysis.

## Features

* **Automatic Project Map (`00_Structure.txt`):** Generates a clean file tree of your entire solution respecting all exclusion filters.
* **Smart Grouping & Auto-Chunking:** Splits source code into separate bundles for root files (`codebase_00_Root.txt`) and top-level directories (`codebase_<DirName>.txt`), or merges everything into a unified stream (`-SingleFile`). Automatically splits oversized bundles into numbered parts (`_001`, `_002`) based on size and file count limits without cutting files mid-content.
* **Flexible Filtering:** Supports exclusions by global directory names, exact relative paths, file extensions, filename wildcards (`*.Designer.cs`, `*.g.cs`), and force-include lists (`llms.txt`).
* **External Files Support (`externalFiles`):** Pull in shared files located outside the current directory (e.g., `../Directory.Build.props` or `../Directory.Packages.props`) into a dedicated `codebase_00_External.txt` bundle.
* **`.gitignore` Support:** Automatically respects rules from the root `.gitignore` file (can be disabled via `-NoGitignore` or `"useGitignore": false`).
* **Token Estimation & Summary:** Calculates approximate LLM token counts per bundle, prints a summary table to the console, and embeds total stats into `00_Structure.txt`.
* **Local Configuration (`aipack.config.json`):** Customize rules per repository with a single `aipack -Init` command.
* **CMD Wrapper (`aipack.cmd`):** Run codebase packing directly from Windows Command Prompt (`cmd.exe`) without manually invoking PowerShell.

## Installation

### From PowerShell Gallery
```powershell
Install-Module -Name AiCodePack -Scope CurrentUser
```

*(If Windows blocks script execution on first run, allow local/signed scripts once via: `Set-ExecutionPolicy RemoteSigned -Scope CurrentUser`).*

### Using `aipack.cmd` from `cmd.exe` (Optional)
In PowerShell, `Export-AiCodebase` and `aipack` are immediately available in any folder. To make `aipack.cmd` globally accessible from classic `cmd.exe` as well, run this one-liner in PowerShell to add the installed module folder to your User `PATH`:

```powershell
\$cmdDir = Split-Path (Get-Module -ListAvailable AiCodePack | Select-Object -First 1).Path
\$userPath = [Environment]::GetEnvironmentVariable("Path", "User")
if (userPath -notlike "*cmdDir*") {
    [Environment]::SetEnvironmentVariable("Path", "userPath;cmdDir", "User")
    Write-Host "Added to User PATH: \$cmdDir" -ForegroundColor Green
}
```

*(Restart `cmd.exe` after running this. Note: because PowerShell Gallery installs modules into versioned folders like `...\AiCodePack\1.0.0`, you can alternatively copy `aipack.cmd` once into any permanent folder already in your `PATH`, such as `C:\Tools`).*

## Usage

Navigate to your project root directory and run:

```powershell
# Default run (outputs bundles into _ai-codebase)
Export-AiCodebase

# Using the short alias
aipack

# Pack the entire codebase into a unified stream (codebase_All.txt or _001, _002 parts)
aipack -SingleFile

# Ignore .gitignore rules for a single run
aipack -NoGitignore

# Include external files from parent or sibling directories
aipack -ExternalFiles "../Directory.Build.props", "../Directory.Packages.props"

# Customize chunk size (in KB) and max files per bundle (0 disables limit)
aipack -MaxFileSizeKB 150 -MaxFilesPerChunk 25

# Specify a custom output directory
aipack -OutputDir "_context"

# Generate a default aipack.config.json template in the current directory
aipack -Init
```

## Configuration (`aipack.config.json`)

Running `aipack -Init` creates a configuration template in your project root where you can override any default filter or chunking limit:

```json
{
  "outputDir": "_ai-codebase",
  "maxFileSizeKB": 250,
  "maxFilesPerChunk": 40,
  "useGitignore": true,
  "externalFiles": [ "../Directory.Build.props", "../Directory.Packages.props" ],
  "excludeDirs": [ "bin", "obj", ".vs", ".git", "node_modules" ],
  "excludePaths": [ "wwwroot/lib", "src/Web/wwwroot/vendor" ],
  "includeExts": [ ".cs", ".cshtml", ".razor", ".csproj", ".sln", ".json", ".xml", ".resx", ".js", ".css", ".ts", ".md", ".ps1", ".psm1", ".psd1" ],
  "excludeExts": [ ".dll", ".exe", ".pdb", ".map" ],
  "excludePatterns": [ "*.Designer.cs", "*.g.cs", "*.g.i.cs", "*.min.js", "*.min.css" ],
  "forceIncludeNames": [ "llms.txt", ".editorconfig" ],
  "forceExcludeNames": [ "package-lock.json", "yarn.lock" ]
}
```

## License

MIT © [RomanKoff](./LICENSE)
