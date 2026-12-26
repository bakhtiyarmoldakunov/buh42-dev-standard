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
#   -ExamHash - напечатать «задание: …» (задание ревьюера в индексе) для отчёта экзамена (№190, proverka/ekzamen/README.md).
# Код выхода 0 - можно, 1 - нет строки журнала с ИКР от 70.
param([switch]$Staged, [string]$Range = '', [switch]$Hash, [switch]$ExamHash, [string]$Repo = (Split-Path -Parent (Split-Path -Parent $PSScriptRoot)))

$ErrorActionPreference = 'Stop'
try { [Console]::OutputEncoding = [Text.Encoding]::UTF8 } catch { }

# Что считается правилом. Журналы фич, долг, метрики, счётчик, контекст, факты стенда и передачи дел - не правила.
$RulePaths = @('^CLAUDE\.md$', '^\.claude/', '^\.githooks/', '^\.github/', '^pravila/(?!metriki-mr\.md$|schetchik-zamechaniy\.md$)',
    '^proverka/(?!ekzamen/otchety/)', '^stend/scripts/', '^stend/(versions\.txt|mcp\.md|obnovlenie-kopiy\.md)$',
    '^peredacha/README\.md$', '^postanovki/README\.md$', '^resheniya/README\.md$')
# Защита самой проверки: правка этих файлов всегда с баллом, без «исправления ошибки».
$Guard = @('^proverka/scripts/check-standard\.ps1$', '^proverka/tests/test-check-standard\.ps1$', '^\.githooks/', '^\.github/workflows/',
    '^\.claude/agents/ikr-checker\.md$', '^stend/scripts/obnovit-kopii\.ps1$')
# Задание ревьюера (№190): правка не проходит без свежего отчёта экзамена с хешем нового задания.
$ExamPaths = @('.claude/agents/reviewer-1c.md', '.claude/skills/grill-architecture/SKILL.md', 'pravila/voprosy-revyu.md',
    'pravila/kod-1c.md', 'pravila/invarianty.md')
$ExamDir = 'proverka/ekzamen/otchety/'
$Max = @(30, 20, 15, 15, 10, 10)
$Names = @('причина', 'автоматизация', 'ресурсы', 'нет рисков', 'без человека', 'простота')

function Get-RuleFiles([string[]]$files) {
    @($files | Where-Object { $f = $_; ($RulePaths | Where-Object { $f -match $_ }).Count -gt 0 } | Sort-Object)
}

function Get-DiffHash([string[]]$diffArgs, [string[]]$rules) {
    # №193: без -c core.autocrlf=false - при совпавшем stat git берёт файл из рабочей копии, и с CRLF на Windows хеш до и после
    # git add различался; с настройкой пользователя файл проходит ту же нормализацию, что и при git add
    $text = (& git -C $Repo diff @diffArgs --no-color --no-ext-diff -- @rules) -join "`n"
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
    $ErrorActionPreference = 'Continue'   # №193: в PowerShell 5.1 сообщение git в stderr при 'Stop' обрывает скрипт, даже с 2>$null
    $text = if ($rev) { & git -C $Repo show "${rev}:resheniya/process.md" 2>$null } else { @() }
    $max = 0
    foreach ($l in $text) { if ($l -match '^\|\s*(\d+)\s*\|') { $max = [Math]::Max($max, [int]$Matches[1]) } }
    $max
}

