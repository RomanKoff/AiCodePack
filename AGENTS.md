# AGENTS.md

## Project Overview
**AiCodePack** is a zero-dependency, pure PowerShell module (`Export-AiCodebase` / alias `aipack`) designed to pack a project's directory tree and source files into structured text bundles optimized for Large Language Model (LLM) context analysis.

## Architecture & Repository Layout
- `AiCodePack/AiCodePack.psd1` — PowerShell module manifest (exports `Export-AiCodebase` and alias `aipack`, compatible with PowerShell 5.1+).
- `AiCodePack/AiCodePack.psm1` — Core implementation: configuration merging, unified `.gitignore`-style rule compiler (`ConvertTo-IgnoreRule`), external file resolution, chunking by size/file limits, token estimation, and summary generation.
- `AiCodePack/aipack.cmd` — Windows Command Prompt (`cmd.exe`) wrapper invoking `Export-AiCodebase`.
- `.github/workflows/publish.yml` — CI/CD workflow running `PSScriptAnalyzer` and publishing to PowerShell Gallery on `v*` git tags.
- `README.md` / `README.ru.md` — Bilingual documentation (English and Russian).

## Coding Conventions & Constraints
- **Zero External Dependencies:** Must run on pure PowerShell without requiring Node.js, Python, or external binaries.
- **Unified Filtering Model (v2.0+):** All exclusions (directories, relative paths, file wildcards, negations) must go through the unified `.gitignore`-style rule engine (`ConvertTo-IgnoreRule`), paired with the `includeExts` whitelist and `forceIncludeNames`.
- **Cross-Version Compatibility:** Maintain strict compatibility with **Windows PowerShell 5.1** (.NET Framework) as well as **PowerShell 7+** (.NET Core). Avoid PowerShell 7-only syntax (such as ternary `?:`, null-coalescing `??`, or ambiguous `.Split()` overloads without explicit `[char[]]`).
- **Linter Compliance:** All changes inside `AiCodePack/` must pass `Invoke-ScriptAnalyzer -Path ./AiCodePack -Severity Error` without errors.
- **File Encoding:** Always read and write files using UTF-8 (`-Encoding utf8`).

## Release & Testing Workflow
1. Test local changes before committing:
   ```powershell
   Import-Module ./AiCodePack/AiCodePack.psd1 -Force
   Export-AiCodebase
   ```
2. Run `PSScriptAnalyzer` to verify there are no lint errors.
3. Bump `ModuleVersion` in `AiCodePack/AiCodePack.psd1`, update `README.md` and `README.ru.md` if CLI flags or config fields changed, and push a matching `vX.Y.Z` git tag to trigger PowerShell Gallery publication.
