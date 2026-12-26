# Тест №199: (1) UnavailableMemberCall не блокирует, если метод уже есть в рабочем коде базы, - идёт в обязательный ответ;
# (2) UnusedLocalMethod на месте, названном д11, не дублируется. Блоки читаются из check-before-commit.ps1.
$ErrorActionPreference = 'Stop'
$src = Get-Content -LiteralPath (Join-Path $PSScriptRoot '..\scripts\check-before-commit.ps1') -Raw -Encoding UTF8
$b1 = [regex]::Match($src, '(?s)# <недоступ-начало>[^\r\n]*\r?\n(.*?)# <недоступ-конец>').Groups[1].Value
$b2 = [regex]::Match($src, '(?s)# <дубль-начало>[^\r\n]*\r?\n(.*?)# <дубль-конец>').Groups[1].Value
$fail = 0
function Check([string]$n, [bool]$c) { if ($c) { "ok   $n" } else { "FAIL $n"; $script:fail++ } }
Check 'блоки найдены в скрипте' ([bool]$b1.Trim() -and [bool]$b2.Trim())
$Worktree = Join-Path ([IO.Path]::GetTempPath()) ('t-199-' + [guid]::NewGuid().ToString('N').Substring(0, 8))
$m = Join-Path $Worktree 'src/configuration/CommonModules/С/Ext'; $t = Join-Path $Worktree 'src/extensions/Buh42_CRM_Tests/CommonModules/Т/Ext'
New-Item -ItemType Directory -Force $m, $t | Out-Null
[IO.File]::WriteAllText("$m/Module.bsl", "Процедура А()`r`n`tР = СтрЗаменитьПоРегулярномуВыражению(1, 2, 3);`r`nКонецПроцедуры`r`n")
[IO.File]::WriteAllText("$t/Module.bsl", "Процедура Т()`r`n`tР = ТолькоВТесте(1);`r`nКонецПроцедуры`r`n")
& git -C $Worktree init -q; & git -C $Worktree add -A; & git -C $Worktree -c user.email=t@t -c user.name=t commit -q -m base; & git -C $Worktree branch -q test
$Base = 'test'; $script:bslAsk = @()
$f = 'src/configuration/CommonModules/Н/Ext/Module.bsl'
$blocking = @(
    [pscustomobject]@{ File = $f; Line = 5; Code = 'UnavailableMemberCall'; Severity = 'Error'; Msg = 'Метод/Свойство "СтрЗаменитьПоРегулярномуВыражению" доступен только начиная с версии платформы 8.3.23' },
    [pscustomobject]@{ File = $f; Line = 6; Code = 'UnavailableMemberCall'; Severity = 'Error'; Msg = 'Метод/Свойство "ТолькоВТесте" доступен только начиная с версии платформы 8.3.23' },
    [pscustomobject]@{ File = $f; Line = 7; Code = 'UnavailableMemberCall'; Severity = 'Error'; Msg = 'Метод/Свойство "НигдеНет" доступен только начиная с версии платформы 8.3.23' })
. ([scriptblock]::Create($b1))
$bl = @($blocking | ForEach-Object { $_.Line })
Check 'метод есть в рабочем коде базы - не блок, обязательный ответ' ($bl -notcontains 5 -and ($script:bslAsk -join ' ') -match 'Module\.bsl:5 UnavailableMemberCall')
Check 'метод только в тестах базы - блок' ($bl -contains 6)
Check 'метода нет в базе - блок' ($bl -contains 7)
$azInv = [pscustomobject]@{ Unused = @("  - ${f}:10 новый неэкспортный метод Б без вызова") }
$script:bslAsk = @("  - ${f}:10 UnusedLocalMethod: ответ ревьюера обязателен", "  - ${f}:20 UnusedLocalMethod: ответ ревьюера обязателен")
. ([scriptblock]::Create($b2))
Check 'UnusedLocalMethod на месте д11 - не дублируется, другой - остаётся' ($bslAskD.Count -eq 1 -and $bslAskD[0] -match ':20 ')
Remove-Item -Recurse -Force $Worktree
if ($fail) { exit 1 }
'все проверки прошли'
