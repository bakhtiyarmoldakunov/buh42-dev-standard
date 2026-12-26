# Проверка правки стандарта buh42-dev-standard: любое изменение правил, заданий агентам, навыков и скриптов
# проходит ИКР (process №169, №183). В том же коммите в resheniya/process.md добавлена строка журнала с баллом:
#   ИКР 78 = 27+17+12+9+8+5, оценил: ikr-checker, дифф: 1a2b3c4d
# (причина 30, автоматизация 20, ресурсы системы 15, нет новых рисков 15, не зависит от человека 10, простота 10;
# итог от 70; балл ставит отдельный проверяющий с чистым контекстом - агент ikr-checker). «дифф» - первые 8 знаков
# SHA256 правки правил, которую оценивали: его печатает этот скрипт с ключом -Hash, автор передаёт проверяющему вместе
# с патчем, проверяющий повторяет в строке балла. Балл с чужой правки или правка после оценки не проходят.
# Номер строки журнала новый (больше всех номеров до правки): правка старой строки балла не засчитывается.
# Правка, которая только исправляет ошибку в тексте или скрипте (опечатка, неверная ссылка, ломаный код), вместо балла
# пишет в строке «ИКР: не требуется (исправление ошибки: <что>)», если в файлах правил изменено (добавлено и удалено)
# не больше 200 знаков по словам; правка самой проверки (хук, этот скрипт, ikr-checker, obnovit-kopii) - всегда с баллом.
#
# Запуск: pwsh -File proverka/scripts/check-standard.ps1 [-Staged] [-Range <от>..<до>] [-Hash]
#   -Staged - индекс перед коммитом (хук .githooks/pre-commit); -Range - коммиты по одному (проверка на GitHub);
#   -Hash - напечатать «дифф: …» для правки правил в индексе (до оценки: git add, потом -Hash).
# Код выхода 0 - можно, 1 - нет строки журнала с ИКР от 70.
param([switch]$Staged, [string]$Range = '', [switch]$Hash, [string]$Repo = (Split-Path -Parent (Split-Path -Parent $PSScriptRoot)))

$ErrorActionPreference = 'Stop'
try { [Console]::OutputEncoding = [Text.Encoding]::UTF8 } catch { }

# Что считается правилом. Журналы фич, долг, метрики, счётчик, контекст, факты стенда и передачи дел - не правила.
$RulePaths = @('^CLAUDE\.md$', '^\.claude/', '^\.githooks/', '^\.github/', '^pravila/(?!metriki-mr\.md$|schetchik-zamechaniy\.md$)',
    '^proverka/', '^stend/scripts/', '^stend/(versions\.txt|mcp\.md|obnovlenie-kopiy\.md)$',
    '^peredacha/README\.md$', '^postanovki/README\.md$', '^resheniya/README\.md$')
# Защита самой проверки: правка этих файлов всегда с баллом, без «исправления ошибки».
$Guard = @('^proverka/scripts/check-standard\.ps1$', '^proverka/tests/test-check-standard\.ps1$', '^\.githooks/', '^\.github/workflows/',
    '^\.claude/agents/ikr-checker\.md$', '^stend/scripts/obnovit-kopii\.ps1$')
$Max = @(30, 20, 15, 15, 10, 10)
$Names = @('причина', 'автоматизация', 'ресурсы', 'нет рисков', 'без человека', 'простота')

function Get-RuleFiles([string[]]$files) {
    @($files | Where-Object { $f = $_; ($RulePaths | Where-Object { $f -match $_ }).Count -gt 0 } | Sort-Object)
}

function Get-DiffHash([string[]]$diffArgs, [string[]]$rules) {
    $text = (& git -C $Repo -c core.autocrlf=false diff @diffArgs --no-color --no-ext-diff -- @rules) -join "`n"
    $sha = [Security.Cryptography.SHA256]::Create()
    (($sha.ComputeHash([Text.Encoding]::UTF8.GetBytes($text)) | ForEach-Object { $_.ToString('x2') }) -join '').Substring(0, 8)
}

function Get-RuleAddedChars([string[]]$diffArgs, [string[]]$rules) {
    # добавленные и удалённые знаки по словам: длинный абзац с одной новой фразой и вычеркнутое правило не сойдут за «исправление»
    $n = 0
    foreach ($l in (& git -C $Repo diff @diffArgs --word-diff=porcelain --no-color -- @rules)) {
        if ($l -match '^[+-](?!\+\+ |-- )') { $n += $l.Length - 1 }
    }
    $n
}

function Get-MaxRow([string]$rev) {
    $text = if ($rev) { & git -C $Repo show "${rev}:resheniya/process.md" 2>$null } else { @() }
    $max = 0
    foreach ($l in $text) { if ($l -match '^\|\s*(\d+)\s*\|') { $max = [Math]::Max($max, [int]$Matches[1]) } }
    $max
}

