@{
    RootModule        = 'AiCodePack.psm1'
    ModuleVersion     = '1.1.0'
    GUID              = '8f3e4a12-9b7c-4d2e-a1f0-5c8d9e2b3a4f'
    Author            = 'Roman Koff'
    CompanyName       = 'Community'
    Copyright         = '(c) 2026 Roman Koff. All rights reserved.'
    Description       = 'Lightweight PowerShell tool to pack a project directory tree into structured text files for LLM context analysis.'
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
