@{
    RootModule        = 'AiCodePack.psm1'
    ModuleVersion     = '2.0.1'
    GUID              = '8f3e4a12-9b7c-4d2e-a1f0-5c8d9e2b3a4f'
    Author            = 'Roman Koff'
    CompanyName       = 'Community'
    Copyright         = '(c) 2026 Roman Koff. All rights reserved.'

    Description       = 'Lightweight, zero-dependency pure PowerShell tool (Export-AiCodebase / aipack) to pack a project directory tree into structured, chunked text files for LLM context analysis. Features unified .gitignore-style filtering, external file inclusion, token estimation, and a Windows CMD wrapper.'

    PrivateData       = @{
        PSData = @{
            Tags         = @('LLM', 'AI', 'Codebase', 'Context', 'Packer', 'DeveloperTools', 'DotNet')
            LicenseUri   = 'https://github.com/RomanKoff/AiCodePack/blob/main/LICENSE'
            ProjectUri   = 'https://github.com/RomanKoff/AiCodePack'
            ReleaseNotes = 'v2.0.1: Added full package metadata, ProjectUri, LicenseUri, and ReleaseNotes to PowerShell Gallery listing.'
        }
    }

    PowerShellVersion = '5.1'

    FunctionsToExport = @('Export-AiCodebase')
    CmdletsToExport   = @()
    VariablesToExport = @()
    AliasesToExport   = @('aipack')

    FileList          = @(
        'AiCodePack.psd1',
        'AiCodePack.psm1',
        'aipack.cmd'
    )

    PrivateData       = @{
        PSData = @{
            Tags       = @('LLM', 'AI', 'Codebase', 'Context', 'Packer', 'DeveloperTools', 'DotNet')
            LicenseUri = 'https://github.com/RomanKoff/AiCodePack/blob/main/LICENSE'
            ProjectUri = 'https://github.com/RomanKoff/AiCodePack'
        }
    }
}
