# Тест proverka/scripts/analiz-pravki.ps1 (№186): игрушечный репозиторий, обращения в цикле, опись, условия, закрытие находок.
# Запуск: pwsh -File proverka/tests/test-analiz-pravki.ps1; код 0 - все проверки прошли.
$ErrorActionPreference = 'Stop'
$src = Get-Content -LiteralPath (Join-Path $PSScriptRoot '..\scripts\check-before-commit.ps1') -Raw -Encoding UTF8
. ([scriptblock]::Create([regex]::Match($src, '(?s)function Get-BslStatements.*?\r?\n}\r?\n').Value))
. (Join-Path $PSScriptRoot '..\scripts\analiz-pravki.ps1')
$fail = 0
function Check([string]$n, [bool]$c) { if ($c) { "ok   $n" } else { "FAIL $n"; $script:fail++ } }
$wt = Join-Path ([IO.Path]::GetTempPath()) ('t-az-' + [guid]::NewGuid().ToString('N').Substring(0, 8))
function Put([string]$rel, [string[]]$lines) { $p = Join-Path $wt $rel; New-Item -ItemType Directory -Force (Split-Path $p) | Out-Null; [IO.File]::WriteAllLines($p, $lines) }
$cm = 'src/configuration/CommonModules/Данные/Ext/Module.bsl'
$wm = 'src/configuration/CommonModules/Работа/Ext/Module.bsl'
Put $cm @(
    'Функция ПрочитатьОрганизацию(Ссылка) Экспорт', '	Запрос = Новый Запрос("ВЫБРАТЬ 1");', '	Возврат Запрос.Выполнить();', 'КонецФункции',
    'Функция Обёртка(Ссылка) Экспорт', '	Возврат ПрочитатьОрганизацию(Ссылка);', 'КонецФункции',
    'Функция Сложить(А, Б) Экспорт', '	Возврат А + Б;', 'КонецФункции',
    'Функция ВФайл(Т) Экспорт', '	Запись = Новый ЗаписьТекста(Т);', '	Запись.Записать("1");', 'КонецФункции')
Put 'src/configuration/CommonModules/КэшПовтИсп/Ext/Module.bsl' @('Функция Вид() Экспорт', '	Запрос = Новый Запрос;', '	Возврат Запрос.Выполнить();', 'КонецФункции')
Put $wm @(
    'Процедура Обойти(Список) Экспорт',                      # 1
    '	Для Каждого Эл Из Список Цикл',                       # 2
    '		Р = Данные.ПрочитатьОрганизацию(Эл);',             # 3 уровень 0 через вызов
    '		Р2 = Данные.Обёртка(Эл);',                         # 4 уровень 1
    '		С = Данные.Сложить(1, 2);',                        # 5 не база
    '		В = КэшПовтИсп.Вид();',                            # 6 кэш
    '		Объект = Эл.ПолучитьОбъект();',                    # 7 прямое
    '		Данные.ВФайл("т");',                               # 8 запись в файл - не база
    '	КонецЦикла;',                                         # 9
    '	// обращение в цикле: опрос клиентских баз, предел 50', # 10
    '	Для Каждого База Из Список Цикл',                     # 11
    '		Ответ = Транспорт.ВызватьИнструмент(База, "x");',  # 12 с пометкой - не находка
    '	КонецЦикла;',                                         # 13
    '	Пока Истина Цикл',                                    # 14
    '		Ответ = ВызватьИнструмент(Список, "x");',          # 15 внешний, без пометки
    '		Прервать;',
    '	КонецЦикла;',
    '	Если А = 1 И Б = 2 ИЛИ В Тогда',                       # 18 условие из 3 признаков
    '	КонецЕсли;',
    'КонецПроцедуры',
    'Процедура НеВызывается()',                              # 21 новый без вызова
    'КонецПроцедуры',
    'Процедура ПоОписанию()',                                # 23 в строке модуля - обработчик
    'КонецПроцедуры',
    'Процедура Вызывается()',                                # 25 вызывается ниже
    'КонецПроцедуры',
    'Процедура Старт() Экспорт', '	Вызывается();', '	О = Новый ОписаниеОповещения("ПоОписанию", ЭтотОбъект);', 'КонецПроцедуры')