function Test-Change([string[]]$files, [string[]]$added, [string]$label, [string[]]$diffArgs, [string]$baseRev) {
    $rules = Get-RuleFiles $files
    if ($rules.Count -eq 0) { return @{ Ok = $true; Text = "${label}: правил не задето" } }
    $maxRow = Get-MaxRow $baseRev
    $hash = Get-DiffHash $diffArgs $rules
    $rows = @($added | Where-Object { $_ -match '^\|\s*(\d+)\s*\|' -and [int]$Matches[1] -gt $maxRow })
    $bad = @()
    if (@($added | Where-Object { $_ -match 'ИКР' }).Count -gt $rows.Count) { $bad += "строка с ИКР не новая (номер не больше $maxRow)" }
    foreach ($r in $rows) {
        if ($r -match 'ИКР:\s*не требуется\s*\(исправление ошибки:\s*[^)]{5,}\)') {
            $guarded = @($rules | Where-Object { $f = $_; ($Guard | Where-Object { $f -match $_ }).Count -gt 0 })
            if ($guarded.Count) { $bad += "правка самой проверки ($($guarded -join ', ')) только с баллом"; continue }
            $n = Get-RuleAddedChars $diffArgs $rules
            if ($n -le 200) { return @{ Ok = $true; Text = "${label}: исправление ошибки без балла ($n знаков изменено) - " + $Matches[0] } }
            $bad += "«исправление ошибки» без балла только до 200 изменённых знаков в правилах, изменено $n"; continue
        }
        $m = [regex]::Match($r, 'ИКР\s+(\d+)\s*=\s*(\d+)\s*\+\s*(\d+)\s*\+\s*(\d+)\s*\+\s*(\d+)\s*\+\s*(\d+)\s*\+\s*(\d+)')
        if (-not $m.Success) { continue }
        $total = [int]$m.Groups[1].Value
        $parts = 2..7 | ForEach-Object { [int]$m.Groups[$_].Value }
        $sum = ($parts | Measure-Object -Sum).Sum
        $over = @(0..5 | Where-Object { $parts[$_] -gt $Max[$_] })
        if ($over.Count -gt 0) { $bad += "часть балла больше предела: " + (($over | ForEach-Object { "$($Names[$_]) $($parts[$_])/$($Max[$_])" }) -join ', '); continue }
        if ($sum -ne $total) { $bad += "сумма частей $sum не равна итогу $total"; continue }
        if ($total -lt 70) { $bad += "ИКР $total ниже 70"; continue }
        if ($r -notmatch 'оценил:\s*ikr-checker') { $bad += 'нет «оценил: ikr-checker» (отдельный проверяющий с чистым контекстом)'; continue }
        if ($r -notmatch "дифф:\s*$hash") { $bad += "нет «дифф: $hash» - балл ставили не этой правке (скрипт с ключом -Hash)"; continue }
        return @{ Ok = $true; Text = "${label}: ИКР $total, дифф $hash" }
    }
    $why = if ($bad.Count) { $bad -join '; ' } else { "в resheniya/process.md нет новой строки с «ИКР NN = a+b+c+d+e+f, оценил: ikr-checker, дифф: $hash»" }
    return @{ Ok = $false; Text = "${label}: правка правил без ИКР от 70 ($($rules -join ', ')): $why" }
}

function Get-Added([string[]]$diffArgs) {
    $out = & git -C $Repo diff @diffArgs --unified=0 -- resheniya/process.md 2>$null
    @($out | Where-Object { $_ -match '^\+[^+]' } | ForEach-Object { $_.Substring(1) })
}

$results = @()
if ($Hash) {
    $rules = Get-RuleFiles @(& git -C $Repo diff --cached --name-only)
    Write-Output ("дифф: " + (Get-DiffHash @('--cached') $rules) + "   (файлы правил: " + ($rules -join ', ') + ")")
    exit 0
}
if ($Range) {
    $commits = @(& git -C $Repo rev-list --reverse $Range)
    if ($LASTEXITCODE -ne 0) { Write-Output "Не прочитан диапазон $Range - проверка не выполнена"; exit 1 }
    foreach ($c in $commits) {
        $parents = @((& git -C $Repo rev-list --parents -n 1 $c) -split ' ')
        $base = if ($parents.Count -ge 2) { $parents[1] } else { '4b825dc642cb6eb9a060e54bf8d69288fbee4904' }   # слияние - против первого родителя
        $baseRev = if ($parents.Count -ge 2) { $parents[1] } else { '' }
        $files = @(& git -C $Repo diff --name-only $base $c)
        $results += Test-Change $files (Get-Added @($base, $c)) ($c.Substring(0, 7)) @($base, $c) $baseRev
    }
} else {
    $files = @(& git -C $Repo diff --cached --name-only)
    $results += Test-Change $files (Get-Added @('--cached')) 'индекс' @('--cached') 'HEAD'
}
$results | ForEach-Object { Write-Output $_.Text }
if (@($results | Where-Object { -not $_.Ok }).Count -gt 0) {
    Write-Output 'Правку правил нельзя внести без балла ИКР от 70 (process №169, №183): дай агенту ikr-checker сбой, меру, патч и «дифф» из -Hash, перенеси его строку балла в журнал.'
    exit 1
}
exit 0
