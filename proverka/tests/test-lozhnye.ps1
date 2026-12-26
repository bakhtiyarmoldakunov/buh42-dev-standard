# Тест №200: ложные находки шагов «б», д2а и д6 по разбору 8 запросов 26.12. Блоки и функции читаются из check-before-commit.ps1
# и analiz-pravki.ps1. Запуск: pwsh -File test-lozhnye.ps1; код 0 - все проверки прошли.
$ErrorActionPreference = 'Stop'
$src = Get-Content -LiteralPath (Join-Path $PSScriptRoot '..\scripts\check-before-commit.ps1') -Raw -Encoding UTF8
$bT = [regex]::Match($src, '(?s)# <б-задетые-начало>[^\r\n]*\r?\n(.*?)# <б-задетые-конец>').Groups[1].Value
$bF = [regex]::Match($src, '(?s)# <б-ложные-начало>[^\r\n]*\r?\n(.*?)# <б-ложные-конец>').Groups[1].Value
$d6f = [regex]::Match($src, '(?s)# <д6-ложные-начало>.*?# <д6-ложные-конец>').Value
$fail = 0
function Check([string]$n, [bool]$c) { if ($c) { "ok   $n" } else { "FAIL $n"; $script:fail++ } }
Check 'блоки найдены в скрипте' ([bool]$bT.Trim() -and [bool]$bF.Trim() -and [bool]$d6f.Trim())
. ([scriptblock]::Create($d6f))
$Worktree = Join-Path ([IO.Path]::GetTempPath()) ('t-200-' + [guid]::NewGuid().ToString('N').Substring(0, 8))
function Invoke-GitText([string[]]$a) { & git -c core.quotepath=off -C $Worktree @a 2>$null }
$f = 'src/configuration/CommonModules/М/Ext/Module.bsl'; $t = 'src/extensions/Buh42_CRM_Tests/CommonModules/Т/Ext/Module.bsl'
New-Item -ItemType Directory -Force (Split-Path (Join-Path $Worktree $f)), (Split-Path (Join-Path $Worktree $t)) | Out-Null
$old = @('Процедура А()', '	Х = 1;', 'КонецПроцедуры', 'Процедура Б()', '	У = 2;', 'КонецПроцедуры')
[IO.File]::WriteAllLines((Join-Path $Worktree $f), $old)
& git -C $Worktree init -q; & git -C $Worktree add -A; & git -C $Worktree -c user.email=t@t -c user.name=t commit -q -m base; & git -C $Worktree branch -q test
$Base = 'test'
# (1) старое замечание на строке 2 и новое такое же на добавленной строке 6: новым считается строка 6, а не 2.
$cur = @('Процедура А()', '	Х = 1;', 'КонецПроцедуры', 'Процедура Б()', '	У = 2;', '	З = 3;', 'КонецПроцедуры',
    'Функция Текст()', '	Возврат "строка', '	|строка', '	|строка";', 'КонецФункции',
    'Процедура В()', '	Для Сч = 1 По 3 Цикл', '		Сделать();', '	КонецЦикла;', 'КонецПроцедуры')
[IO.File]::WriteAllLines((Join-Path $Worktree $f), $cur)
$k = "$f|UnusedLocalVariable|Переменная"
$diag = @{ 'old' = @{ $k = @([pscustomobject]@{ Line = 2 }) }; 'new' = @{ $k = @([pscustomobject]@{ Line = 2; Code = 'UnusedLocalVariable'; Severity = 'Warning'; Msg = 'x' },
    [pscustomobject]@{ Line = 6; Code = 'UnusedLocalVariable'; Severity = 'Warning'; Msg = 'x' }) } }
