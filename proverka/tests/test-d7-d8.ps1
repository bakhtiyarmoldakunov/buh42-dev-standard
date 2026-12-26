# Тест шагов д7 и д8 check-before-commit.ps1 (№176): блоки читаются из самого скрипта и выполняются на игрушечном
# репозитории после того, как шаг «г» объявил [xml]-переменную (так находки терялись в !236). Запуск: pwsh -File test-d7-d8.ps1
# Код 0 - все проверки прошли, 1 - нет. Нужны git и PowerShell 5.1+ (в облаке - pwsh).
$ErrorActionPreference = 'Stop'
$src = Get-Content -LiteralPath (Join-Path $PSScriptRoot '..\scripts\check-before-commit.ps1') -Raw -Encoding UTF8
$tmp = Join-Path ([IO.Path]::GetTempPath()) ('t-d7d8-' + [guid]::NewGuid().ToString('N').Substring(0, 8))
$mod = Join-Path $tmp 'src/configuration/CommonModules/М/Ext'; $tst = Join-Path $tmp 'src/extensions/Buh42_CRM_Tests/CommonModules/Тест_А/Ext'
New-Item -ItemType Directory -Force $mod, $tst | Out-Null
$code = "Процедура А(Ответ)`r`n`tТекстОшибки = СтрШаблон(НСтр(""ru = 'значение %1'""),`r`n`t`tЛев(Ответ.Объект, 50));`r`n`tМодуль.ВызватьНеожиданныйОтвет(ТекстОшибки);`r`nКонецПроцедуры`r`n"
$code += "`r`nПроцедура Б(Части)`r`n`tП = Лев(Части[0], 1);`r`n`tТ = ТекстБезНомеров(П);`r`n`tВызватьИсключение Т;`r`nКонецПроцедуры`r`n"   # №195: знак, не обрезка
[IO.File]::WriteAllText((Join-Path $mod 'Module.bsl'), $code)
& git -C $tmp init -q; & git -C $tmp -c user.email=t@t -c user.name=t commit -q --allow-empty -m base; & git -C $tmp branch -q test
& git -C $tmp checkout -q -b new; & git -C $tmp add -A; & git -C $tmp -c user.email=t@t -c user.name=t commit -q -m new
$Worktree = $tmp; $Base = 'test'; $branch = 'new'; $warn6 = New-Object Collections.ArrayList
function Invoke-GitText([string[]]$a) { & git -c core.quotepath=off -C $Worktree @a 2>$null }
$added = New-Object Collections.ArrayList
$L = [IO.File]::ReadAllLines((Join-Path $mod 'Module.bsl')); for ($i = 0; $i -lt $L.Count; $i++) { [void]$added.Add(@('src/configuration/CommonModules/М/Ext/Module.bsl', ($i + 1), $L[$i])) }
[void]$added.Add(@('src/extensions/Buh42_CRM_Tests/CommonModules/Тест_А/Ext/Module.bsl', 1, "`tВыгрузитьЖурналРегистрации(Т, Отбор);"))
[xml]$x = '<testsuites/>'; [xml]$yaxXml = '<testsuites/>'   # как после шага «г»
$Steps = [ordered]@{}; function Step([string]$name, [bool]$ok, [string]$text) { $Steps[$name] = [pscustomobject]@{ Ok = $ok; Text = $text } }
$d8block = [regex]::Match($src, "(?s)\`$newExports = New-Object.*?(?=\r?\n    if \(\`$a\[0\] -notlike 'src/\*\.bsl')").Value + "`n}"
$d7block = [regex]::Match($src, '(?s)# <д7-начало>[^\r\n]*\r?\n(.*?)# <д7-конец>').Groups[1].Value
$tail = [regex]::Match($src, "(?s)\`$cutBad = @\(\`$cutBad \| Sort-Object -Unique\).*?Step 'д8[^\r\n]*").Value
$d6f = [regex]::Match($src, '(?s)# <д6-ложные-начало>.*?# <д6-ложные-конец>').Value; . ([scriptblock]::Create($d6f))   # №200: признаки ложных
$fail = 0
foreach ($b in @($d8block, $d7block, $tail)) { if (-not $b.Trim()) { "FAIL: блок не найден в скрипте"; $fail++ } }
. ([scriptblock]::Create($d8block)); . ([scriptblock]::Create($d7block)); . ([scriptblock]::Create($tail))
function Check([string]$n, [bool]$c) { if ($c) { "ok   $n" } else { "FAIL $n"; $script:fail++ } }
Check 'д7 не пройден (обрезка в строке-продолжении, обёртка Вызвать…)' (-not $Steps['д7. Обрезка без маски номеров'].Ok)
Check 'д8 не пройден (журнал напрямую в тесте)' (-not @($Steps.Keys | Where-Object { $_ -like 'д8.*' } | ForEach-Object { $Steps[$_] } | Where-Object { -not $_.Ok }).Count -eq 0)
Check 'д7 называет место' ($Steps['д7. Обрезка без маски номеров'].Text -match 'Module\.bsl:2')
Check 'д7: Лев(..., 1) выше маски - не обрезка (№195)' ($Steps['д7. Обрезка без маски номеров'].Text -notmatch 'выше маски')
# Класс ошибок: ошибка выполнения внутри шага даёт шаг «з», а не тихий «пройден».
$trapLine = [regex]::Match($src, '(?m)^trap \{[^\r\n]*').Value
Check 'trap в скрипте есть' ([bool]$trapLine)
$probe = '$ScriptErrors = New-Object Collections.ArrayList' + "`n" + $trapLine + "`n" + '[xml]$q = ''<a/>''; foreach ($q in @(''s'')) { }; $ScriptErrors.Count'
$cnt = & ([scriptblock]::Create($probe)) | Select-Object -Last 1
Check 'ошибка преобразования поймана trap' ([int]$cnt -ge 1)
Check 'шаг «з» есть в скрипте' ($src -match "Step 'з\. Ошибки выполнения скрипта'")
Remove-Item -Recurse -Force $tmp -ErrorAction SilentlyContinue
if ($fail) { "провалено: $fail"; exit 1 } else { 'все проверки прошли'; exit 0 }