Put 'src/configuration/CommonModules/Далёкий/Ext/Module.bsl' @('Функция Ф() Экспорт', '	Запрос = Новый Запрос;', 'КонецФункции')
& git -C $wt init -q; & git -C $wt add -A; & git -C $wt -c user.email=t@t -c user.name=t commit -q -m t
$abf = @{ $wm = (New-Object 'Collections.Generic.HashSet[int]') }; 0..30 | ForEach-Object { [void]$abf[$wm].Add($_) }
$idx = New-AzIndex $wt
Check 'индекс: прямое обращение уровня 0' ($idx.Methods['common:данные|прочитатьорганизацию'].Level -eq 0)
Check 'индекс: обёртка уровня 1' ($idx.Methods['common:данные|обёртка'].Level -eq 1)
Check 'индекс: запись в файл - не база' ($idx.Methods['common:данные|вфайл'].Level -lt 0)
Check 'индекс: модуль ПовтИсп - не база' ($idx.Methods['common:кэшповтисп|вид'].Level -lt 0)
# №195: индекс только по модулям в 3 переходах от задетых даёт те же находки, лишние модули не читаются
$idxL = New-AzIndex $wt @($abf.Keys)
$laL = Find-AzLoopAccess $wt $abf $idxL
$laF = Find-AzLoopAccess $wt $abf $idx
Check 'индекс от задетых: те же находки, что у полного' ((($laL.Direct + $laL.Indirect) -join "`n") -eq (($laF.Direct + $laF.Indirect) -join "`n") -and $laL.Indirect.Count -ge 2)
Check 'индекс от задетых: модуль без вызова из задетых не читается' ($idxL.Modules -lt $idx.Modules -and -not $idxL.Methods.ContainsKey('common:далёкий|ф'))
# цепочка на 3 перехода: задетый -> Ц1 -> Ц2 -> Ц3 (запрос): уровень 2 у Ц1.А
Put 'src/configuration/CommonModules/Ц1/Ext/Module.bsl' @('Функция А() Экспорт', '	Возврат Ц2.Б();', 'КонецФункции')
Put 'src/configuration/CommonModules/Ц2/Ext/Module.bsl' @('Функция Б() Экспорт', '	Возврат Ц3.В();', 'КонецФункции')
Put 'src/configuration/CommonModules/Ц3/Ext/Module.bsl' @('Функция В() Экспорт', '	Запрос = Новый Запрос;', '	Возврат Запрос.Выполнить();', 'КонецФункции')
$cm = 'src/configuration/CommonModules/Ц0/Ext/Module.bsl'
Put $cm @('Процедура П(С) Экспорт', '	Для Каждого Э Из С Цикл', '		Х = Ц1.А();', '	КонецЦикла;', 'КонецПроцедуры')
& git -C $wt add -A; & git -C $wt -c user.email=t@t -c user.name=t commit -q -m t2
$abfC = @{ $cm = (New-Object 'Collections.Generic.HashSet[int]') }; 0..5 | ForEach-Object { [void]$abfC[$cm].Add($_) }
$laC = Find-AzLoopAccess $wt $abfC (New-AzIndex $wt @($abfC.Keys))
Check 'индекс от задетых: цепочка через три модуля найдена' (($laC.Indirect -join ' ') -match 'Ц1\.А -> Ц2\.Б -> Ц3\.В \[запрос\]')
$la = Find-AzLoopAccess $wt $abf $idx
$dj = $la.Direct -join "`n"; $ij = $la.Indirect -join "`n"
Check 'прямое чтение объекта в цикле - находка' ($dj -match 'Module\.bsl:7 чтение объекта')
Check 'внешний вызов без пометки - находка' ($dj -match 'Module\.bsl:15 внешний вызов')
Check 'с пометкой опроса клиентских баз - не находка' ($dj -notmatch 'Module\.bsl:12' -and $ij -notmatch 'Module\.bsl:12')
Check 'вызов функции с запросом - предупреждение' ($ij -match 'Module\.bsl:3 ')
Check 'вызов на два уровня - предупреждение с цепочкой' ($ij -match 'Module\.bsl:4 .*Обёртка -> Данные\.ПрочитатьОрганизацию \[запрос\]')
Check 'функция без базы, кэш и запись в файл - не находки' ($ij -notmatch 'Module\.bsl:(5|6|8) ' -and $dj -notmatch 'Module\.bsl:(5|6|8) ')
$inv = Get-AzInventory $wt $abf
$uj = $inv.Unused -join "`n"
Check 'опись: метод без вызова - находка' ($uj -match 'НеВызывается')
Check 'опись: вызываемый и обработчик по строке - не находки' ($uj -notmatch 'метод Вызывается ' -and $uj -notmatch 'ПоОписанию')
$ob = @($inv.Rows | Where-Object { $_.Name -eq 'Обойти' })[0]
Check 'опись: признаки цикла и внешнего вызова' ($ob.Signs -match 'экспорт' -and $ob.Signs -match 'цикл' -and $ob.Signs -match 'чтение объекта' -and $ob.Signs -match 'внешний вызов')
$conds = Get-AzConditions $wt $abf
$c18 = @($conds | Where-Object { $_.Start -eq 18 })[0]
Check 'условие из трёх признаков найдено' ($c18 -and $c18.Signs -eq 3)
Check 'одна строка порчи на три признака - мало' ((Test-AzConditionRows @($c18) @("| $($wm):18 | И -> ИЛИ | Тест_А |")).Count -eq 1)
Check 'три строки порчи - достаточно' ((Test-AzConditionRows @($c18) @("| $($wm):18 | а | Т1 |", "| $($wm):18 | б | Т2 |", "| $($wm):18 | в | Т3 |")).Count -eq 0)
Check 'три одинаковые порчи - мало' ((Test-AzConditionRows @($c18) @("| $($wm):18 | а | Т1 |", "| $($wm):18 | а | Т2 |", "| $($wm):18 | А | Т3 |")).Count -eq 1)
$aj = $inv.Ask -join "`n"
Check 'опись: экспорт с чтением без проверки прав - вопрос ревьюеру' ($aj -match 'Module\.bsl:1 Обойти - доступ к данным')
# закрытие находок
Put 'src/extensions/Buh42_CRM_Tests/CommonModules/Тест_Р/Ext/Module.bsl' @('Процедура Тест_ЧитаетОдинРаз() Экспорт', 'КонецПроцедуры')
$r1 = Join-Path $wt 'k1.md'; $r2 = Join-Path $wt 'k2.md'; $r3 = Join-Path $wt 'k3.md'
Set-Content $r1 @('- Н1 (ошибка): чтение в цикле', '- Н2 (риск): нет теста') -Encoding UTF8
Set-Content $r2 @("Н1 закрыта: $($wm):3, тест Тест_Р.Тест_ЧитаетОдинРаз") -Encoding UTF8
Check 'нет ответа по Н2 - находка' ((Test-AzReviewRounds @($r1, $r2) $wt) -join ' ' -match 'нет ответа по Н2')
Set-Content $r2 @("Н1 закрыта: $($wm):3, тест Тест_Р.Тест_ЧитаетОдинРаз", 'Н2 не закрыта: тест ещё не написан', '- Н3 (риск): новый') -Encoding UTF8
Set-Content $r3 @("Н2 закрыта: $($wm):5, тест Тест_ЧитаетОдинРаз", 'Н3 решение пользователя: журнал фичи №12', '3:чисто') -Encoding UTF8
$jr = Join-Path $wt 'journal.md'; Set-Content $jr @('| № | Дата | Решение | Почему | Кто | Статус |', '| 12 | 26.12 | x | y | вы | действует |', '| 13 | 26.12 | x | y | Claude | действует |') -Encoding UTF8
$t0 = Test-AzReviewRounds @($r1, $r2, $r3) $wt $null $jr; $t0; Check 'все закрыты к третьему кругу - чисто' ($t0.Count -eq 0)
Check 'решение пользователя без журнала - находка' ((Test-AzReviewRounds @($r1, $r2, $r3) $wt) -join ' ' -match 'нет журнала фичи')
Check 'тест закрытия не из этой правки - находка' ((Test-AzReviewRounds @($r1, $r2, $r3) $wt 'Процедура Тест_Другой()' $jr) -join ' ' -match 'Тест_ЧитаетОдинРаз, а среди тестов')
Set-Content $r3 @("Н2 закрыта: $($wm):5, тест Тест_ЧитаетОдинРаз", 'Н3 решение пользователя: журнал фичи №13') -Encoding UTF8
Check 'решение Claude - не решение пользователя' ((Test-AzReviewRounds @($r1, $r2, $r3) $wt $null $jr) -join ' ' -match 'строка №13')
Set-Content $r1 @('- Н1 (риск, расширение объёма): ключ внутри значения') -Encoding UTF8
Set-Content $r2 @("Н1 закрыта: $($wm):3, тест Тест_ЧитаетОдинРаз") -Encoding UTF8
Check 'расширение объёма без обоснования - находка' ((Test-AzReviewRounds @($r1, $r2) $wt $null $jr) -join ' ' -match 'без «подтверждённый объём')
Set-Content $r1 @('- Н1 (риск, расширение объёма): подтверждённый объём без этого работает верно на чистых тегах') -Encoding UTF8
Check 'расширение объёма с обоснованием - чисто' ((Test-AzReviewRounds @($r1, $r2) $wt $null $jr).Count -eq 0)
Set-Content $r1 @('- Н1 (ошибка): чтение в цикле', '- Н2 (риск): нет теста') -Encoding UTF8
Set-Content $r2 @("Н1 закрыта: $($wm):3, тест Тест_Р.Тест_ЧитаетОдинРаз", 'Н2 не закрыта: тест ещё не написан', '- Н3 (риск): новый') -Encoding UTF8
Set-Content $r3 @("Н2 закрыта: $($wm):5, тест Тест_Выдуманный", 'Н3 решение пользователя: журнал фичи №12') -Encoding UTF8
Check 'закрыта несуществующим тестом - находка' ((Test-AzReviewRounds @($r1, $r2, $r3) $wt $null $jr) -join ' ' -match 'Тест_Выдуманный')
Set-Content $r3 @('Н2 закрыта: исправлено', 'Н3 решение пользователя: согласовано') -Encoding UTF8
$t = (Test-AzReviewRounds @($r1, $r2, $r3) $wt) -join ' '
Check 'закрыта без файла и теста, решение без номера - находки' ($t -match 'Н2 закрыта без' -and $t -match 'Н3 - решение пользователя без номера')
# опись №195: новый - все строки добавлены; вопрос о правах - только если задета строка доступа (или метод новый)
$om = 'src/configuration/CommonModules/Опись/Ext/Module.bsl'
Put $om @('Функция Ч(С) Экспорт', '	Запрос = Новый Запрос;', '	Х = 1;', '	Возврат Запрос.Выполнить();', 'КонецФункции')
function InvOf([int[]]$lines) { $a = @{ $om = (New-Object 'Collections.Generic.HashSet[int]') }; foreach ($l in $lines) { [void]$a[$om].Add($l) }; Get-AzInventory $wt $a }
$iA = InvOf @(2); $iB = InvOf @(1); $iC = InvOf @(0); $iD = InvOf @(0, 1, 2, 3)
Check 'опись: задета строка без доступа - без вопроса о правах, метод не новый' (-not (($iA.Ask -join ' ') -match 'Ч - доступ') -and -not @($iA.Rows)[0].New)
Check 'опись: задета строка запроса - вопрос о правах' (($iB.Ask -join ' ') -match 'Module\.bsl:1 Ч - доступ')
Put 'src/configuration/CommonModules/Опись2/Ext/Module.bsl' @('Функция Ш() Экспорт', '	Запрос = Новый Запрос;', '	Запрос.Текст = "ВЫБРАТЬ 1";', '	Возврат Запрос.Выполнить();', 'КонецФункции')
$a2 = @{ 'src/configuration/CommonModules/Опись2/Ext/Module.bsl' = (New-Object 'Collections.Generic.HashSet[int]') }; [void]$a2['src/configuration/CommonModules/Опись2/Ext/Module.bsl'].Add(2)
Check 'опись: изменён текст запроса - вопрос о правах (№196)' (((Get-AzInventory $wt $a2).Ask -join ' ') -match 'Ш - доступ')
Put 'src/configuration/CommonModules/Опись3/Ext/Module.bsl' @('Функция Щ(М) Экспорт', '	Запрос = Новый Запрос;', '	Запрос.Текст = "ВЫБРАТЬ', '	|	К.Ссылка', '	|ИЗ Справочник.К КАК К";', '	М.Удалить(0);', '	Возврат Запрос.Выполнить();', 'КонецФункции')
function Inv3([int]$l) { $a = @{ 'src/configuration/CommonModules/Опись3/Ext/Module.bsl' = (New-Object 'Collections.Generic.HashSet[int]') }; [void]$a['src/configuration/CommonModules/Опись3/Ext/Module.bsl'].Add($l); ((Get-AzInventory $wt $a).Ask -join ' ') }
Check 'опись: задета строка «|ИЗ ...» текста запроса - вопрос о правах' ((Inv3 4) -match 'Щ - доступ')
Check 'опись: задета строка Массив.Удалить - без вопроса' ((Inv3 5) -notmatch 'Щ - доступ')
Check 'опись: изменён только заголовок - не новый' (-not @($iC.Rows)[0].New)
Check 'опись: все строки добавлены - новый (Возврат и Конец могут совпасть со старыми)' (@($iD.Rows)[0].New -and @(InvOf @(0, 1, 2))[0].Rows[0].New)
# требования стандартов (№187)
$sm = 'src/extensions/Buh42_CRM_Agent/CommonModules/Ст/Ext/Module.bsl'
Put $sm @(
    'Процедура А() Экспорт',                                   # 1
    '	Попытка',
    '		Х = 1;',
    '	Исключение',
    '		Т = ОписаниеОшибки();',                               # 5
    '	КонецПопытки;',
    '	НачатьТранзакцию();',
    '	О = Транспорт.ВызватьИнструмент(1, "x");',               # 8 внешний в транзакции
    '	ЗафиксироватьТранзакцию();',
    '	О2 = Транспорт.ВызватьИнструмент(1, "x");',              # 10 после фиксации - не находка
    'КонецПроцедуры',
    '&Вместо("Записать")',
    'Процедура Б_Записать()',                                  # 13 без ПродолжитьВызов
    '	Х = 1;',
    'КонецПроцедуры',
    '&Вместо("Прочитать")',
    'Процедура Б_Прочитать()',                                 # 17 с ПродолжитьВызов
    '	ПродолжитьВызов();',
    'КонецПроцедуры')
