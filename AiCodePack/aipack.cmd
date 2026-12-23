@echo off
setlocal

:: Prefer PowerShell 7+ (pwsh) if installed, fallback to Windows PowerShell 5.1
where pwsh >nul 2>nul
if %errorlevel% equ 0 (
    set "PS_EXE=pwsh"
) else (
    set "PS_EXE=powershell"
)

:: If local module exists next to this .cmd file, import it; otherwise use installed module
set "LOCAL_MODULE=%~dp0AiCodePack\AiCodePack.psd1"
if exist "%LOCAL_MODULE%" (
    "%PS_EXE%" -NoProfile -ExecutionPolicy Bypass -Command "Import-Module '%LOCAL_MODULE%' -Force; Export-AiCodebase %*"
) else (
    "%PS_EXE%" -NoProfile -ExecutionPolicy Bypass -Command "Export-AiCodebase %*"
)

endlocal
