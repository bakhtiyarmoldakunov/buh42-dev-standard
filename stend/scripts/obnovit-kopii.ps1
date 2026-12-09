# Обновляет копии правил на этом компьютере из репозитория buh42-dev-standard
# (CLAUDE.md, раздел «Обновление копий правил»; решение пользователя 09.12.2026, process.md №72).
#
# Что делает: git pull --ff-only репозитория, копирует .claude\skills\* и .claude\agents\* в %USERPROFILE%\.claude\,
# с ключом -WithScripts ещё proverka\scripts\* и proverka\coverage\* в C:\Бух42\mcp-local\tools\,
# и сверяет SHA256 каждой копии с файлом репозитория.
#
# Запуск руками:      powershell -NoProfile -ExecutionPolicy Bypass -File <репозиторий>\stend\scripts\obnovit-kopii.ps1
# Запуск из хука:     то же с ключом -Hook: одна строка итога, код выхода всегда 0, сессия Claude не останавливается.
# Хук SessionStart ставится в %USERPROFILE%\.claude\settings.json (см. stend/obnovlenie-kopiy.md).
param(
    [string]$Repo = (Split-Path -Parent (Split-Path -Parent $PSScriptRoot)),
    [switch]$WithScripts,
    [string]$Tools = 'C:\Бух42\mcp-local\tools',
    [switch]$Hook
)

$ErrorActionPreference = 'Stop'
try { [Console]::OutputEncoding = [Text.Encoding]::UTF8 } catch { }   # итог читает Claude: без этого кириллица в выводе хука искажается
$env:GIT_TERMINAL_PROMPT = '0'   # без окна ввода учётки: нет доступа - pull не прошёл, сессия не ждёт
$claude = Join-Path $env:USERPROFILE '.claude'
$log = Join-Path $claude 'buh42-kopii.log'

function Say([string]$text) {
    if (-not $Hook) { Write-Host $text }
}

function Finish([string]$summary, [int]$code) {
    $line = "{0:yyyy-MM-dd HH:mm:ss} {1}" -f (Get-Date), $summary
    try { Add-Content -LiteralPath $log -Value $line -Encoding UTF8 } catch { }
    Write-Output "Копии правил buh42-dev-standard: $summary"
    if ($Hook) { exit 0 }
    exit $code
}

try {
    if (-not (Test-Path -LiteralPath (Join-Path $Repo '.git'))) {
        Finish "НЕ ОБНОВЛЕНЫ: нет репозитория $Repo" 2
    }

    # git пишет ход работы в stderr; в Windows PowerShell 5.1 при 'Stop' это стало бы исключением
    $ErrorActionPreference = 'Continue'
    $pullOut = & git -C $Repo pull --ff-only 2>&1
    $pullOk = ($LASTEXITCODE -eq 0)
    $head = (& git -C $Repo rev-parse --short HEAD 2>$null)
    $ErrorActionPreference = 'Stop'
    Say ($pullOut | Out-String)

    $pairs = @(
        @{ From = Join-Path $Repo '.claude\skills'; To = Join-Path $claude 'skills' },
        @{ From = Join-Path $Repo '.claude\agents'; To = Join-Path $claude 'agents' }
    )
    if ($WithScripts) {
        $pairs += @{ From = Join-Path $Repo 'proverka\scripts'; To = $Tools }
        $pairs += @{ From = Join-Path $Repo 'proverka\coverage'; To = Join-Path $Tools 'coverage' }
    }

    $count = 0
    $bad = @()
    foreach ($p in $pairs) {
        if (-not (Test-Path -LiteralPath $p.From)) { continue }
        $root = (Resolve-Path -LiteralPath $p.From).Path.TrimEnd('\')
        foreach ($f in Get-ChildItem -LiteralPath $root -Recurse -File) {
            $rel = $f.FullName.Substring($root.Length).TrimStart('\')
            $copy = Join-Path $p.To $rel
            $dir = Split-Path -Parent $copy
            if (-not (Test-Path -LiteralPath $dir)) { New-Item -ItemType Directory -Force -Path $dir | Out-Null }
            try {
                Copy-Item -LiteralPath $f.FullName -Destination $copy -Force
            } catch {
                Say "не скопирован: $copy ($($_.Exception.Message))"
            }
            $count++
            $same = (Test-Path -LiteralPath $copy) -and
                    ((Get-FileHash -LiteralPath $copy -Algorithm SHA256).Hash -eq (Get-FileHash -LiteralPath $f.FullName -Algorithm SHA256).Hash)
            if (-not $same) { $bad += $copy; Say "РАСХОЖДЕНИЕ: $copy" }
        }
    }

    $what = if ($WithScripts) { 'навыки, агенты и скрипты проверки' } else { 'навыки и агенты' }
    $pullNote = if ($pullOk) { '' } else { '; git pull не прошёл, скопировано то, что уже было в репозитории' }
    if ($bad.Count -gt 0) {
        Finish ("коммит {0}, {1}: файлов {2}, РАСХОЖДЕНИЙ {3} ({4}){5}. Работать на старой копии нельзя, сообщи пользователю." -f $head, $what, $count, $bad.Count, ($bad -join ', '), $pullNote) 1
    }
    if (-not $pullOk) {
        Finish ("коммит {0}, {1}: файлов {2}, совпадают с репозиторием{3}. Сообщи пользователю." -f $head, $what, $count, $pullNote) 1
    }
    Finish ("коммит {0}, {1}: файлов {2}, все совпадают с репозиторием (SHA256)" -f $head, $what, $count) 0
} catch {
    Finish ("НЕ ОБНОВЛЕНЫ: {0}. Сообщи пользователю." -f $_.Exception.Message) 2
}