$abf2 = @{ $sm = (New-Object 'Collections.Generic.HashSet[int]') }; 0..20 | ForEach-Object { [void]$abf2[$sm].Add($_) }
$sa = (Get-AzStandardAsks $wt $abf2) -join "`n"
Check 'ОписаниеОшибки() - вопрос' ($sa -match 'Module\.bsl:5 ОписаниеОшибки')
Check 'внешний вызов в транзакции - вопрос, после фиксации - нет' ($sa -match 'Module\.bsl:8 внешний вызов внутри транзакции' -and $sa -notmatch 'Module\.bsl:10 ')
Check '&Вместо без ПродолжитьВызов - вопрос, с ним - нет' ($sa -match 'Module\.bsl:13 Б_Записать' -and $sa -notmatch 'Б_Прочитать')
$abf3 = @{ $sm = (New-Object 'Collections.Generic.HashSet[int]') }; [void]$abf3[$sm].Add(17)
Check 'незадетые методы - без вопросов' (((Get-AzStandardAsks $wt $abf3) -join ' ') -notmatch 'Module\.bsl:(5|8|13) ')
# №200: задетый метод доходит до цикла с обращением, хотя строки цикла не задеты (!223, !233, !246)
Put 'src/configuration/CommonModules/Р1/Ext/Module.bsl' @(
    'Функция ВсеБазы(С) Экспорт', '	Для Каждого Б Из С Цикл', '		Р = ОднаБаза(Б);', '	КонецЦикла;', 'КонецФункции',   # 1-5 цикл -> уровень 0
    'Функция ОднаБаза(Б)', '	Возврат Транспорт.ВызватьИнструмент(Б, "x");', 'КонецФункции',                              # 6-8
    'Функция Помеченная(С) Экспорт', '	// обращение в цикле: опрос клиентских баз, предел 50 (до 50 баз)', '	Для Каждого Б Из С Цикл', '		Р = ОднаБаза(Б);', '	КонецЦикла;', 'КонецФункции',  # 9-14
    'Функция Обёртка(С) Экспорт', '	Возврат ВсеБазы(С);', 'КонецФункции')                                                  # 15-17
