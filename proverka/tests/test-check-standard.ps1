# Тест proverka/scripts/check-standard.ps1 (process №183): игрушечный репозиторий, каждый случай - индекс и итог.
# Запуск: pwsh -File proverka/tests/test-check-standard.ps1 ; итог «все проверки прошли» или список провалов.
$ErrorActionPreference = 'Stop'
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
    $h = ((& $ps -NoProfile -File proverka/scripts/check-standard.ps1 -Hash) -replace '^дифф: (\w+).*$', '$1')
    if ($row) { Add-Content resheniya/process.md ($row -replace '\{H\}', $h) }
    git add -A
    $out = & $ps -NoProfile -File proverka/scripts/check-standard.ps1 -Staged
    if ($LASTEXITCODE -ne $want) { $script:fails += "${name}: код $LASTEXITCODE, ждали $want ($($out -join ' '))" }
}
$ok = '| 2 | y | ИКР 78 = 27+17+12+9+8+5, оценил: ikr-checker, дифф: {H} |'
Case 'правило без строки' '' 'pravila/kod-1c.md' 1
Case 'балл 78' $ok 'pravila/kod-1c.md' 0
Case 'балл 69' '| 2 | y | ИКР 69 = 27+17+12+9+4+0, оценил: ikr-checker, дифф: {H} |' 'pravila/kod-1c.md' 1
Case 'часть больше предела' '| 2 | y | ИКР 80 = 35+17+12+9+4+3, оценил: ikr-checker, дифф: {H} |' 'pravila/kod-1c.md' 1
Case 'сумма не равна итогу' '| 2 | y | ИКР 80 = 27+17+12+9+8+5, оценил: ikr-checker, дифф: {H} |' 'pravila/kod-1c.md' 1
Case 'оценил не ikr-checker' '| 2 | y | ИКР 78 = 27+17+12+9+8+5, оценил: автор, дифф: {H} |' 'pravila/kod-1c.md' 1
Case 'чужой дифф' '| 2 | y | ИКР 78 = 27+17+12+9+8+5, оценил: ikr-checker, дифф: 00000000 |' 'pravila/kod-1c.md' 1
Case 'старый номер строки' '| 1 | y | ИКР 78 = 27+17+12+9+8+5, оценил: ikr-checker, дифф: {H} |' 'pravila/kod-1c.md' 1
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
$h = ((& $ps -NoProfile -File proverka/scripts/check-standard.ps1 -Hash) -replace '^дифф: (\w+).*$', '$1')
Add-Content resheniya/process.md "| 2 | y | ИКР 78 = 27+17+12+9+8+5, оценил: ikr-checker, дифф: $h |"; git add -A; git commit -qm ok
Add-Content pravila/kod-1c.md 'd'; git commit -qam bad
$out = & $ps -NoProfile -File proverka/scripts/check-standard.ps1 -Range 'HEAD~2..HEAD'
if ($LASTEXITCODE -ne 1 -or ($out -join "`n") -notmatch 'ИКР 78' -or ($out -join "`n") -notmatch 'без ИКР') { $fails += "Range: $($out -join ' ')" }
$out = & $ps -NoProfile -File proverka/scripts/check-standard.ps1 -Range 'HEAD~2..HEAD~1'
if ($LASTEXITCODE -ne 0) { $fails += "Range одного хорошего коммита: $($out -join ' ')" }
Pop-Location
Remove-Item -Recurse -Force $dir
if ($fails.Count) { $fails | ForEach-Object { Write-Output "ПРОВАЛ: $_" }; exit 1 }
Write-Output 'все проверки прошли'