$new = New-Object Collections.ArrayList
. ([scriptblock]::Create($bT))
Check 'сверх старых новым считается замечание на задетой строке' ($new.Count -eq 1 -and $new[0].Line -eq 6)
# (2) ложные блоки
$blocking = @(
    [pscustomobject]@{ File = $t; Line = 5; Code = 'PairingBrokenTransaction'; Severity = 'Error'; Msg = '' },
    [pscustomobject]@{ File = $f; Line = 5; Code = 'PairingBrokenTransaction'; Severity = 'Error'; Msg = '' },
    [pscustomobject]@{ File = $f; Line = 14; Code = 'UnusedLocalVariable'; Severity = 'Warning'; Msg = 'Переменная "Сч" не используется' },
    [pscustomobject]@{ File = $f; Line = 6; Code = 'UnusedLocalVariable'; Severity = 'Warning'; Msg = 'Переменная "З" не используется' },
    [pscustomobject]@{ File = $f; Line = 8; Code = 'MethodSize'; Severity = 'Warning'; Msg = '' },
    [pscustomobject]@{ File = $f; Line = 13; Code = 'MethodSize'; Severity = 'Warning'; Msg = '' })
[IO.File]::WriteAllLines((Join-Path $Worktree $t), @('Процедура Т()', '', '', '', '	НачатьТранзакцию();', 'КонецПроцедуры', 'Процедура После()', '	ОтменитьТранзакцию();', 'КонецПроцедуры'))
. ([scriptblock]::Create($bF))
$r = @($blocking | ForEach-Object { "$($_.Code):$($_.Line):$($_.File.Split('/')[1])" })
Check 'PairingBrokenTransaction в тесте с парой в модуле - не блок, в рабочем коде - блок' ($r -notcontains 'PairingBrokenTransaction:5:extensions' -and $r -contains 'PairingBrokenTransaction:5:configuration')
Check 'неиспользуемый счётчик цикла «Для Сч = 1 По N» - не блок, прочая переменная - блок' ($r -notcontains 'UnusedLocalVariable:14:configuration' -and $r -contains 'UnusedLocalVariable:6:configuration')
Check 'MethodSize метода из одного литерала - не блок, метода с циклом - блок' ($r -notcontains 'MethodSize:8:configuration' -and $r -contains 'MethodSize:13:configuration')
# (3) д2а и д6
Check 'сложение чисел: Сумма + Итог - не склейка' (Test-D6NumPlus 'Всего = Сумма + СуммаНДС;')
Check 'СтрДлина(...) + Поз - числа' (Test-D6NumPlus 'К = СтрДлина(Т) + Смещение;')
Check 'Текст + Имя - предупреждение остаётся' (-not (Test-D6NumPlus 'Т = Текст + Имя;'))
Check 'НомерДокумента + Текст - предупреждение остаётся (корень «Номер» не целым словом)' (-not (Test-D6NumPlus 'Т = НомерДокумента + Текст;'))
Check 'Сч + Шаг - числа' (Test-D6NumPlus 'Сч = Сч + Шаг;')
Check 'НСтр аргументом СтрШаблон - готовое предложение' (Test-D6FullSentences 'Т = СтрШаблон(НСтр("ru = ''%1 %2''"), НСтр("ru = ''Ошибка сети.''"), Х);')
Check 'НСтр аргументом СтрШаблон - кусок предложения' (-not (Test-D6FullSentences 'Т = СтрШаблон(НСтр("ru = ''Ошибка %1''"), НСтр("ru = ''в разборе''"));'))
$g = @('Если Поз > 0 И Поз < СтрДлина(Т) Тогда', '	П = СтрНайти(Т, ">", , Поз + 1);', 'КонецЕсли;', 'П = СтрНайти(Т, ">", , Поз2 + 1);')
Check 'СтрНайти с позицией под условием - не предупреждение' (Test-D6PosGuard $g 2 'Поз + 1')
Check 'СтрНайти с позицией без условия - предупреждение' (-not (Test-D6PosGuard $g 4 'Поз2 + 1'))
$m = @('Процедура Т1()', 'Документ = Документы.Счет.СоздатьДокумент();', 'Документ.Записать();', 'Ссылка = Документ.Ссылка;', 'Объект = Ссылка.ПолучитьОбъект();',
    'О2 = Чужая.ПолучитьОбъект();', 'КонецПроцедуры', 'Процедура Т2()', 'О3 = Ссылка.ПолучитьОбъект();', 'КонецПроцедуры')