$rm = 'src/configuration/CommonModules/Р2/Ext/Module.bsl'
Put $rm @(
    'Функция Изменённая(С) Экспорт', '	Х = 1;', '	Возврат Р1.Обёртка(С);', 'КонецФункции',                       # 1-4: через 2 уровня
    'Функция СвойЦикл(С) Экспорт', '	Х = 2;', '	Для Каждого Э Из С Цикл', '		О = Э.ПолучитьОбъект();', '	КонецЦикла;', 'КонецФункции',   # 5-10: свой незадетый цикл
    'Функция ПоПомеченной(С) Экспорт', '	Х = 3;', '	Возврат Р1.Помеченная(С);', 'КонецФункции',                  # 11-14: цикл с пометкой
    'Функция НеЗадета(С) Экспорт', '	Возврат Р1.ВсеБазы(С);', 'КонецФункции')                                     # 15-17
& git -C $wt add -A; & git -C $wt -c user.email=t@t -c user.name=t commit -q -m t3
$abfR = @{ $rm = (New-Object 'Collections.Generic.HashSet[int]') }; foreach ($q in 1, 5, 11) { [void]$abfR[$rm].Add($q) }
$idxR = New-AzIndex $wt @($abfR.Keys)
$laR = Find-AzLoopAccess $wt $abfR $idxR
$rr = (Find-AzReachLoops $wt $abfR $idxR (@($laR.Direct) + @($laR.Indirect))) -join "`n"
Check 'цикл в вызываемом через 2 уровня - предупреждение' ($rr -match 'Module\.bsl:1 Изменённая .*Р1\.обёртка -> Р1\.всебазы \[цикл: через')
Check 'свой незадетый цикл с чтением объекта - предупреждение' ($rr -match 'Module\.bsl:5 СвойЦикл - цикл в самом методе .*чтение объекта')
Check 'цикл с пометкой исключения - без предупреждения' ($rr -notmatch 'ПоПомеченной')
Check 'незадетый метод - без предупреждения' ($rr -notmatch 'НеЗадета')
$abfR2 = @{ $rm = (New-Object 'Collections.Generic.HashSet[int]') }; [void]$abfR2[$rm].Add(7)
$laR2 = Find-AzLoopAccess $wt $abfR2 $idxR
$rr2 = Find-AzReachLoops $wt $abfR2 $idxR (@($laR2.Direct) + @($laR2.Indirect))
Check 'задетая строка цикла уже в д10 - второй раз не пишется' ($laR2.Direct.Count -eq 1 -and @($rr2).Count -eq 0)
# №201: клетки условия и входа, перехваты тестового расширения - строки для отдельного проверяющего клеток
$cl = 'src/configuration/CommonModules/К1/Ext/Module.bsl'
Put $cl @('Функция Отбор(Вид, Знач Сумма = 0) Экспорт', '	Если Вид = 1 И Сумма > 0 ИЛИ Вид = 2 Тогда', '		Возврат 1;', '	КонецЕсли;', '	Если Вид = 3 Тогда', '	КонецЕсли;', 'КонецФункции')
$tx = 'src/extensions/Buh42_CRM_Tests/CommonModules/К1/Ext/Module.bsl'
Put $tx @('&Вместо("Отбор")', 'Функция Т_Отбор(Вид, Сумма)', '	УстановитьПривилегированныйРежим(Истина);', '	Возврат ПродолжитьВызов(Вид, Сумма);', 'КонецФункции', '&После("Старое")', 'Процедура Т_Старое()', 'КонецПроцедуры',
    '&Вместо("Другое")', 'Процедура Т_Другое()', 'КонецПроцедуры')
