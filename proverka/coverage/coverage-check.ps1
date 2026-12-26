param(
    [Parameter(Mandatory = $true)][string]$Base,       # базовый коммит или ветка, например origin/test (берется merge-base с HEAD)
    [Parameter(Mandatory = $true)][string]$Worktree,   # рабочая копия (сравнивается ее текущее состояние, включая незакоммиченное)
    [Parameter(Mandatory = $true)][string]$Coverage,   # genericCoverage XML от Coverage41C, снятый на коде этой рабочей копии
    [switch]$IncludeTests                              # по умолчанию строки тестового расширения Buh42_CRM_Tests не считаются
)
# Покрытие измененных строк .bsl: каждая добавленная/измененная исполняемая строка должна быть выполнена тестами.
# Исполняемость решает Coverage41C (lineToCover); строки модуля, которого нет в замере, считаются непокрытыми.
# Код 0 - все покрыто, 1 - есть непокрытые (список «файл:строка»), 2 - ошибка входных данных, в том числе «тесты не шли»:
# рядом с файлом покрытия должна лежать отметка run-cov.ps1 <Coverage>.tests.txt с числом тестов больше нуля.
[Console]::OutputEncoding = New-Object Text.UTF8Encoding $false
$OutputEncoding = [Console]::OutputEncoding
if (-not (Test-Path -LiteralPath $Coverage)) { "нет файла покрытия: $Coverage"; exit 2 }
$mark = "$Coverage.tests.txt"
if (-not (Test-Path -LiteralPath $mark)) { "нет отметки прогона тестов $mark - покрытие снято не через run-cov.ps1 или прогон не дошел до конца"; exit 2 }
$markText = [IO.File]::ReadAllText($mark)
if ($markText -notmatch 'tests=(\d+)') { "отметка прогона тестов не читается: $markText"; exit 2 }
if ([int]$Matches[1] -eq 0) { "тесты не выполнялись ($markText) - процент покрытия по такому замеру считать нельзя"; exit 2 }
$mb = git -C $Worktree merge-base $Base HEAD
if ($LASTEXITCODE -or -not $mb) { "git merge-base $Base HEAD не удался"; exit 2 }

# Неисполняемое по тексту: пусто, комментарий, директивы/аннотации, объявления процедур/функций/переменных.
$skip = '^\s*$|^\s*//|^\s*[#&]|^\s*((Асинх|Async)\s+)?(Процедура|Функция|Procedure|Function)\s|^\s*(КонецПроцедуры|КонецФункции|EndProcedure|EndFunction)\b|^\s*(Перем|Var)\s'

# Измененные строки: путь -> список @(номер, текст)
$changed = [ordered]@{}
$diff = git -c core.quotepath=off -C $Worktree diff -U0 --no-color --no-ext-diff --ignore-cr-at-eol --diff-filter=AMR $mb -- '*.bsl'
if ($LASTEXITCODE) { 'git diff не удался'; exit 2 }
$file = $null; $n = 0
foreach ($l in $diff) {
    if ($l -match '^\+\+\+ (?:b/)?(.+)$') { $file = $Matches[1]; if ($file -eq '/dev/null') { $file = $null } elseif (-not $changed.Contains($file)) { $changed[$file] = New-Object Collections.ArrayList }; continue }
    if ($l -match '^@@ -\S+ \+(\d+)') { $n = [int]$Matches[1]; continue }
    if ($file -and $l.StartsWith('+')) { [void]$changed[$file].Add(@($n, $l.Substring(1).TrimStart([char]0xFEFF))); $n++ }
}
foreach ($f in (git -c core.quotepath=off -C $Worktree ls-files --others --exclude-standard -- '*.bsl')) {
    $changed[$f] = New-Object Collections.ArrayList; $i = 1
    foreach ($t in [IO.File]::ReadAllLines((Join-Path $Worktree $f))) { [void]$changed[$f].Add(@($i, $t.TrimStart([char]0xFEFF))); $i++ }
}

# Покрытие: файл (путь с /, нижний регистр) -> @{строка -> покрыта}
[xml]$x = Get-Content -LiteralPath $Coverage -Raw -Encoding UTF8
$cov = @{}
foreach ($fe in $x.coverage.file) {
    $m = @{}; foreach ($lt in $fe.lineToCover) { $m[[int]$lt.lineNumber] = ($lt.covered -eq 'true') }
    $cov[($fe.path -replace '\\', '/').ToLowerInvariant()] = $m
}
function Find-Cov([string]$rel) {
    # Coverage41C пишет путь от каталога проекта или абсолютный: сопоставляем по хвосту без «src/».
    $tail = '/' + ($rel -replace '^src/', '').ToLowerInvariant()
    foreach ($k in $cov.Keys) { if (('/' + $k).EndsWith($tail)) { return $cov[$k] } }
    return $null
}

$total = 0; $miss = New-Object Collections.ArrayList; $outside = New-Object Collections.ArrayList
foreach ($f in $changed.Keys) {
    if (-not $IncludeTests -and $f -match '(^|/)extensions/Buh42_CRM_Tests/') { continue }
    $m = Find-Cov $f
    if ($null -eq $m) { [void]$outside.Add($f) }
    foreach ($ln in $changed[$f]) {
        if ($ln[1] -match $skip) { continue }
        if ($null -ne $m -and -not $m.ContainsKey($ln[0])) { continue }   # продолжение многострочного оператора и т.п.
        $total++
        if ($null -eq $m -or -not $m[$ln[0]]) { [void]$miss.Add("$($f):$($ln[0])") }
    }
}
$pct = if ($total) { [Math]::Round(100.0 * ($total - $miss.Count) / $total, 1) } else { 100 }
$head = git -C $Worktree rev-parse --short HEAD
$summary = "изменено исполняемых строк: $total, покрыто: $($total - $miss.Count), непокрыто: $($miss.Count), покрытие: $pct%; прогон тестов: $markText"

$reports = Join-Path (Split-Path $PSScriptRoot -Parent) 'reports'; New-Item -ItemType Directory -Force $reports | Out-Null
$rep = Join-Path $reports ("coverage-" + (Get-Date -Format 'yyyy-MM-dd-HHmmss') + '.md')
$md = @("# Покрытие измененных строк", '', "- Рабочая копия: $Worktree (HEAD $head)", "- База: $Base (merge-base $($mb.Substring(0, 8)))",
    "- Файл покрытия: $Coverage", "- Дата: $(Get-Date -Format 'yyyy-MM-dd HH:mm')", "- $summary", '')
if ($outside.Count) { $md += '## Модули вне замера (все их измененные строки - непокрытые)', ''; $md += $outside | ForEach-Object { "- $_" }; $md += '' }
$md += '## Непокрытые строки', ''
$md += if ($miss.Count) { $miss | ForEach-Object { "- $_" } } else { '- нет' }
[IO.File]::WriteAllLines($rep, $md, (New-Object Text.UTF8Encoding $false))

$summary; "отчет: $rep"
if ($miss.Count) { 'НЕПОКРЫТО:'; $miss; exit 1 }
exit 0