function Test-Repeat([string]$r, [string[]]$diffArgs) {
    # №197: повтор класса - сначала решение в коде CRM. Поле «класс: …, повтор: да|нет» ставит ikr-checker.
    $ErrorActionPreference = 'Continue'
    if ($r -notmatch 'повтор:\s*(да|нет)') { return 'нет «класс: …, повтор: да|нет» от ikr-checker (№197)' }
    if ($Matches[1] -eq 'нет') { return $null }
    $cls = [regex]::Match($r, 'класс:\s*([^,|]+?)\s*,\s*повтор').Groups[1].Value.Trim()
    if (-not $cls) { return 'повтор без «класс: <название>» (№197)' }
    $spec = if ($diffArgs[0] -eq '--cached') { ':dolg/README.md' } else { "$($diffArgs[1]):dolg/README.md" }
    $debt = @(& git -C $Repo show $spec 2>$null)
    # дата правки: у коммита - его дата (повторный прогон -Range со временем не падает), у индекса - сегодня
    $today = if ($diffArgs[0] -eq '--cached') { (Get-Date).ToUniversalTime().Date } else { ([DateTime]::Parse((& git -C $Repo log -1 --format=%cI $diffArgs[1]))).ToUniversalTime().Date }
    $clsRx = 'класс:\s*' + [regex]::Escape($cls) + '\s*[,|]'
    if ($r -match 'в коде:\s*долг\s*№\s*(\d+)') {
        $n = $Matches[1]
        $row = @($debt | Where-Object { $_ -match "^\|\s*$n\s*\|" })
        if (-not $row.Count) { return "«в коде: долг №$n» - такой строки в dolg/README.md нет (№197)" }
        if ($row[0] -notmatch $clsRx -or $row[0] -notmatch 'срок:\s*\d\d\.\d\d\.\d{4}') { return "строка долга №$n без «класс: $cls, срок: ДД.ММ.ГГГГ» (№197)" }
        $mr = [regex]::Match($row[0], 'срок:\s*(\d\d)\.(\d\d)\.(\d{4})')
        $dueN = New-Object DateTime ([int]$mr.Groups[3].Value), ([int]$mr.Groups[2].Value), ([int]$mr.Groups[1].Value)
        if ($dueN -gt $today.AddDays(14)) { return "срок долга №$n дальше двух недель от даты правки (№197)" }
    } elseif ($r -notmatch 'в коде:\s*невозможно,\s*\S.{9,}') {
        return "повтор класса «$cls»: нужно «в коде: долг №N» или «в коде: невозможно, <почему>» (№197)"
    }
    foreach ($d in $debt) {
        if ($d -notmatch $clsRx -or $d -match 'сделано') { continue }
        $m = [regex]::Match($d, 'срок:\s*(\d\d)\.(\d\d)\.(\d{4})'); if (-not $m.Success) { continue }
        $due = New-Object DateTime ([int]$m.Groups[3].Value), ([int]$m.Groups[2].Value), ([int]$m.Groups[1].Value)
        if ($due -lt $today -and $r -notmatch 'решение пользователя\s*№\s*\d+') {
            return "по классу «$cls» просрочен долг на код ($(($d -split '\|')[1].Trim()), срок $($m.Groups[1].Value).$($m.Groups[2].Value).$($m.Groups[3].Value)): новая мера уровнем ниже - только с «решение пользователя №N» (№197)"
        }
    }
    $null
}

function Test-ExamCase([string]$r, [string[]]$diffArgs) {
    # №201: мера по внешнему замечанию - сначала случай в наборе экзамена (proverka/ekzamen/nabor.md), потом правило.
    # Мера по внешнему замечанию: правка добавляет строку в pravila/schetchik-zamechaniy.md или строка журнала говорит о внешнем
    # замечании. Тогда в строке «случай экзамена: E№» - случай новый в наборе этой правки или его «Запрос» (!N) назван в строке,
    # или «случай экзамена: нет, <почему>».
    $ErrorActionPreference = 'Continue'
    $cntAdded = @(& git -C $Repo diff @diffArgs -U0 -- 'pravila/schetchik-zamechaniy.md' 2>$null | Where-Object { $_ -match '^\+\|' }).Count
    if (-not $cntAdded -and $r -notmatch '(?i)внешн\w*\s+(замечани|ревью|проверяющ)') { return $null }
    if ($r -match 'случай экзамена:\s*нет,\s*\S.{9,}') { return $null }
    $m = [regex]::Match($r, 'случай экзамена:\s*([EЕ])(\d{2,3})')
    if (-not $m.Success) { return 'мера по внешнему замечанию без «случай экзамена: E№» или «случай экзамена: нет, <почему>» (№201)' }
    $id = 'E' + $m.Groups[2].Value
    if ($m.Groups[1].Value -ne 'E') { return "«случай экзамена: $($m.Groups[1].Value)$($m.Groups[2].Value)» - нужна латинская E ($id) (№201)" }
    $spec = if ($diffArgs[0] -eq '--cached') { ':proverka/ekzamen/nabor.md' } else { "$($diffArgs[1]):proverka/ekzamen/nabor.md" }
    $row = @(& git -C $Repo show $spec 2>$null | Where-Object { $_ -match "^\|\s*$id\s*\|" })
    if (-not $row.Count) { return "случая $id нет в proverka/ekzamen/nabor.md (№201)" }
    $isNew = @(& git -C $Repo diff @diffArgs -U0 -- 'proverka/ekzamen/nabor.md' 2>$null | Where-Object { $_ -match "^\+\|\s*$id\s*\|" }).Count -gt 0
    # №206 (E17 привязали к коммиту исправления, 4 из 6 замечаний там уже исправлены): новый случай - только с привязкой
    # «названо» (коммит на ревью назван в счётчике или журнале) или «воспроизведено: <как>» (замечание сверено с кодом коммита).
    if ($isNew -and $row[0] -notmatch '\|\s*(названо|воспроизведено:\s*\S[^|]{9,})\s*\|') { return "новый случай $id без привязки «названо» или «воспроизведено: <как сверено с кодом коммита случая>» (№206)" }
    $mr = [regex]::Match($row[0], '!\d+').Value
    if (-not $isNew -and -not ($mr -and $r -match ([regex]::Escape($mr) + '(?!\d)'))) { return "случай $id не новый в этой правке и его запрос ($mr) в строке не назван (№201)" }
    return $null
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
        $rep = Test-Repeat $r $diffArgs
        if ($rep) { $bad += $rep; continue }
        $exc = Test-ExamCase $r $diffArgs
        if ($exc) { $bad += $exc; continue }
        return @{ Ok = $true; Text = "${label}: ИКР $total, дифф $hash" }
    }
    $why = if ($bad.Count) { $bad -join '; ' } else { "в resheniya/process.md нет новой строки с «ИКР NN = a+b+c+d+e+f, оценил: ikr-checker, дифф: $hash»" }
    return @{ Ok = $false; Text = "${label}: правка правил без ИКР от 70 ($($rules -join ', ')): $why" }
}