Check 'ПолучитьОбъект у созданного тестом - не предупреждение' (Test-D6CreatedObj $m 5)
Check 'ПолучитьОбъект у чужой ссылки - предупреждение' (-not (Test-D6CreatedObj $m 6))
Check 'ПолучитьОбъект: присваивание в другом методе не засчитывается' (-not (Test-D6CreatedObj $m 9))
$j = @('Отбор = Новый Структура;', 'Отбор.Вставить("Сеанс", НомерСеансаИнформационнойБазы());', 'ВыгрузитьЖурналРегистрации(Т, Отбор);', '', 'ВыгрузитьЖурналРегистрации(Т2);')
Check 'журнал в тесте с отбором по сеансу - мягче (предупреждение)' (Test-D6SessionFilter $j 3)
Check 'журнал без отбора по сеансу - д8' (-not (Test-D6SessionFilter @('Отбор = Новый Структура;', 'ВыгрузитьЖурналРегистрации(Т2, Отбор);') 2))
Check 'экспортная без вызова: описание называет запрос-потребитель' (Test-D6ConsumerNamed @('- ДанныеОтчета вызовет следующий запрос «Анализ, часть 3» (!239)') 'ДанныеОтчета')
Check 'экспортная без вызова: имя без запроса - предупреждение' (-not (Test-D6ConsumerNamed @('- ДанныеОтчета добавлена') 'ДанныеОтчета'))
# №200: строка таблицы порчи не на задетой строке - таблица снята с другого состояния кода.
$bS = [regex]::Match($src, '(?s)# <порча-сдвиг-начало>[^\r\n]*\r?\n(.*?)# <порча-сдвиг-конец>').Groups[1].Value
Check 'блок сверки строк порчи найден' ([bool]$bS.Trim())
# $f сейчас: 1-7 методы А и Б (задета строка 6), 8-12 Текст, 13-17 В; пустая строка - нет
$addedByFile = @{ $f = New-Object 'Collections.Generic.HashSet[int]' }; [void]$addedByFile[$f].Add(5); $d6Cache = @{}
$rows = @("| ${f}:6 | > -> >= | Тест_А |", "| ${f}:5 | а | Т |", "| ${f}:2 | б | Т |", "| ${f}:9 | И -> ИЛИ | Тест_Б |", "| ${f}:40 | в | Т |", "| src/x/Другой.bsl:6 | а | Т |")
. ([scriptblock]::Create($bS))
$sj = $staleRows -join ' '
Check 'порча задетой строки и незадетой строки задетого метода - приняты' ($sj -notmatch "${f}:6(?!\d)" -and $sj -notmatch "${f}:5(?!\d)")
Check 'порча в незадетом методе, за концом файла, в другом файле - названы' ($staleRows.Count -eq 4 -and $sj -match "${f}:2(?!\d)" -and $sj -match "${f}:9" -and $sj -match ':40')
# №201: ответ по клеткам условия - по строке на клетку
$bK = [regex]::Match($src, '(?s)# <клетки-е2-начало>[^\r\n]*\r?\n(.*?)# <клетки-е2-конец>').Groups[1].Value
Check 'блок клеток е2 найден' ([bool]$bK.Trim())
$azAsk = @("  - ${f}:2 клетки условия из 2 признаков: 3 клеток (каждый) - по строке", "  - ${f}:9 клетки условия из 2 признаков: 3 клеток (каждый) - по строке")
$roundText = "| ${f}:2 | А ложь | Тест_1 |`n| ${f}:2 | Б ложь | Тест_2 |`n| ${f}:2 | обе | Тест_3 |`n| ${f}:9 | А ложь | Тест_4 |"
$revBad = New-Object Collections.ArrayList
. ([scriptblock]::Create($bK))
Check 'три строки на три клетки - принято, одна на три - названо' ($revBad.Count -eq 1 -and $revBad[0] -match ':9: строк ответа 1, клеток 3')
# №202: описание запроса (Попутно, Проверки) и Знач у &НаСервереБезКонтекста
$b202 = [regex]::Match($src, '(?s)# <д6-202-начало>.*?# <д6-202-конец>').Value
Check 'блок №202 найден' ([bool]$b202.Trim()); . ([scriptblock]::Create($b202))
[IO.File]::WriteAllLines((Join-Path $Worktree $t), @('Процедура Тест_Порядок() Экспорт', 'КонецПроцедуры'))
& git -C $Worktree add -A; & git -C $Worktree -c user.email=t@t -c user.name=t commit -q -m c2
$hd = (& git -C $Worktree rev-parse --short HEAD).Trim(); $StateHash = 'abcdef0123456789'
[IO.File]::AppendAllLines((Join-Path $Worktree $t), [string[]]@('// правка после коммита'))
& git -C $Worktree add -A; & git -C $Worktree -c user.email=t@t -c user.name=t commit -q -m c3
[IO.File]::AppendAllLines((Join-Path $Worktree $f), [string[]]@('// правка рабочего кода'))
$desc = @('## Карта правок', '- флажок «Использование» после записи (попутно)', '## Попутно', '- порядок строк: Тест_Порядок', '- текст ошибки: вручную: открыть форму', '- сортировка: Тест_НетТакого',
    '## Проверки', "- полный прогон тестов: $hd, без новых падений", '- порча строк: 7 из 7 упали', '- покрытие: 1234567 строк, все', '- стенд s2: abcdef01')
