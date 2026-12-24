# AiCodePack

[![PowerShell Gallery Version](https://shields.io/powershellgallery/v/AiCodePack?logo=powershell&label=PSGallery&v2.1.0)](https://powershellgallery.com/packages/AiCodePack)
[![PowerShell Gallery Downloads](https://shields.io/powershellgallery/dt/AiCodePack?logo=powershell&label=Downloads&v2.1.0)](https://powershellgallery.com/packages/AiCodePack)

EN | [RU](README.ru.md)

A lightweight, fast, pure PowerShell tool (with zero Node.js or Python dependencies) for packing a project directory tree into structured text files ready for Large Language Model (LLM) context analysis.

## Features

* **Automatic Project Map (`00_Structure.txt`):** Generates a clean file tree of your entire solution respecting all exclusion rules, along with total file and estimated LLM token counts.
* **Smart Grouping & Auto-Chunking:** Splits source code into separate bundles for external files (`codebase_00_External.txt`), root files (`codebase_00_Root.txt`), and top-level directories (`codebase_<DirName>.txt`), or merges everything into a unified stream (`-SingleFile`). Automatically splits oversized bundles into numbered parts (`_001`, `_002`) based on size and file count limits without cutting files mid-content.
* **Unified `.gitignore`-Style Filtering:** Combines native `.gitignore` rules with clean `excludePatterns` (supporting directory slashes `bin/`, root anchors `/wwwroot/lib/`, wildcards `*.Designer.cs`, and negations `!important.js`), paired with a strict `includeExts` whitelist.
* **External Files Support (`externalFiles`):** Pull in shared files located outside the current directory (e.g., `../Directory.Build.props` or `../Directory.Packages.props`).
* **Token Estimation & Summary:** Calculates approximate LLM token counts per bundle and prints a clean summary table to the console.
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

*(Restart `cmd.exe` after running this. Note: because PowerShell Gallery installs modules into versioned folders like `...\AiCodePack\2.0.0`, you can alternatively copy `aipack.cmd` once into any permanent folder already in your `PATH`, such as `C:\Tools`).*

### Updating to the latest version
```powershell
Update-Module -Name AiCodePack
Remove-Module -Name AiCodePack -Force -ErrorAction SilentlyContinue
Import-Module -Name AiCodePack
Get-Module AiCodePack | Select-Object Name, Version
```

## Usage

Navigate to your project root directory and run:

```powershell
# Default run (outputs bundles into _ai-codebase)
Export-AiCodebase

# Using the short alias
aipack

# Pack the entire codebase into a unified stream (codebase_All.txt or _001, _002 parts)
aipack -SingleFile

# Include external files from parent or sibling directories
aipack -ExternalFiles "../Directory.Build.props", "../Directory.Packages.props"

# Ignore root .gitignore rules for a single run
aipack -NoGitignore

# Customize chunk size (in KB) and max files per bundle (0 disables limit)
aipack -MaxFileSizeKB 150 -MaxFilesPerChunk 25

# Specify a custom output directory
aipack -OutputDir "_context"

# Generate a default aipack.config.json template in the current directory
aipack -Init
```

## Configuration (`aipack.config.json`)

Running `aipack -Init` creates a clean configuration template in your project root. All exclusion rules in `excludePatterns` follow standard `.gitignore` syntax:

```json
{
  "outputDir": "_ai-codebase",
  "maxFileSizeKB": 250,
  "maxFilesPerChunk": 40,
  "useGitignore": true,
  "externalFiles": [
    "../Directory.Build.props",
    "../Directory.Packages.props"
  ],
  "includeExts": [
    ".cs", ".cshtml", ".razor", ".fs", ".vb",
    ".csproj", ".fsproj", ".vbproj", ".sln", ".slnx",
    ".props", ".targets", ".resx",
    ".html", ".htm", ".css", ".scss", ".sass", ".less",
    ".js", ".mjs", ".cjs", ".jsx", ".ts", ".mts", ".tsx",
    ".vue", ".svelte", ".astro",
    ".json", ".jsonc", ".xml", ".xsd", ".xsl", ".xslt",
    ".yml", ".yaml", ".toml", ".ini", ".env", ".config",
    ".md", ".mdx", ".txt", ".sql", ".graphql", ".gql", ".proto", ".http",
    ".ps1", ".psm1", ".psd1", ".sh", ".bash", ".zsh", ".cmd", ".bat",
    ".dockerfile", ".tf", ".hcl",
    ".py", ".pyi", ".go", ".mod", ".sum", ".rs",
    ".java", ".kt", ".kts", ".scala", ".gradle",
    ".c", ".h", ".cpp", ".hpp", ".cc", ".cxx",
    ".php", ".rb", ".swift", ".dart", ".lua", ".r"
  ],
  "excludePatterns": [
    "bin/", "obj/", ".vs/", ".git/", ".github/", ".idea/", ".vscode/",
    "node_modules/", "packages/", "TestResults/", "logs/", "_temp/",
    "dist/", "build/", "out/", "target/", ".next/", ".nuxt/",
    "__pycache__/", ".venv/", "venv/", ".pytest_cache/", ".mypy_cache/", "*.egg-info/",
    "/wwwroot/lib/",
    "*.Designer.cs", "*.g.cs", "*.g.i.cs", "*.min.js", "*.min.css",
    "*.dll", "*.exe", "*.pdb", "*.map", "*.pyc", "*.pyo",
    "package-lock.json", "yarn.lock", "pnpm-lock.yaml", "Cargo.lock", "poetry.lock", "aipack.cmd"
  ],
  "forceIncludeNames": [
    "llms.txt", ".editorconfig", "Dockerfile", "Makefile", ".gitignore", ".gitattributes"
  ]
}
```

## License

MIT © [Roman Koff](LICENSE)