Put 'src/configuration/CommonModules/К1.xml' @('<Server>true</Server><ExternalConnection>true</ExternalConnection>')
$abfK = @{ $cl = (New-Object 'Collections.Generic.HashSet[int]'); $tx = (New-Object 'Collections.Generic.HashSet[int]') }
0..6 | ForEach-Object { [void]$abfK[$cl].Add($_) }; 0..4 | ForEach-Object { [void]$abfK[$tx].Add($_) }; 8..10 | ForEach-Object { [void]$abfK[$tx].Add($_) }
$ca = (Get-AzCellAsks (Get-AzConditions $wt $abfK) (Get-AzInventory $wt $abfK).Rows $wt $abfK) -join "`n"
Check 'клетки: условие из 3 признаков - строка, простое условие - нет' ($ca -match 'К1/Ext/Module\.bsl:2 клетки условия из 3 признаков: 4 клеток' -and $ca -notmatch 'Module\.bsl:5 ')
Check 'клетки смешанного И/ИЛИ - по скобкам' ($ca -match 'Module\.bsl:2 клетки .*по скобкам')
Check '№206: «клетки входа» по параметру целиком больше нет' ($ca -notmatch 'клетки входа')
$ia = (Get-AzInterceptAsks $wt $abfK) -join "`n"
Check '№206: перехват с повышением прав - строка' ($ia -match 'Tests/CommonModules/К1/Ext/Module\.bsl:1 перехват &Вместо\("Отбор"\) повышает права')
Check '№206: задетый перехват без повышения прав и незадетый - без строки' ($ia -notmatch 'Другое' -and $ia -notmatch 'Старое')
# №203: сбор строк клеток в check-before-commit - сами строки, а не список (в д6 печаталось «System.Collections.ArrayList»)
$bC = [regex]::Match($src, '(?s)# <клетки-сбор-начало>[^\r\n]*\r?\n(.*?)# <клетки-сбор-конец>').Groups[1].Value
Check 'блок сбора клеток найден' ([bool]$bC.Trim())
$Worktree = $wt; $addedByFile = $abfK; $azConds = Get-AzConditions $wt $abfK; $azInv = Get-AzInventory $wt $abfK
. ([scriptblock]::Create($bC))
$printed = (@($azCells) | ForEach-Object { "$_" }) -join "`n"
Check 'клетки в д6 - строки с местом, не «System.Collections.ArrayList»' (@($azCells | Where-Object { $_ -isnot [string] }).Count -eq 0 -and $printed -notmatch 'System\.Collections' -and
    $printed -match 'К1/Ext/Module\.bsl:2 клетки условия' -and $printed -match 'перехват &Вместо\("Отбор"\) повышает')
