# AiCodePack

RU | [EN](README.md)

Лёгкий и быстрый инструмент на чистом PowerShell (без зависимостей от Node.js или Python) для упаковки древовидной структуры проекта в структурированные текстовые файлы для анализа большими языковыми моделями (LLM).

## Возможности

* **Автоматическая карта проекта (`00_Structure.txt`):** генерирует чистое дерево файлов всего решения с учетом фильтров.
* **Умная группировка и авто-чанкование:** разбивает исходный код на отдельные файлы по корневым файлам (`codebase_00_Root.txt`) и каталогам верхнего уровня (`codebase_<DirName>.txt`), либо собирает всё в единый поток (`-SingleFile`). При превышении лимитов по размеру или количеству файлов автоматически делит бандл на нумерованные части (`_001`, `_002`), не разрывая исходники посередине.
* **Гибкая фильтрация:** поддерживает исключения по глобальным именам папок, точным относительным путям, расширениям, маскам имен файлов (`*.Designer.cs`, `*.g.cs`) и спискам принудительного включения (`llms.txt`).
* **Локальная конфигурация (`aipack.config.json`):** настраивается под конкретный репозиторий одной командой `aipack -Init`.
* **CMD-обертка (`aipack.cmd`):** позволяет запускать упаковку из обычной командной строки Windows (`cmd.exe`) без ручного вызова PowerShell.

## Установка

### Из PowerShell Gallery
```powershell
Install-Module -Name AiCodePack -Scope CurrentUser
```

*(Если при первом запуске в Windows сработает политика безопасности скриптов, выполните один раз: `Set-ExecutionPolicy RemoteSigned -Scope CurrentUser`).*

### Использование `aipack.cmd` (опционально)
Скопируйте файл `AiCodePack/aipack.cmd` в любую директорию, добавленную в переменную среды `PATH` (или в корень нужного проекта), чтобы вызывать `aipack` напрямую из `cmd.exe`.

## Использование

Перейдите в корневую папку вашего проекта и выполните:

```powershell
# Базовый запуск (результат сохранится в папку _ai-codebase)
Export-AiCodebase

# То же самое через короткий алиас
aipack

# Собрать весь проект в единый поток (codebase_All.txt или части _001, _002)
aipack -SingleFile

# Настроить лимит размера файла (в КБ) и максимум файлов в одном бандле (0 отключает лимит)
aipack -MaxFileSizeKB 150 -MaxFilesPerChunk 25

# Указать свою целевую папку
aipack -OutputDir "_context"

# Создать шаблон конфигурации aipack.config.json в текущей папке
aipack -Init
```

## Настройка (`aipack.config.json`)

После запуска `aipack -Init` в корне проекта появится файл конфигурации, где можно переопределить любые фильтры и лимиты чанкования:

```json
{
  "outputDir": "_ai-codebase",
  "maxFileSizeKB": 250,
  "maxFilesPerChunk": 40,
  "excludeDirs": [ "bin", "obj", ".vs", ".git", "node_modules" ],
  "excludePaths": [ "wwwroot/lib", "src/Web/wwwroot/vendor" ],
  "includeExts": [ ".cs", ".cshtml", ".razor", ".csproj", ".sln", ".json", ".xml", ".resx", ".js", ".css", ".ts", ".md", ".ps1", ".psm1", ".psd1" ],
  "excludeExts": [ ".dll", ".exe", ".pdb", ".map" ],
  "excludePatterns": [ "*.Designer.cs", "*.g.cs", "*.g.i.cs", "*.min.js", "*.min.css" ],
  "forceIncludeNames": [ "llms.txt", ".editorconfig" ],
  "forceExcludeNames": [ "package-lock.json", "yarn.lock" ]
}
```

## Лицензия

MIT © [RomanKoff](./LICENSE)