function Get-ExamTaskHash([string]$rev) {
    $ErrorActionPreference = 'Continue'   # №193: в PowerShell 5.1 сообщение git в stderr при 'Stop' обрывает скрипт, даже с 2>$null
    # rev '' - индекс; текст файлов задания в постоянном порядке, нет файла - пустая строка
    $parts = foreach ($f in $ExamPaths) { $spec = if ($rev) { "${rev}:$f" } else { ":$f" }; ((& git -C $Repo -c core.autocrlf=false show $spec 2>$null) -join "`n") }
    $sha = [Security.Cryptography.SHA256]::Create()
    (($sha.ComputeHash([Text.Encoding]::UTF8.GetBytes(($parts -join "`n#--`n"))) | ForEach-Object { $_.ToString('x2') }) -join '').Substring(0, 8)
}

function Get-ExamScore([string[]]$text) {
    foreach ($l in $text) { if ($l -match '^итог:\s*найдено\s+(\d+)\s+из\s+(\d+)') { return @([int]$Matches[1], [int]$Matches[2]) } }
    $null
}

function Test-Exam([string[]]$files, [string[]]$diffArgs, [string]$baseRev, [string]$newRev, [string]$label, [string[]]$addedRows) {
    $ErrorActionPreference = 'Continue'   # №193: в PowerShell 5.1 сообщение git в stderr при 'Stop' обрывает скрипт, даже с 2>$null
    $touched = @($files | Where-Object { $ExamPaths -contains $_ })
    if ($touched.Count -eq 0) { return @{ Ok = $true; Text = "${label}: задание ревьюера не задето" } }
    $old = @(if ($baseRev) { & git -C $Repo ls-tree --name-only $baseRev $ExamDir 2>$null | Where-Object { $_ -match '\.md$' } | Sort-Object })
    if ($old.Count -eq 0) { return @{ Ok = $true; Text = "${label}: задание ревьюера изменено, исходного прогона экзамена ещё нет - не проверено ($($touched -join ', '))" } }
    $wording = @($addedRows | Where-Object { $_ -match 'экзамен:\s*не требуется\s*\(правка без смысла:\s*[^)]{5,}\)' })
    if ($wording.Count) {
        $n = Get-RuleAddedChars $diffArgs $touched
        if ($n -le 200) { return @{ Ok = $true; Text = "${label}: экзамен не требуется ($n знаков в задании) - правка без смысла" } }
        return @{ Ok = $false; Text = "${label}: «правка без смысла» только до 200 изменённых знаков в задании, изменено $n" }
    }
    $task = Get-ExamTaskHash $newRev
    $new = @($files | Where-Object { $_ -like "$ExamDir*.md" })
    $prev = Get-ExamScore @(& git -C $Repo show "${baseRev}:$($old[-1])" 2>$null)
    $bad = @()
    foreach ($f in $new) {
        $spec = if ($newRev) { "${newRev}:$f" } else { ":$f" }
        $t = @(& git -C $Repo show $spec 2>$null)
        if (-not ($t | Where-Object { $_ -match "^задание:\s*$task\b" })) { $bad += "$f - не для этого задания (нужно «задание: $task», печатает -ExamHash)"; continue }
        $sc = Get-ExamScore $t
        if (-not $sc -or $sc[1] -eq 0) { $bad += "$f - нет строки «итог: найдено N из M»"; continue }
        if ($prev -and $prev[1] -gt 0 -and ($sc[0] / $sc[1]) -lt ($prev[0] / $prev[1]) -and -not ($t | Where-Object { $_ -match '^снижение:\s*решение пользователя\s+№\d+' })) {
            $bad += "$f - найдено $($sc[0]) из $($sc[1]), в прошлом отчёте $($prev[0]) из $($prev[1]): снижение только с «снижение: решение пользователя №N»"; continue
        }
        return @{ Ok = $true; Text = "${label}: экзамен $($sc[0]) из $($sc[1]), задание $task" }
    }
    $why = if ($bad.Count) { $bad -join '; ' } else { "нет нового отчёта в $ExamDir с «задание: $task»" }
    @{ Ok = $false; Text = "${label}: правка задания ревьюера ($($touched -join ', ')) без свежего экзамена (№190): $why" }
}