$dw = (Get-D6DescWarn $desc) -join "`n"
Check 'попутно в карте правок без теста - предупреждение, с тестом или вручную - нет' ($dw -match 'строка 2: .*попутная' -and $dw -notmatch 'строка (4|5): «')
Check 'попутно: названный тест не найден в тестовом расширении' ($dw -match 'строка 6: тест Тест_НетТакого не найден')
Check 'Проверки: без хеша (число из цифр - не хеш) - предупреждение' ($dw -match 'строка 9: .*без короткого хеша' -and $dw -match 'строка 10: .*без короткого хеша')
Check 'Проверки: код менялся после коммита - предупреждение, хеш состояния - нет' ($dw -match 'строка 8: .*менялся после' -and $dw -notmatch 'строка 11:')
Check 'нет раздела «Проверки» - предупреждение' (((Get-D6DescWarn @('## Что изменилось', '- одно')) -join ' ') -match 'нет раздела «Проверки»')
# №208 (!246): «как до правки» без теста, «автотестом не покрыть» и подмена &Вместо, число записей без даты
[IO.File]::AppendAllLines((Join-Path $Worktree $t), [string[]]@('&Вместо("ОтправитьЗапрос")', 'Функция Т_Отправить()', 'КонецФункции'))
$d8 = @('## Что изменилось', '- остальные базы обрабатываются как до правки', '- остальные базы как раньше, Тест_Порядок', '- ответ КОРП автотестом не покрыть: ОтправитьЗапрос',
    '- письмо автотестом не покрыть: ОтправитьПисьмо', '- отбор оставил 247 записей', '- отбор оставил 247 записей (чтение 26.12)', '## Проверки', "- прогон: $hd")
