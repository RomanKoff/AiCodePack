# AiCodePack

EN | [RU](README.ru.md)

A lightweight, fast, pure PowerShell tool (with zero Node.js or Python dependencies) for packing a project directory tree into structured text files ready for Large Language Model (LLM) context analysis.

## Features

* **Automatic Project Map (`00_Structure.txt`):** Generates a clean file tree of your entire solution respecting all exclusion filters.
* **Smart Grouping:** Splits source code into separate bundles for root files (`codebase_00_Root.txt`) and top-level directories (`codebase_<DirName>.txt`), or merges everything into a single file (`-SingleFile`).
* **Flexible Filtering:** Supports exclusions by global directory names, exact relative paths, file extensions, filename wildcards (`*.Designer.cs`, `*.g.cs`), and force-include lists (`llms.txt`).
* **Local Configuration (`aipack.config.json`):** Customize rules per repository with a single `aipack -Init` command.
* **CMD Wrapper (`aipack.cmd`):** Run codebase packing directly from Windows Command Prompt (`cmd.exe`) without manually invoking PowerShell.

## Installation

### From PowerShell Gallery
```powershell
Install-Module -Name AiCodePack -Scope CurrentUser
