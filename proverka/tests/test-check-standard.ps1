# Тест proverka/scripts/check-standard.ps1 (process №183): игрушечный репозиторий, каждый случай - индекс и итог.
# Запуск: pwsh -File proverka/tests/test-check-standard.ps1 ; итог «все проверки прошли» или список провалов.
$ErrorActionPreference = 'Stop'
# №193: в Windows PowerShell 5.1 *-Content по умолчанию пишет ANSI (кириллица -> «?»), а вывод дочернего скрипта читается
# в кодировке консоли - без этого случаи падали не из-за проверки, а из-за кодировки. Хеш берётся только из своей строки:
# при core.autocrlf=true (Windows) в вывод попадают предупреждения git.
$PSDefaultParameterValues['*-Content:Encoding'] = 'UTF8'
try { [Console]::OutputEncoding = [Text.Encoding]::UTF8 } catch { }
$script = Join-Path (Split-Path -Parent $PSScriptRoot) 'scripts/check-standard.ps1'
$ps = (Get-Process -Id $PID).Path
$dir = Join-Path ([IO.Path]::GetTempPath()) ("tstd-" + [guid]::NewGuid().ToString('N').Substring(0, 8))
New-Item -ItemType Directory -Path "$dir/resheniya", "$dir/pravila", "$dir/proverka/scripts" -Force | Out-Null
Copy-Item $script "$dir/proverka/scripts/"
Push-Location $dir
git init -q; git config user.email t@t; git config user.name t
Set-Content resheniya/process.md "| № |`n| 1 | x |"; Set-Content pravila/kod-1c.md 'a'
git add -A; git commit -qm init
$fails = @()
function Case([string]$name, [string]$row, [string[]]$file, [int]$want, [int]$lines = 1, [int]$words = 5) {
    git reset -q --hard
    foreach ($f in $file) { 1..$lines | ForEach-Object { Add-Content $f ("слово$_ " * $words) } }
    git add -A
    $h = (@(& $ps -NoProfile -File proverka/scripts/check-standard.ps1 -Hash 2>$null) -match '^дифф: ' | Select-Object -First 1) -replace '^дифф: (\w+).*$', '$1'
    if ($row) { Add-Content resheniya/process.md ($row -replace '\{H\}', $h) }
    git add -A
    $out = & $ps -NoProfile -File proverka/scripts/check-standard.ps1 -Staged
    if ($LASTEXITCODE -ne $want) { $script:fails += "${name}: код $LASTEXITCODE, ждали $want ($($out -join ' '))" }
}
$ok = '| 2 | y | ИКР 78 = 27+17+12+9+8+5, оценил: ikr-checker, дифф: {H}, класс: тест, повтор: нет |'
Case 'правило без строки' '' 'pravila/kod-1c.md' 1
Case 'балл 78' $ok 'pravila/kod-1c.md' 0
Case 'балл 69' '| 2 | y | ИКР 69 = 27+17+12+9+4+0, оценил: ikr-checker, дифф: {H}, класс: тест, повтор: нет |' 'pravila/kod-1c.md' 1
Case 'часть больше предела' '| 2 | y | ИКР 80 = 35+17+12+9+4+3, оценил: ikr-checker, дифф: {H}, класс: тест, повтор: нет |' 'pravila/kod-1c.md' 1
Case 'сумма не равна итогу' '| 2 | y | ИКР 80 = 27+17+12+9+8+5, оценил: ikr-checker, дифф: {H}, класс: тест, повтор: нет |' 'pravila/kod-1c.md' 1
Case 'оценил не ikr-checker' '| 2 | y | ИКР 78 = 27+17+12+9+8+5, оценил: автор, дифф: {H}, класс: тест, повтор: нет |' 'pravila/kod-1c.md' 1
Case 'чужой дифф' '| 2 | y | ИКР 78 = 27+17+12+9+8+5, оценил: ikr-checker, дифф: 00000000 |' 'pravila/kod-1c.md' 1
Case 'старый номер строки' '| 1 | y | ИКР 78 = 27+17+12+9+8+5, оценил: ikr-checker, дифф: {H}, класс: тест, повтор: нет |' 'pravila/kod-1c.md' 1
Case 'исправление ошибки, 3 строки' '| 2 | y | ИКР: не требуется (исправление ошибки: опечатка в ссылке) |' 'pravila/kod-1c.md' 0 3
Case 'исправление ошибки, 8 строк' '| 2 | y | ИКР: не требуется (исправление ошибки: опечатка в ссылке) |' 'pravila/kod-1c.md' 1 8
# одна длинная строка: правило дописано в абзац - не «исправление»
Case 'исправление, абзац дописан' '| 2 | y | ИКР: не требуется (исправление ошибки: опечатка в ссылке) |' 'pravila/kod-1c.md' 1 1 40
# правка самой проверки «исправлением» не проходит: удалён хук, порог 70 стал 7
$fix = '| 2 | y | ИКР: не требуется (исправление ошибки: опечатка в ссылке) |'
git reset -q --hard; New-Item -ItemType Directory .githooks -Force | Out-Null; Set-Content .githooks/pre-commit 'x'; git add -A; git commit -qm hook
git rm -q .githooks/pre-commit; Add-Content resheniya/process.md $fix; git add -A
& $ps -NoProfile -File proverka/scripts/check-standard.ps1 -Staged | Out-Null
if ($LASTEXITCODE -ne 1) { $fails += 'удаление хука прошло как исправление' }
git reset -q --hard
(Get-Content proverka/scripts/check-standard.ps1) -replace '-lt 70\)', '-lt 7)' | Set-Content proverka/scripts/check-standard.ps1
Add-Content resheniya/process.md $fix; git add -A
& $ps -NoProfile -File proverka/scripts/check-standard.ps1 -Staged | Out-Null
if ($LASTEXITCODE -ne 1) { $fails += 'порог 70 -> 7 прошёл как исправление' }
git reset -q --hard
# удаление правила из абзаца больше 200 знаков - не исправление
Set-Content pravila/kod-1c.md ('правило ' * 40); git add -A; git commit -qm long
Set-Content pravila/kod-1c.md 'правило'; Add-Content resheniya/process.md $fix; git add -A
& $ps -NoProfile -File proverka/scripts/check-standard.ps1 -Staged | Out-Null
if ($LASTEXITCODE -ne 1) { $fails += 'удаление абзаца прошло как исправление' }
Case 'только журнал фичи' '' 'resheniya/process.md' 0
Case 'метрики не правило' '' 'pravila/metriki-mr.md' 0
Case 'скрипт проверки - правило' '' 'proverka/scripts/check-standard.ps1' 1
# -Range: коммит с баллом проходит, следующий без строки - нет; хеш совпадает с оценкой в индексе
git reset -q --hard
Add-Content pravila/kod-1c.md 'c'; git add -A
$h = (@(& $ps -NoProfile -File proverka/scripts/check-standard.ps1 -Hash 2>$null) -match '^дифф: ' | Select-Object -First 1) -replace '^дифф: (\w+).*$', '$1'
Add-Content resheniya/process.md "| 2 | y | ИКР 78 = 27+17+12+9+8+5, оценил: ikr-checker, дифф: $h, класс: тест, повтор: нет |"; git add -A; git commit -qm ok
Add-Content pravila/kod-1c.md 'd'; git commit -qam bad
$out = & $ps -NoProfile -File proverka/scripts/check-standard.ps1 -Range 'HEAD~2..HEAD'
if ($LASTEXITCODE -ne 1 -or ($out -join "`n") -notmatch 'ИКР 78' -or ($out -join "`n") -notmatch 'без ИКР') { $fails += "Range: $($out -join ' ')" }
$out = & $ps -NoProfile -File proverka/scripts/check-standard.ps1 -Range 'HEAD~2..HEAD~1'
if ($LASTEXITCODE -ne 0) { $fails += "Range одного хорошего коммита: $($out -join ' ')" }
# повтор класса (№197): при «повтор: да» - строка долга на код того же класса или «невозможно, почему»; просроченный долг - решение пользователя
git reset -q --hard
New-Item -ItemType Directory dolg -Force | Out-Null
Set-Content dolg/README.md "| № | Что |`n| 1 | функция маски, класс: обрезка до маски, срок: $((Get-Date).AddDays(10).ToString('dd.MM.yyyy')) | открыт |`n| 2 | ответ, класс: ответ внешней системы, срок: 01.01.2020 | открыт |`n| 3 | старое, класс: старый класс, срок: 01.01.2020 | сделано |"
git add -A; git commit -qm dolg
$rp = '| 8 | y | ИКР 78 = 27+17+12+9+8+5, оценил: ikr-checker, дифф: {H}, класс: '
Case 'повтор без кода' ($rp + 'обрезка до маски, повтор: да |') 'pravila/kod-1c.md' 1
Case 'повтор, долг того же класса' ($rp + 'обрезка до маски, повтор: да; в коде: долг №1 |') 'pravila/kod-1c.md' 0
git reset -q --hard; Add-Content dolg/README.md "| 4 | далёкий, класс: далёкий класс, срок: 01.01.2099 | открыт |"; git add -A; git commit -qm dolg4
Case 'срок долга дальше двух недель' ($rp + 'далёкий класс, повтор: да; в коде: долг №4 |') 'pravila/kod-1c.md' 1
Case 'повтор, долга нет' ($rp + 'обрезка до маски, повтор: да; в коде: долг №9 |') 'pravila/kod-1c.md' 1
Case 'повтор, долг другого класса' ($rp + 'обрезка до маски, повтор: да; в коде: долг №2 |') 'pravila/kod-1c.md' 1
Case 'повтор, в коде невозможно с причиной' ($rp + 'обрезка до маски, повтор: да; в коде: невозможно, ошибка в тексте правила |') 'pravila/kod-1c.md' 0
Case 'повтор, просроченный долг класса' ($rp + 'ответ внешней системы, повтор: да; в коде: невозможно, нет общей точки входа |') 'pravila/kod-1c.md' 1
Case 'просроченный долг, решение пользователя' ($rp + 'ответ внешней системы, повтор: да; в коде: невозможно, нет общей точки входа; решение пользователя №250 |') 'pravila/kod-1c.md' 0
Case 'сделанный долг не мешает' ($rp + 'старый класс, повтор: да; в коде: невозможно, нет общей точки входа |') 'pravila/kod-1c.md' 0
Case 'нет поля повтора' '| 8 | y | ИКР 78 = 27+17+12+9+8+5, оценил: ikr-checker, дифф: {H} |' 'pravila/kod-1c.md' 1
# случай экзамена (№201): мера по внешнему замечанию - со случаем набора экзамена или причиной, почему случая нет
git reset -q --hard
New-Item -ItemType Directory proverka/ekzamen -Force | Out-Null
Set-Content proverka/ekzamen/nabor.md "| Случай | Запрос |`n| E17 | !999 |"; git add -A; git commit -qm nabor
$re = '| 8 | y | мера по внешнему замечанию !999. ИКР 78 = 27+17+12+9+8+5, оценил: ikr-checker, дифф: {H}, класс: тест, повтор: нет'
Case 'внешнее замечание без случая экзамена' ($re + ' |') 'pravila/kod-1c.md' 1
Case 'внешнее замечание, случай есть в наборе' ($re + '; случай экзамена: E17 |') 'pravila/kod-1c.md' 0
Case 'внешнее замечание, случая нет в наборе' ($re + '; случай экзамена: E18 |') 'pravila/kod-1c.md' 1
Case 'внешнее замечание, случай не нужен с причиной' ($re + '; случай экзамена: нет, замечание об оформлении описания |') 'pravila/kod-1c.md' 0
Case 'внешнее замечание, кириллическая Е' ($re + '; случай экзамена: Е17 |') 'pravila/kod-1c.md' 1
Case 'старый случай без его запроса в строке' ('| 8 | y | мера по внешнему замечанию. ИКР 78 = 27+17+12+9+8+5, оценил: ikr-checker, дифф: {H}, класс: тест, повтор: нет; случай экзамена: E17 |') 'pravila/kod-1c.md' 1
function CaseNabor([string]$name, [string]$nrow, [int]$want) {
    git reset -q --hard; Add-Content pravila/kod-1c.md 'слово1 слово2'; Add-Content proverka/ekzamen/nabor.md $nrow; git add -A
    $h = (@(& $ps -NoProfile -File proverka/scripts/check-standard.ps1 -Hash 2>$null) -match '^дифф: ' | Select-Object -First 1) -replace '^дифф: (\w+).*$', '$1'
    Add-Content resheniya/process.md (($re + '; случай экзамена: E30 |') -replace '\{H\}', $h); git add -A
    $out = & $ps -NoProfile -File proverka/scripts/check-standard.ps1 -Staged
    if ($LASTEXITCODE -ne $want) { $script:fails += "${name}: код $LASTEXITCODE, ждали $want ($($out -join ' '))" }
}
CaseNabor 'новый случай «по времени» - не принят (№206)' '| E30 | !999 | abc12345 | по времени | да |' 1
CaseNabor 'новый случай «воспроизведено» без пояснения - не принят' '| E30 | !999 | abc12345 | воспроизведено | да |' 1
CaseNabor 'новый случай «названо» - принят' '| E30 | !999 | abc12345 | названо | да |' 0
CaseNabor 'новый случай «воспроизведено: …» - принят' '| E30 | !999 | abc12345 | воспроизведено: место и суть в коде коммита | да |' 0
git reset -q --hard; New-Item -ItemType Directory pravila -Force | Out-Null; Set-Content pravila/schetchik-zamechaniy.md '| № | Что |'; git add -A; git commit -qm sch
function CaseSch([string]$name, [string]$row, [int]$want) {
    git reset -q --hard; Add-Content pravila/kod-1c.md 'слово1 слово2'; Add-Content pravila/schetchik-zamechaniy.md '| 1 | замечание |'; git add -A
    $h = (@(& $ps -NoProfile -File proverka/scripts/check-standard.ps1 -Hash 2>$null) -match '^дифф: ' | Select-Object -First 1) -replace '^дифф: (\w+).*$', '$1'
    Add-Content resheniya/process.md ($row -replace '\{H\}', $h); git add -A
    $out = & $ps -NoProfile -File proverka/scripts/check-standard.ps1 -Staged
    if ($LASTEXITCODE -ne $want) { $script:fails += "${name}: код $LASTEXITCODE, ждали $want ($($out -join ' '))" }
}
CaseSch 'строка в счётчике замечаний без слова «внешнее» - нужен случай' '| 8 | y | мера. ИКР 78 = 27+17+12+9+8+5, оценил: ikr-checker, дифф: {H}, класс: тест, повтор: нет |' 1
CaseSch 'строка в счётчике, «случай экзамена: нет, почему»' '| 8 | y | мера. ИКР 78 = 27+17+12+9+8+5, оценил: ikr-checker, дифф: {H}, класс: тест, повтор: нет; случай экзамена: нет, замечание об оформлении описания |' 0
Case 'не внешнее замечание - случай не требуется' ('| 8 | y | мера по своей проверке. ИКР 78 = 27+17+12+9+8+5, оценил: ikr-checker, дифф: {H}, класс: тест, повтор: нет |') 'pravila/kod-1c.md' 0
# экзамен ревьюера (№190): после исходного отчёта правка задания - только со свежим отчётом на новое задание
git reset -q --hard
New-Item -ItemType Directory proverka/ekzamen/otchety -Force | Out-Null
Set-Content proverka/ekzamen/otchety/2026-12-26-a.md "задание: 00000000`nитог: найдено 10 из 15"; git add -A; git commit -qm base
function Exam([string]$name, [string]$report, [int]$want, [string]$row = '', [int]$words = 5) {
    git reset -q --hard
    Add-Content pravila/kod-1c.md ('правило ' * $words); git add -A
    $h = (@(& $ps -NoProfile -File proverka/scripts/check-standard.ps1 -Hash 2>$null) -match '^дифф: ' | Select-Object -First 1) -replace '^дифф: (\w+).*$', '$1'
    $t = (@(& $ps -NoProfile -File proverka/scripts/check-standard.ps1 -ExamHash 2>$null) -match '^задание: ' | Select-Object -First 1) -replace '^задание: (\w+).*$', '$1'
    if (-not $row) { $row = "| 9 | y | ИКР 78 = 27+17+12+9+8+5, оценил: ikr-checker, дифф: $h, класс: тест, повтор: нет |" }
    Add-Content resheniya/process.md $row
    if ($report) { Set-Content proverka/ekzamen/otchety/2026-12-27-b.md ($report -replace '\{T\}', $t) }
    git add -A
    $out = & $ps -NoProfile -File proverka/scripts/check-standard.ps1 -Staged
    if ($LASTEXITCODE -ne $want) { $script:fails += "${name}: код $LASTEXITCODE, ждали $want ($($out -join ' '))" }
}
Exam 'задание без отчёта' '' 1
Exam 'отчёт на новое задание' "задание: {T}`nитог: найдено 11 из 15" 0
Exam 'отчёт на чужое задание' "задание: 0badc0de`nитог: найдено 11 из 15" 1
Exam 'отчёт без итога' "задание: {T}" 1
Exam 'снижение без решения' "задание: {T}`nитог: найдено 9 из 15" 1
Exam 'снижение с решением' "задание: {T}`nитог: найдено 9 из 15`nснижение: решение пользователя №191" 0
Exam 'правка без смысла, коротко' '' 0 '| 9 | y | ИКР: не требуется (исправление ошибки: опечатка) экзамен: не требуется (правка без смысла: опечатка) |' 2
Exam 'правка без смысла, длинно' '' 1 '| 9 | y | ИКР 78 = 27+17+12+9+8+5, оценил: ikr-checker, дифф: x экзамен: не требуется (правка без смысла: опечатка) |' 60
git reset -q --hard
Set-Content proverka/ekzamen/otchety/2026-12-26-a.md "задание: 1`nитог: найдено 1 из 15"; git add -A
$out = & $ps -NoProfile -File proverka/scripts/check-standard.ps1 -Staged
if ($LASTEXITCODE -ne 0) { $fails += "отчёт экзамена - не правило: $($out -join ' ')" }
Pop-Location
Remove-Item -Recurse -Force $dir
if ($fails.Count) { $fails | ForEach-Object { Write-Output "ПРОВАЛ: $_" }; exit 1 }
Write-Output 'все проверки прошли'