# №203: е2 на собранных строках: без отчёта кругов каждое место клеток и перехвата названо «нет ответа» (раньше список молча проходил)
$bE = [regex]::Match($src, '(?s)# <клетки-е2-начало>[^\r\n]*\r?\n(.*?)# <клетки-е2-конец>').Groups[1].Value
& {
    $azAsk = @($azCells); $roundText = '| нет ответов |'; $revBad = New-Object Collections.ArrayList
    . ([scriptblock]::Create($bE))
    $rb = $revBad -join "`n"
    Check 'е2: место клеток и перехвата без ответа - названо' ($rb -match 'нет ответа ревьюера по строке описи src/configuration/CommonModules/К1/Ext/Module\.bsl:2' -and $rb -match 'Tests/CommonModules/К1/Ext/Module\.bsl:1')
}
$c2 = 'src/configuration/CommonModules/К2/Ext/Module.bsl'
Put $c2 @('Функция А(Х, Знач Строки, Опции = Неопределено) Экспорт', '	Если Х = 1 ИЛИ Х = 2 Тогда', '	КонецЕсли;', '	Если СтрДлина(Опции.Код) = 9 Тогда', '	КонецЕсли;',
    '	Для Каждого Стр Из Строки Цикл', '		Сумма = Стр.Сумма + Стр["Ставка"];', '	КонецЦикла;', '	Если Опции.Свойство("Флаг") Тогда', '	КонецЕсли;', '	// Опции.Комментарий', '	Возврат Х.Количество();', 'КонецФункции',
    'Функция Б(Х) Экспорт', '	Возврат Х.Поле;', 'КонецФункции', 'Функция В(Пар) Экспорт', '	А = Пар.Старое;', '	Б = Пар.Новое;', '	Если СтрНайти(Пар.Новое, "x") > 0 Тогда', '	КонецЕсли;', 'КонецФункции')
