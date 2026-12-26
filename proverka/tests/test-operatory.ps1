# Тест проверок по многострочным операторам check-before-commit.ps1 (№179). Запуск: pwsh -File test-operatory.ps1; код 0 - прошёл.
$ErrorActionPreference = 'Stop'
$src = Get-Content -LiteralPath (Join-Path $PSScriptRoot '..\scripts\check-before-commit.ps1') -Raw -Encoding UTF8
$tmp = Join-Path ([IO.Path]::GetTempPath()) ('t-oper-' + [guid]::NewGuid().ToString('N').Substring(0, 8)); New-Item -ItemType Directory -Force (Join-Path $tmp 'src/m') | Out-Null
$code = @(
 'Процедура А()',
 '	Т = СтрШаблон(НСтр("ru = ''Ошибка %1''"),',
 '		НСтр("ru = ''в разборе''"));',
 '	П = СтрНайти(Текст, ">",',
 '		НаправлениеПоиска.СНачала, Поз + 1);',
 '	Т2 = "Строка "',
 '		+ Перем;',
 '	Запрос.Текст = "ВЫБРАТЬ',
 '	|	Поле + 1 КАК А, "" + "" КАК Б',
 '	|ИЗ Т";',
 '	Т3 = СтрШаблон(НСтр("ru = ''один %1''"),',
 '		Зн);',
 'КонецПроцедуры')
[IO.File]::WriteAllLines((Join-Path $tmp 'src/m/Module.bsl'), $code)
$Worktree = $tmp; $style = New-Object Collections.ArrayList; $plusWarn = New-Object Collections.ArrayList
$added = @(); for ($i = 0; $i -lt $code.Count; $i++) { $added += , @('src/m/Module.bsl', ($i + 1), $code[$i]) }
$b1 = [regex]::Match($src, '(?s)# Операторы BSL \(№179\).*?(?=\$longNstr = New-Object)').Value
$b2 = [regex]::Match($src, '(?s)# Те же проверки по многострочным операторам \(№179\)\..*?(?=\$styleText = )').Value
$d6f = [regex]::Match($src, '(?s)# <д6-ложные-начало>.*?# <д6-ложные-конец>').Value; . ([scriptblock]::Create($d6f))   # №200: признаки ложных
$stmtWarn = New-Object Collections.ArrayList; $stmtD8 = New-Object Collections.ArrayList
. ([scriptblock]::Create($b1)); . ([scriptblock]::Create($b2))
$fail = 0; function Check([string]$n, [bool]$c) { if ($c) { "ok   $n" } else { "FAIL $n"; $script:fail++ } }
Check 'блоки найдены в скрипте' ($b1 -and $b2)
Check 'НСтр аргументом СтрШаблон на строке продолжения' (@($stmtWarn -match 'Module\.bsl:2 .*НСтр аргументом').Count -eq 1)
Check 'СтрНайти с позицией на строке продолжения' (@($stmtWarn -match 'Module\.bsl:4 .*СтрНайти').Count -eq 1)
Check 'склейка с переменной через строку' (@($style -match 'Module\.bsl:6 .*склейка текста').Count -eq 1)
Check 'текст запроса с «+» внутри литерала - не находка' (-not @(@($style) + @($stmtWarn) | Where-Object { $_ -match 'Module\.bsl:8 ' }).Count)
Check 'один НСтр с параметром на продолжении - не находка' (-not @($stmtWarn -match 'Module\.bsl:11 ').Count)
Remove-Item -Recurse -Force $tmp -ErrorAction SilentlyContinue
if ($fail) { "провалено: $fail"; exit 1 } else { 'все проверки прошли'; exit 0 }