$dw8 = (Get-D6DescWarn $d8) -join "`n"
Check '№208: «как до правки» без теста - предупреждение, с тестом - нет' ($dw8 -match 'строка 2: .*как до правки' -and $dw8 -notmatch 'строка 3: ')
Check '№208: «автотестом не покрыть» - есть подмена названа, нет - вопрос' ($dw8 -match 'строка 4: .*подмена &Вместо уже есть для: ОтправитьЗапрос' -and $dw8 -match 'строка 5: .*можно ли подменить')
Check '№208: число записей без даты - предупреждение, с датой - нет' ($dw8 -match 'строка 6: .*без даты замера' -and $dw8 -notmatch 'строка 7: ')
Check '№208: «тест создаёт 3 записи» и версия 2.1.3 - без лишнего' (((Get-D6DescWarn @('- тест создаёт 3 записи', '- 5 баз, версия 2.1.3')) -join "`n") -notmatch 'строка 1: ' -and ((Get-D6DescWarn @('- тест создаёт 3 записи', '- 5 баз, версия 2.1.3')) -join "`n") -match 'строка 2: .*без даты')
$mon = 'src/configuration/DataProcessors/МониторингСервиса/Ext/ObjectModule.bsl'; $ka = 'src/configuration/CommonModules/Касса/Ext/Module.bsl'
New-Item -ItemType Directory -Force (Split-Path (Join-Path $Worktree $mon)), (Split-Path (Join-Path $Worktree $ka)) | Out-Null
[IO.File]::WriteAllLines((Join-Path $Worktree $mon), @('Процедура Обновить()', '	Б = М.ПолучитьБазыПоОперации(1);', 'КонецПроцедуры'))
[IO.File]::WriteAllLines((Join-Path $Worktree $ka), @('Процедура Сбор()', '	// М.ПолучитьБазыПоОперации - комментарий', '	Б = М.ПолучитьБазыПоОперации(2);', 'КонецПроцедуры'))
$cr = @([pscustomobject]@{ File = $f; Line = 1; Name = 'ПолучитьБазыПоОперации'; Signs = 'экспорт' })
$cw = (Get-D6CallerWarn $Worktree $cr 'Изменён отбор ПолучитьБазыПоОперации; сбор в модуле Касса проверен') -join "`n"
Check '№208: место вызова не в описании - предупреждение, названное в описании и комментарий - нет' ($cw -match 'МониторингСервиса/Ext/ObjectModule\.bsl:2 \(Обновить\)' -and $cw -notmatch 'Касса' -and @($cw -split "`n").Count -eq 1)
Check '№208: метод не назван в описании - места вызова не проверяются' ((Get-D6CallerWarn $Worktree $cr 'другое').Count -eq 0)
$zl = @('&НаСервереБезКонтекста', 'Функция А(Знач П1, П2, П3 = 0)', 'КонецФункции', '&НаСервере', 'Процедура Б(П)', 'КонецПроцедуры')
Check '&НаСервереБезКонтекста: параметры без Знач названы' ((Test-D6Znach $zl 2) -eq 'П2, П3')
Check '&НаСервере - без предупреждения' (-not (Test-D6Znach $zl 5))
# (4) вопрос описи «запись в журнал»: маска в методе есть - вопроса нет
. (Join-Path $PSScriptRoot '..\scripts\analiz-pravki.ps1')
$a2 = 'src/configuration/CommonModules/Ж/Ext/Module.bsl'; New-Item -ItemType Directory -Force (Split-Path (Join-Path $Worktree $a2)) | Out-Null
[IO.File]::WriteAllLines((Join-Path $Worktree $a2), @('Процедура Ж1(Т)', '	ЗаписьЖурналаРегистрации("И", , , , ТекстБезНомеров(Т));', 'КонецПроцедуры',
    'Процедура Ж2(Т)', '	ЗаписьЖурналаРегистрации("И", , , , Т);', 'КонецПроцедуры'))
$abf = @{ $a2 = New-Object 'Collections.Generic.HashSet[int]' }; 0..5 | ForEach-Object { [void]$abf[$a2].Add($_) }
$inv = Get-AzInventory $Worktree $abf
$ja = @($inv.Ask | Where-Object { $_ -match 'запись в журнал' })
Check 'запись в журнал: с маской - без вопроса, без маски - вопрос' ($ja.Count -eq 1 -and $ja[0] -match 'Ж2')
Remove-Item -Recurse -Force $Worktree
if ($fail) { exit 1 }
'все проверки прошли'