$wm = 'src/configuration/Catalogs/Аккаунты/Ext/ObjectModule.bsl'
Put $wm @('Процедура ПередЗаписью(Отказ)', '	Если ОбменДанными.Загрузка Тогда', '		Возврат;', '	КонецЕсли;', '	ПроверитьНовое(Отказ);', 'КонецПроцедуры',
    'Процедура ПриЗаписи(Отказ)', '	Если ОбменДанными.Загрузка Тогда', '		Возврат;', '	КонецЕсли;', '	Старое();', 'КонецПроцедуры')
$tm = 'src/extensions/Buh42_CRM_Tests/Catalogs/Аккаунты/Ext/ManagerModule.bsl'
Put $tm @('Процедура Создать() Экспорт', '	О.ОбменДанными.Загрузка = Истина;', '	О.Записать();', 'КонецПроцедуры')
$abf2 = @{ $c2 = (New-Object 'Collections.Generic.HashSet[int]'); $wm = (New-Object 'Collections.Generic.HashSet[int]'); $tm = (New-Object 'Collections.Generic.HashSet[int]') }
1..11 | ForEach-Object { [void]$abf2[$c2].Add($_) }; 18..19 | ForEach-Object { [void]$abf2[$c2].Add($_) }; [void]$abf2[$wm].Add(4); 0..3 | ForEach-Object { [void]$abf2[$tm].Add($_) }
$ca2 = (Get-AzCellAsks (Get-AzConditions $wt $abf2) (Get-AzInventory $wt $abf2).Rows $wt $abf2) -join "`n"
Check 'клетки ИЛИ - каждый истинен при остальных ложных' ($ca2 -match 'К2/Ext/Module\.bsl:2 клетки условия из 2 признаков: 3 клеток \(каждый признак истинен при остальных ложных')
Check '№206: сравнение длины в условии - вопрос о значении не из набора' ($ca2 -match 'К2/Ext/Module\.bsl:4 сравнение длины' -and $ca2 -notmatch 'Module\.bsl:2 сравнение')
Check '№206: поля входа - поля структуры, элементов коллекции, Свойство и [""], без вызовов методов и комментариев' (
    $ca2 -match 'К2/Ext/Module\.bsl:1 поля входа А: Опции\.Код, Опции\.Флаг, Строки\[\]\.Сумма, Строки\[\]\.Ставка - ' -and $ca2 -notmatch 'Количество' -and $ca2 -notmatch 'Комментарий')
