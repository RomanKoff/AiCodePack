# AiCodePack

[![PowerShell Gallery Version](https://shields.io/powershellgallery/v/AiCodePack?logo=powershell&label=PSGallery&v2.1.0)](https://powershellgallery.com/packages/AiCodePack)
[![PowerShell Gallery Downloads](https://shields.io/powershellgallery/dt/AiCodePack?logo=powershell&label=Downloads&v2.1.0)](https://powershellgallery.com/packages/AiCodePack)

RU | [EN](README.md)

Лёгкий и быстрый инструмент на чистом PowerShell (без зависимостей от Node.js или Python) для упаковки древовидной структуры проекта в структурированные текстовые файлы для анализа большими языковыми моделями (LLM).

## Возможности

* **Автоматическая карта проекта (`00_Structure.txt`):** генерирует чистое дерево файлов всего решения с учетом всех правил фильтрации, а также общую сводку по количеству файлов и примерному числу LLM-токенов.
* **Умная группировка и авто-чанкование:** разбивает исходный код на отдельные бандлы для внешних файлов (`codebase_00_External.txt`), корневых файлов (`codebase_00_Root.txt`) и каталогов верхнего уровня (`codebase_<DirName>.txt`), либо собирает всё в единый поток (`-SingleFile`). При превышении лимитов по размеру или количеству файлов автоматически делит бандл на нумерованные части (`_001`, `_002`), не разрывая исходники посередине.
* **Единая фильтрация в стиле `.gitignore`:** объединяет правила из `.gitignore` и массив `excludePatterns` (с поддержкой папок `bin/`, путей от корня `/wwwroot/lib/`, масок `*.Designer.cs` и правил-исключений `!important.js`) в связке с белым списком расширений `includeExts`.
* **Поддержка внешних файлов (`externalFiles`):** позволяет включать в контекст общие файлы за пределами текущей папки (например, `../Directory.Build.props` или `../Directory.Packages.props`).
* **Подсчет токенов и сводка:** оценивает примерное количество LLM-токенов для каждого бандла и выводит сводную таблицу в консоль.
* **Локальная конфигурация (`aipack.config.json`):** настраивается под конкретный репозиторий одной командой `aipack -Init`.
* **CMD-обертка (`aipack.cmd`):** позволяет запускать упаковку из обычной командной строки Windows (`cmd.exe`) без ручного вызова PowerShell.

## Установка

### Из PowerShell Gallery
```powershell
Install-Module -Name AiCodePack -Scope CurrentUser
```

*(Если при первом запуске в Windows сработает политика безопасности скриптов, выполните один раз: `Set-ExecutionPolicy RemoteSigned -Scope CurrentUser`).*

### Использование `aipack.cmd` в `cmd.exe` (опционально)
В терминале PowerShell команды `Export-AiCodebase` и `aipack` доступны сразу в любой директории. Чтобы запускать `aipack` из любой папки в классической командной строке `cmd.exe`, выполните этот однострочник в PowerShell — он добавит папку установленного модуля в пользовательский `PATH`:

```powershell
\$cmdDir = Split-Path (Get-Module -ListAvailable AiCodePack | Select-Object -First 1).Path
\$userPath = [Environment]::GetEnvironmentVariable("Path", "User")
if (userPath -notlike "*cmdDir*") {
    [Environment]::SetEnvironmentVariable("Path", "userPath;cmdDir", "User")
    Write-Host "Added to User PATH: \$cmdDir" -ForegroundColor Green
}
```

*(После выполнения перезапустите окно `cmd.exe`. Примечание: поскольку PowerShell Gallery устанавливает модуль в папку с номером версии, например `...\AiCodePack\2.0.0`, при желании можно просто один раз скопировать `aipack.cmd` в любую постоянную папку утилит, уже добавленную в `PATH`, например `C:\Tools`).*

### Обновление до актуальной версии
```powershell
Update-Module -Name AiCodePack
Remove-Module -Name AiCodePack -Force -ErrorAction SilentlyContinue
Import-Module -Name AiCodePack
Get-Module AiCodePack | Select-Object Name, Version
```

## Использование

Перейдите в корневую папку вашего проекта и выполните:

```powershell
# Базовый запуск (результат сохранится в папку _ai-codebase)
Export-AiCodebase

# То же самое через короткий алиас
aipack

# Собрать весь проект в единый поток (codebase_All.txt или части _001, _002)
aipack -SingleFile

# Включить внешние файлы из родительских или соседних каталогов
aipack -ExternalFiles "../Directory.Build.props", "../Directory.Packages.props"

# Игнорировать правила .gitignore при разовом запуске
aipack -NoGitignore

# Настроить лимит размера файла (в КБ) и максимум файлов в одном бандле (0 отключает лимит)
aipack -MaxFileSizeKB 150 -MaxFilesPerChunk 25

# Указать свою целевую папку
aipack -OutputDir "_context"

# Создать шаблон конфигурации aipack.config.json в текущей папке
aipack -Init
```

## Настройка (`aipack.config.json`)

После запуска `aipack -Init` в корне проекта появится компактный файл конфигурации. Все правила в `excludePatterns` используют стандартный синтаксис `.gitignore`:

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

## Лицензия

MIT © [Roman Koff](LICENSE)
