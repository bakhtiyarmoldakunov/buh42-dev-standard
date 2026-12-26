# Тест шага д9 check-before-commit.ps1 (№185): выполнение кода строкой в задетых операторах рабочего кода.
# Блок д9 и функция Get-BslStatements читаются из самого скрипта. Запуск: pwsh -File test-d9.ps1; код 0 - все проверки прошли.
$ErrorActionPreference = 'Stop'
$src = Get-Content -LiteralPath (Join-Path $PSScriptRoot '..\scripts\check-before-commit.ps1') -Raw -Encoding UTF8
$fnStmt = [regex]::Match($src, '(?s)function Get-BslStatements.*?\r?\n}\r?\n').Value
$d9block = [regex]::Match($src, '(?s)# <д9-начало>[^\r\n]*\r?\n(.*?)# <д9-конец>').Groups[1].Value
$fail = 0
function Check([string]$n, [bool]$c) { if ($c) { "ok   $n" } else { "FAIL $n"; $script:fail++ } }
Check 'блоки найдены в скрипте' ([bool]$fnStmt.Trim() -and [bool]$d9block.Trim())
. ([scriptblock]::Create($fnStmt))
$Worktree = Join-Path ([IO.Path]::GetTempPath()) ('t-d9-' + [guid]::NewGuid().ToString('N').Substring(0, 8))
function Run([string]$name, [string]$file, [string[]]$lines, [int[]]$touched) {
    $full = Join-Path $Worktree $file; New-Item -ItemType Directory -Force (Split-Path $full) | Out-Null
    [IO.File]::WriteAllLines($full, $lines)
    $script:addedByFile = @{ $file = (New-Object 'Collections.Generic.HashSet[int]') }
    foreach ($t in $touched) { [void]$script:addedByFile[$file].Add($t - 1) }
    . ([scriptblock]::Create($d9block))
    return , @($d9)
}
$m = 'src/configuration/CommonModules/М/Ext/Module.bsl'
$r = Run 'a' $m @('Процедура А(Т)', '	Выполнить(Т);', 'КонецПроцедуры') @(2); Check 'Выполнить(...) - находка' ($r.Count -eq 1 -and $r[0] -match 'Module\.bsl:2')
$r = Run 'b' $m @('Процедура А(Т)', '	Р = Вычислить(', '		Т);', 'КонецПроцедуры') @(3); Check 'Вычислить на двух строках, задета вторая - находка' ($r.Count -eq 1)
$r = Run 'c' $m @('Процедура А(З)', '	Р = З.Выполнить();', 'КонецПроцедуры') @(2); Check 'Запрос.Выполнить() - не находка' ($r.Count -eq 0)
$r = Run 'd' $m @('Процедура Выполнить(Т)', 'КонецПроцедуры') @(1); Check 'объявление своего метода - не находка' ($r.Count -eq 0)
$r = Run 'e' $m @('Процедура А(Т)', '	Т = "Выполнить(1)"; // Вычислить(2)', 'КонецПроцедуры') @(2); Check 'в литерале и комментарии - не находка' ($r.Count -eq 0)
$r = Run 'f' $m @('Процедура А(Т)', '	// выполнение кода строкой: согласовано пользователем 26.12.2026', '	Выполнить(Т);', 'КонецПроцедуры') @(3); Check 'с согласием - не находка' ($r.Count -eq 0)
$r = Run 'g' $m @('Процедура А(Т)', '	Выполнить(Т);', '	Х = 1;', 'КонецПроцедуры') @(3); Check 'оператор не задет - не находка' ($r.Count -eq 0)
$r = Run 'h' 'src/extensions/Buh42_CRM_Tests/CommonModules/Т/Ext/Module.bsl' @('Процедура А(Т)', '	Выполнить(Т);', 'КонецПроцедуры') @(2); Check 'тестовый модуль - не находка' ($r.Count -eq 0)
$r = Run 'i' $m @('Процедура А(Т)', '	Если Вычислить(Т) Тогда', '	КонецЕсли;', 'КонецПроцедуры') @(2); Check 'Вычислить в условии - находка' ($r.Count -eq 1)
Remove-Item -Recurse -Force $Worktree -ErrorAction SilentlyContinue
if ($fail) { "провалено: $fail"; exit 1 } else { 'все проверки прошли'; exit 0 }