function Get-Added([string[]]$diffArgs) {
    $ErrorActionPreference = 'Continue'   # №193: в PowerShell 5.1 сообщение git в stderr при 'Stop' обрывает скрипт, даже с 2>$null
    $out = & git -C $Repo diff @diffArgs --unified=0 -- resheniya/process.md 2>$null
    @($out | Where-Object { $_ -match '^\+[^+]' } | ForEach-Object { $_.Substring(1) })
}

$results = @()
if ($Hash) {
    $rules = Get-RuleFiles @(& git -C $Repo diff --cached --name-only)
    Write-Output ("дифф: " + (Get-DiffHash @('--cached') $rules) + "   (файлы правил: " + ($rules -join ', ') + ")")
    exit 0
}
if ($ExamHash) { Write-Output ("задание: " + (Get-ExamTaskHash '')); exit 0 }
if ($Range) {
    $commits = @(& git -C $Repo rev-list --reverse $Range)
    if ($LASTEXITCODE -ne 0) { Write-Output "Не прочитан диапазон $Range - проверка не выполнена"; exit 1 }
    foreach ($c in $commits) {
        $parents = @((& git -C $Repo rev-list --parents -n 1 $c) -split ' ')
        $base = if ($parents.Count -ge 2) { $parents[1] } else { '4b825dc642cb6eb9a060e54bf8d69288fbee4904' }   # слияние - против первого родителя
        $baseRev = if ($parents.Count -ge 2) { $parents[1] } else { '' }
        $files = @(& git -C $Repo diff --name-only $base $c)
        $addC = Get-Added @($base, $c)
        $results += Test-Change $files $addC ($c.Substring(0, 7)) @($base, $c) $baseRev
        $results += Test-Exam $files @($base, $c) $baseRev $c ($c.Substring(0, 7)) $addC
    }
} else {
    $files = @(& git -C $Repo diff --cached --name-only)
    $addI = Get-Added @('--cached')
    $results += Test-Change $files $addI 'индекс' @('--cached') 'HEAD'
    $results += Test-Exam $files @('--cached') 'HEAD' '' 'индекс' $addI
}
$results | ForEach-Object { Write-Output $_.Text }
if (@($results | Where-Object { -not $_.Ok }).Count -gt 0) {
    Write-Output 'Правку правил нельзя внести без балла ИКР от 70 (process №169, №183): дай агенту ikr-checker сбой, меру, патч и «дифф» из -Hash, перенеси его строку балла в журнал. Правку задания ревьюера - с отчётом экзамена на новое задание (№190, proverka/ekzamen/README.md).'
    exit 1
}
exit 0