Check '№206: незадетый старый метод - без полей входа' ($ca2 -notmatch 'поля входа Б')
Check '№206: старый метод с задетым телом - только поля добавленных строк; СтрНайти > 0 - не вопрос' ($ca2 -match 'поля входа В: Пар\.Новое - ' -and $ca2 -notmatch 'Пар\.Старое' -and $ca2 -notmatch 'Module\.bsl:20 сравнение')
# №207: фрагмент E15 - параметр передан в функцию того же модуля, поля читаются там (через элемент коллекции и Свойство)
$c3 = 'src/configuration/Catalogs/Базы/Ext/ManagerModule.bsl'
Put $c3 @('Функция Разобрать(Кандидаты, Опции) Экспорт', '	Если Не ВходРазбораВерный(Кандидаты) Тогда', '		Возврат Неопределено;', '	КонецЕсли;', '	Возврат Опции.ОбластьДанных;', 'КонецФункции',
    'Функция ВходРазбораВерный(Знач Список)', '	Для Каждого К Из Список Цикл', '		Если Не К.Свойство("Ссылка") Или ТипЗнч(К.ИмяБазы) <> Тип("Строка") Тогда', '			Возврат Ложь;', '		КонецЕсли;',
    '		Ид = К["CoreDatabaseID"];', '	КонецЦикла;', '	Возврат Проверить(Список);', 'КонецФункции', 'Функция Проверить(Л)', '	Возврат Л.Количество() > 0 И Л.Признак;', 'КонецФункции')
$abf3 = @{ $c3 = (New-Object 'Collections.Generic.HashSet[int]') }; 1..4 | ForEach-Object { [void]$abf3[$c3].Add($_) }
$ca3 = (Get-AzCellAsks (Get-AzConditions $wt $abf3) (Get-AzInventory $wt $abf3).Rows $wt $abf3) -join "`n"
Check '№207: поля из функции того же модуля - все четыре и второй уровень' ($ca3 -match 'поля входа Разобрать: [^\r\n]*Опции\.ОбластьДанных' -and $ca3 -match 'Кандидаты\[\]\.Ссылка' -and
    $ca3 -match 'Кандидаты\[\]\.ИмяБазы' -and $ca3 -match 'Кандидаты\[\]\.CoreDatabaseID' -and $ca3 -match 'Кандидаты\.Признак' -and $ca3 -notmatch 'Количество')
$ia2 = (Get-AzInterceptAsks $wt $abf2) -join "`n"
Check '№206: обработчик записи рабочего кода выходит по загрузке раньше новой строки - строка' ($ia2 -match 'Аккаунты/Ext/ObjectModule\.bsl:2 обработчик ПередЗаписью выходит по ОбменДанными\.Загрузка раньше новой строки 5')
Check '№206: обработчик без новых строк после выхода и методы тестов с загрузкой - без строки' ($ia2 -notmatch 'ПриЗаписи' -and $ia2 -notmatch 'ManagerModule')
Remove-Item -Recurse -Force $wt -ErrorAction SilentlyContinue
if ($fail) { "провалено: $fail"; exit 1 } else { 'все проверки прошли'; exit 0 }
