# Разбор правки для check-before-commit.ps1 (№186): обращения к базе и внешним сервисам в цикле (в том числе через
# вызванную функцию на два уровня), опись изменённых методов, признаки сложных условий против таблицы порчи, закрытие
# находок ревью по отчётам кругов. Подключается из check-before-commit.ps1 точкой после функции Get-BslStatements;
# тест - proverka/tests/test-analiz-pravki.ps1. Строки кода в отчёт не пишутся: файл, строка, вид находки.

$AzW = '[\wА-Яа-яЁё]'
$AzOkRx = '//\s*обращение в цикле:\s*(опрос клиентских баз|листание страниц)\s*,\s*предел\s+\d+'
# Менеджеры объектов: «Справочники.Х.Метод(» ведёт в модуль менеджера Х.
$AzManagers = @{ 'Catalogs' = 'Справочники'; 'Documents' = 'Документы'; 'InformationRegisters' = 'РегистрыСведений'; 'AccumulationRegisters' = 'РегистрыНакопления';
    'Reports' = 'Отчеты'; 'DataProcessors' = 'Обработки'; 'ChartsOfCharacteristicTypes' = 'ПланыВидовХарактеристик'; 'BusinessProcesses' = 'БизнесПроцессы'; 'Tasks' = 'Задачи' }
$AzMgrRx = '(?:Справочники|Документы|РегистрыСведений|РегистрыНакопления|Отчеты|Обработки|ПланыВидовХарактеристик|БизнесПроцессы|Задачи|Константы)'
# Объекты, у которых «.Записать(» и «.Выполнить(» - не база (запись в файл, поток, текст).
$AzNotDbRx = 'Новый\s+(ЗаписьXML|ЗаписьJSON|ЗаписьТекста|ТекстовыйДокумент|ЗаписьДанных|ЗаписьFastInfoset|ТабличныйДокумент|ЗаписьZipФайла|ЗаписьHTML|ЗаписьDOM|ПотокВПамяти|ФайловыйПоток|ХешированиеДанных|ДокументDOM|ЧтениеXML|ЧтениеJSON|ПостроительDOM)'

function Get-AzModuleKey([string]$rel) {
    $p = $rel -split '/'
    $i = [Array]::IndexOf($p, 'CommonModules'); if ($i -ge 0 -and $i + 1 -lt $p.Count) { return 'common:' + $p[$i + 1].ToLower() }
    foreach ($k in $AzManagers.Keys) {
        $i = [Array]::IndexOf($p, $k)
        if ($i -ge 0 -and $i + 1 -lt $p.Count -and $p[-1] -eq 'ManagerModule.bsl') { return 'manager:' + ($AzManagers[$k] + '.' + $p[$i + 1]).ToLower() }
    }
    return 'file:' + $rel.ToLower()
}

# Код без литералов (в том числе многострочных «|») и комментариев - одним проходом регулярного выражения.
function Get-AzCleanText([string]$text) {
    [regex]::Replace($text, '"(?:""|[^"\r\n]|\r?\n[ \t]*\|)*"|//[^\r\n]*', { param($m) if ($m.Value[0] -eq '"') { '""' } else { '' } })
}

# Прямое обращение к базе или внешнему сервису в одном операторе (литералы уже ""). $notDbVars - переменные метода,
# созданные как запись в файл или поток. Возвращает вид или пусто.
function Get-AzDirectKind([string]$code, [string[]]$notDbVars) {
    $m = [regex]::Match($code, "(?<![\wА-Яа-яЁё.])($AzW+)\.(Выполнить|ВыполнитьПакет\w*)\s*\(")
    if ($m.Success -and $notDbVars -notcontains $m.Groups[1].Value.ToLower()) { return 'запрос' }
    if ($code -match "\.НайтиПо(Коду|Наименованию|Реквизиту|Номеру)\s*\(") { return 'поиск по реквизиту' }
    if ($code -match "\.ПолучитьОбъект\s*\(") { return 'чтение объекта' }
    if ($code -match "(?<![\wА-Яа-яЁё.])$AzMgrRx\.$AzW+\.(Выбрать|СрезПоследних|СрезПервых|Получить|Остатки|Обороты|ОстаткиИОбороты)\s*\(") { return 'чтение объекта' }
    $m = [regex]::Match($code, "(?<![\wА-Яа-яЁё.])($AzW+)\.Записать\s*\(")
    if ($m.Success -and $notDbVars -notcontains $m.Groups[1].Value.ToLower()) { return 'запись' }
    if ($code -match "Новый\s+(HTTPСоединение|WSПрокси|FTPСоединение|ИнтернетПочта|COMОбъект)(?![\wА-Яа-яЁё])|(?<![\wА-Яа-яЁё])ВызватьИнструмент\s*\(|\.ВызватьHTTPМетод\s*\(|\.ОтправитьДляОбработки\s*\(") { return 'внешний вызов' }
    return ''
}

function Get-AzNotDbVars([string]$body) {
    @([regex]::Matches($body, "($AzW+)\s*=\s*$AzNotDbRx") | ForEach-Object { $_.Groups[1].Value.ToLower() })
}

# Вызовы в операторе: (ключ модуля, имя метода в нижнем регистре). Методы объектов и форм по переменной не разрешаются.
function Get-AzCalls([string]$code, [string]$modKey, $commonNames) {
    $res = New-Object Collections.ArrayList
    foreach ($m in [regex]::Matches($code, "(?<![\wА-Яа-яЁё.])$AzMgrRx\.($AzW+)\.($AzW+)\s*\(")) {
        $mgr = ($m.Value -split '\.')[0]; [void]$res.Add(@(('manager:' + ($mgr + '.' + $m.Groups[1].Value).ToLower()), $m.Groups[2].Value.ToLower())) }
    foreach ($m in [regex]::Matches($code, "(?<![\wА-Яа-яЁё.])($AzW+)\.($AzW+)\s*\(")) {
        $q = $m.Groups[1].Value.ToLower(); if ($commonNames.Contains($q)) { [void]$res.Add(@(('common:' + $q), $m.Groups[2].Value.ToLower())) } }
    foreach ($m in [regex]::Matches($code, "(?<![\wА-Яа-яЁё.])($AzW+)\s*\(")) {
        $n = $m.Groups[1].Value.ToLower()
        if ($n -notmatch '^(если|иначеесли|пока|для|возврат|новый|и|или|не|тогда|цикл)$') { [void]$res.Add(@($modKey, $n)) } }
    return , $res
}

# Индекс методов рабочего кода (без тестов и YAXUNIT): прямые обращения и вызовы. Модули ...ПовтИсп (кэш на сеанс)
# обращением не считаются. №195: с $startFiles разбираются только модули задетых файлов и модули, до которых от них
# не больше 3 переходов по вызовам (вызов в цикле -> метод уровня 2 -> уровня 1 -> прямое обращение): для этих поисков
# результат тот же, что у индекса всего src, а весь src (замер: 702 с на втором компьютере) не читается.
function Add-AzModule([string]$wt, [string[]]$files, [string]$key, $common, $idx) {
    $called = New-Object 'Collections.Generic.HashSet[string]'
    foreach ($f in $files) {
        $full = Join-Path $wt $f; if (-not (Test-Path -LiteralPath $full)) { continue }
        # №200: пометка исключения д10 у цикла переживает очистку комментариев - меткой «АзРазрешено»
        $clean = Get-AzCleanText ([regex]::Replace([IO.File]::ReadAllText($full), $AzOkRx + '[^\r\n]*', ' АзРазрешено '))
        foreach ($mm in [regex]::Matches($clean, "(?ms)^[ \t]*(?:Асинх[ \t]+)?(?:Процедура|Функция)[ \t]+($AzW+)[ \t]*\((.*?)^[ \t]*Конец(?:Процедуры|Функции)")) {
            $name = $mm.Groups[1].Value.ToLower(); $body = $mm.Groups[2].Value
            $nd = Get-AzNotDbVars $body
            $direct = New-Object 'Collections.Generic.HashSet[string]'; $calls = New-Object Collections.ArrayList
            if ($key -notmatch 'повтисп') {
                foreach ($st in ($body -split ';')) { $dk = Get-AzDirectKind $st $nd; if ($dk) { [void]$direct.Add($dk) } }
            }
            foreach ($c in (Get-AzCalls $body $key $common)) { if (-not ($c[0] -eq $key -and $c[1] -eq $name)) { [void]$calls.Add($c); [void]$called.Add($c[0]) } }
            $lp = Get-AzLoopParts $body $key $common $nd
            $mk = "$key|$name"
            if ($idx.ContainsKey($mk)) { foreach ($d in $direct) { [void]$idx[$mk].Direct.Add($d) }; $idx[$mk].Calls.AddRange($calls); foreach ($d in $lp.Direct) { [void]$idx[$mk].LoopDirect.Add($d) }; $idx[$mk].LoopCalls.AddRange($lp.Calls) }
            else { $idx[$mk] = [pscustomobject]@{ Key = $key; Name = $mm.Groups[1].Value; Rel = $f; Direct = $direct; Calls = $calls; Level = -1; Via = $null
                LoopDirect = $lp.Direct; LoopCalls = $lp.Calls; LoopHit = '' } }
        }
    }
    return , $called
}

# №200: обращения внутри циклов метода (вне цикла с пометкой исключения): прямые виды и вызовы. Тело режется на операторы
# по «;», «Цикл» и «КонецЦикла»; заголовок цикла считается снаружи (выполняется один раз).
function Get-AzLoopParts([string]$body, [string]$key, $common, [string[]]$nd) {
    $dir = New-Object 'Collections.Generic.HashSet[string]'; $calls = New-Object Collections.ArrayList
    $depth = 0; $okDepth = -1; $last = 0
    foreach ($m in [regex]::Matches($body, "(?<![\wА-Яа-яЁё])(КонецЦикла|Цикл)(?![\wА-Яа-яЁё])|;")) {
        $chunk = $body.Substring($last, $m.Index - $last); $last = $m.Index + $m.Length
        if ($m.Value -eq 'Цикл') {
            $eol = $body.IndexOf("`n", $last); $tail = if ($eol -ge 0) { $body.Substring($last, $eol - $last) } else { $body.Substring($last) }
            if ($okDepth -lt 0 -and ($chunk + $tail) -match 'АзРазрешено') { $okDepth = $depth }
        }
        if ($depth -gt 0 -and $okDepth -lt 0 -and $key -notmatch 'повтисп') {
            $dk = Get-AzDirectKind $chunk $nd; if ($dk) { [void]$dir.Add($dk) }
            foreach ($c in (Get-AzCalls $chunk $key $common)) { [void]$calls.Add($c) }
        }
        if ($m.Value -eq 'Цикл') { $depth++ }
        elseif ($m.Value -eq 'КонецЦикла') { if ($depth -gt 0) { $depth-- }; if ($okDepth -ge 0 -and $depth -le $okDepth) { $okDepth = -1 } }
    }
    return [pscustomobject]@{ Direct = $dir; Calls = $calls }
}

function New-AzIndex([string]$wt, [object]$startFiles = $null) {
    $files = @(& git -c core.quotepath=off -C $wt ls-files -- 'src/*.bsl' 2>$null | Where-Object { $_ -notlike 'src/extensions/Buh42_CRM_Tests/*' -and $_ -notlike 'src/extensions/YAXUNIT/*' })
    $idx = @{}; $common = New-Object 'Collections.Generic.HashSet[string]'; $byKey = @{}
    foreach ($f in $files) {
        $k = Get-AzModuleKey $f; if ($k -like 'common:*') { [void]$common.Add($k.Substring(7)) }
        if (-not $byKey.ContainsKey($k)) { $byKey[$k] = New-Object Collections.ArrayList }; [void]$byKey[$k].Add($f)
    }
    $done = New-Object 'Collections.Generic.HashSet[string]'
    if ($null -eq $startFiles) { $wave = @($byKey.Keys); $hops = 0 }
    else { $wave = @(@($startFiles) | ForEach-Object { Get-AzModuleKey $_ } | Sort-Object -Unique); $hops = 4 }   # №200: 4 - цикл в вызываемом на 2 уровня
    for ($h = 0; $h -le $hops -and $wave.Count; $h++) {
        $next = New-Object 'Collections.Generic.HashSet[string]'
        foreach ($k in $wave) {
            if (-not $done.Add($k) -or -not $byKey.ContainsKey($k)) { continue }
            foreach ($c in (Add-AzModule $wt @($byKey[$k]) $k $common $idx)) { if (-not $done.Contains($c)) { [void]$next.Add($c) } }
        }
        $wave = @($next)
    }
    foreach ($v in $idx.Values) { if ($v.Direct.Count) { $v.Level = 0 } }
    foreach ($d in 1..2) {
        foreach ($v in $idx.Values) {
            if ($v.Level -ge 0 -or $v.Key -match 'повтисп') { continue }
            foreach ($c in $v.Calls) { $t = $idx["$($c[0])|$($c[1])"]; if ($t -and $t.Level -eq $d - 1) { $v.Level = $d; $v.Via = $t; break } }
        }
    }
    # №200: метод с циклом, в котором обращение к базе или сервису (прямо или через функцию уровня 0-2)
    foreach ($v in $idx.Values) {
        if ($v.LoopDirect.Count) { $v.LoopHit = (@($v.LoopDirect) -join ', '); continue }
        foreach ($c in $v.LoopCalls) { $t = $idx["$($c[0])|$($c[1])"]; if ($t -and $t.Level -ge 0) { $v.LoopHit = 'через ' + (Get-AzChain $t); break } }
    }
    return [pscustomobject]@{ Methods = $idx; Common = $common; Modules = $done.Count }
}

function Get-AzChain($m) {
    $parts = @(); $cur = $m
    while ($cur) { $parts += ($cur.Key -replace '^(common|manager|file):', '') + '.' + $cur.Name + $(if ($cur.Direct.Count) { ' [' + (@($cur.Direct) -join ', ') + ']' } else { '' }); $cur = $cur.Via }
    $parts -join ' -> '
}

# Обращения в цикле в задетых строках: прямые - блокируют, через вызванную функцию - предупреждение (ревьюер считает
# ошибкой). Исключение - комментарий «// обращение в цикле: <опрос клиентских баз | листание страниц>, предел N» на
# строке заголовка цикла или строкой выше.
function Find-AzLoopAccess([string]$wt, $addedByFile, $index) {
    $direct = New-Object Collections.ArrayList; $indirect = New-Object Collections.ArrayList
    $okRx = $AzOkRx
    foreach ($f in @($addedByFile.Keys)) {
        if ($f -like 'src/extensions/Buh42_CRM_Tests/*' -or $f -like 'src/extensions/YAXUNIT/*') { continue }
        $full = Join-Path $wt $f; if (-not (Test-Path -LiteralPath $full)) { continue }
        $raw = [IO.File]::ReadAllLines($full); $key = Get-AzModuleKey $f
        $nd = Get-AzNotDbVars (Get-AzCleanText ([IO.File]::ReadAllText($full)))
        $stack = New-Object Collections.ArrayList   # заголовки открытых циклов: (строка начала, строка конца, есть пометка)
        foreach ($st in (Get-BslStatements $raw)) {
            $c = $st.Code
            if ($c -match '^\s*(Асинх\s+)?(Процедура|Функция)\s') { $stack.Clear(); continue }
            if ($c -match '(?<![\wА-Яа-яЁё])Цикл\s*$') {
                $ok = $false; for ($k = [Math]::Max(0, $st.Start - 1); $k -le $st.End; $k++) { if ($raw[$k] -match $okRx) { $ok = $true } }
                if ($stack.Count -and $stack[$stack.Count - 1][2]) { $ok = $true }
                [void]$stack.Add(@($st.Start, $st.End, $ok)); continue
            }
            if ($c -match '^\s*КонецЦикла') { if ($stack.Count) { $stack.RemoveAt($stack.Count - 1) }; continue }
            if (-not $stack.Count -or $stack[$stack.Count - 1][2]) { continue }
            $hit = $false; for ($k = $st.Start; $k -le $st.End; $k++) { if ($addedByFile[$f].Contains($k)) { $hit = $true; break } }
            if (-not $hit) { continue }
            $dk = Get-AzDirectKind $c $nd
            if ($dk) { [void]$direct.Add("  - ${f}:$($st.Start + 1) $dk в цикле (цикл со строки $($stack[$stack.Count - 1][0] + 1))"); continue }
            foreach ($call in (Get-AzCalls $c $key $index.Common)) {
                $t = $index.Methods["$($call[0])|$($call[1])"]
                if ($t -and $t.Level -ge 0) { [void]$indirect.Add("  - ${f}:$($st.Start + 1) вызов в цикле функции, которая обращается к базе или сервису: $(Get-AzChain $t)"); break }
            }
        }
    }
    return [pscustomobject]@{ Direct = $direct; Indirect = $indirect }
}

# №200 (!223, !233, !246): задетый метод рабочего кода сам или через вызов на 1-2 уровня доходит до цикла с обращением к базе
# или сервису, хотя строки цикла не задеты, - предупреждение: правка сделала цикл частью нового пути. Свой цикл метода
# с задетыми строками уже разобран Find-AzLoopAccess - не повторяется.
function Find-AzReachLoops([string]$wt, $addedByFile, $index, $already) {
    $res = New-Object Collections.ArrayList
    foreach ($f in @($addedByFile.Keys | Sort-Object)) {
        if ($f -like 'src/extensions/Buh42_CRM_Tests/*' -or $f -like 'src/extensions/YAXUNIT/*') { continue }
        $full = Join-Path $wt $f; if (-not (Test-Path -LiteralPath $full)) { continue }
        $raw = [IO.File]::ReadAllLines($full); $key = Get-AzModuleKey $f
        for ($i = 0; $i -lt $raw.Count; $i++) {
            if ($raw[$i] -notmatch '^\s*(Асинх\s+)?(Процедура|Функция)\s+([\wА-Яа-яЁё]+)\s*\(') { continue }
            $name = $Matches[3]; $s0 = $i; $e0 = $i; while ($e0 + 1 -lt $raw.Count -and $raw[$e0] -notmatch '^\s*Конец(Процедуры|Функции)') { $e0++ }
            $i = $e0
            $touched = $false; for ($k = $s0; $k -le $e0; $k++) { if ($addedByFile[$f].Contains($k)) { $touched = $true; break } }
            $me = $index.Methods["$key|$($name.ToLower())"]; if (-not $touched -or -not $me) { continue }
            $own = @(@($already) | Where-Object { $_ -match "^  - $([regex]::Escape($f)):(\d+) " -and [int]$Matches[1] -ge $s0 + 1 -and [int]$Matches[1] -le $e0 + 1 }).Count
            if ($me.LoopHit -and -not $own) { [void]$res.Add("  - ${f}:$($s0 + 1) $name - цикл в самом методе (строки цикла не задеты): $($me.LoopHit)"); continue }
            $seen = New-Object 'Collections.Generic.HashSet[string]'; [void]$seen.Add("$key|$($name.ToLower())")
            $wave = @(@($me.Calls) | ForEach-Object { , @($_[0], $_[1], (($_[0] -replace '^(common|manager|file):', '') + '.' + $_[1])) })
            $found = $null
            for ($d = 1; $d -le 2 -and -not $found -and $wave.Count; $d++) {
                $next = @()
                foreach ($c in $wave) {
                    $ck = "$($c[0])|$($c[1])"; if (-not $seen.Add($ck)) { continue }
                    $t = $index.Methods[$ck]; if (-not $t) { continue }
                    if ($t.LoopHit) { $found = "$($c[2]) [цикл: $($t.LoopHit)]"; break }
                    foreach ($cc in $t.Calls) { $next += , @($cc[0], $cc[1], ($c[2] + ' -> ' + ($cc[0] -replace '^(common|manager|file):', '') + '.' + $cc[1])) }
                }
                $wave = $next
            }
            if ($found) { [void]$res.Add("  - ${f}:$($s0 + 1) $name вызывает метод с циклом, в котором обращение к базе или сервису: $found") }
        }
    }
    return , $res
}

# Опись изменённых методов (Р2): признаки каждого нового и изменённого метода; механическое нарушение - новый
# неэкспортный метод без вызова в своём модуле (не обработчик: нет аннотации &…, имени нет в XML и в строках модуля).
function Get-AzInventory([string]$wt, $addedByFile) {
    $rows = New-Object Collections.ArrayList; $unused = New-Object Collections.ArrayList; $ask = New-Object Collections.ArrayList
    foreach ($f in @($addedByFile.Keys | Sort-Object)) {
        if ($f -like 'src/extensions/YAXUNIT/*') { continue }
        $full = Join-Path $wt $f; if (-not (Test-Path -LiteralPath $full)) { continue }
        $raw = [IO.File]::ReadAllLines($full); $text = [IO.File]::ReadAllText($full); $clean = Get-AzCleanText $text
        $kind = if ($f -like '*/Forms/*') { 'форма' } elseif ($f -like '*/CommonModules/*') { 'общий модуль' } elseif ($f -like '*ManagerModule.bsl') { 'менеджер' } elseif ($f -like '*ObjectModule.bsl' -or $f -like '*RecordSetModule.bsl') { 'объект' } else { 'другой' }
        $isTest = $f -like 'src/extensions/Buh42_CRM_Tests/*'
        $hdr = -1
        for ($i = 0; $i -lt $raw.Count; $i++) {
            if ($raw[$i] -notmatch '^\s*(Асинх\s+)?(Процедура|Функция)\s+([\wА-Яа-яЁё]+)\s*\(') { continue }
            $name = $Matches[3]; $isFunc = $Matches[2] -eq 'Функция'; $s0 = $i
            $e0 = $i; while ($e0 + 1 -lt $raw.Count -and $raw[$e0] -notmatch '^\s*Конец(Процедуры|Функции)') { $e0++ }
            $touched = $false; for ($k = $s0; $k -le $e0; $k++) { if ($addedByFile[$f].Contains($k)) { $touched = $true; break } }
            if (-not $touched) { $i = $e0; continue }
            # №195: новый - добавлены все строки метода, кроме пустых и служебных (Конец..., Иначе, Возврат) - их diff часто
            # совмещает со старыми; изменённый заголовок старого метода - не новый
            $isNew = $true; $tl = New-Object Collections.ArrayList
            for ($k = $s0; $k -le $e0; $k++) {
                if ($addedByFile[$f].Contains($k)) { [void]$tl.Add($raw[$k]); continue }
                if ($raw[$k] -notmatch '^\s*(//.*)?$|^\s*(Конец\w*|Иначе|Возврат[^;]*)\s*;?\s*(//.*)?$') { $isNew = $false }
            }
            $tt = Get-AzCleanText ($tl -join "`n")   # задетые строки - вопросы описи только по ним (или по новому методу)
            $ann = @(); $k = $s0 - 1; while ($k -ge 0 -and $raw[$k] -match '^\s*&') { $ann += $raw[$k].Trim(); $k-- }
            $body = Get-AzCleanText (($raw[$s0..$e0]) -join "`n")
            $hdrText = ($raw[$s0..([Math]::Min($e0, $s0 + 5))] -join ' ')
            $exp = $hdrText -match '\)\s*Экспорт'
            $sign = @()
            if ($exp) { $sign += 'экспорт' }
            $dir = @($ann | Where-Object { $_ -match '^&На' }); if ($dir.Count) { $sign += ($dir -join ' ') }
            if ($body -match 'Новый\s+Запрос|\.Выполнить(Пакет\w*)?\s*\(') { $sign += 'запрос' }
            if ($body -match '\.ПолучитьОбъект\s*\(|\.НайтиПо\w+\s*\(') { $sign += 'чтение объекта' }
            if ($body -match '\.Записать\s*\(') { $sign += 'запись' }
            if ($body -match 'НачатьТранзакцию\s*\(') { $sign += 'транзакция' }
            if ($body -match 'УстановитьПривилегированныйРежим\s*\(\s*Истина') { $sign += 'привилегированный режим' }
            if ($body -match 'ВызватьИнструмент\s*\(|Новый\s+(HTTPСоединение|WSПрокси|FTPСоединение|ИнтернетПочта|COMОбъект)|\.ВызватьHTTPМетод\s*\(') { $sign += 'внешний вызов' }
            if ($body -match '(?<![\wА-Яа-яЁё])Цикл(?![\wА-Яа-яЁё])') { $sign += 'цикл' }
            if ($body -match 'ПравоДоступа\s*\(|ВыполнитьПроверкуПравДоступа\s*\(|РольДоступна\s*\(|ПроверитьПрав') { $sign += 'проверка прав' }
            if ($body -match 'ЗаписьЖурналаРегистрации\s*\(') { $sign += 'журнал' }
            $callsIn = @([regex]::Matches(($clean -replace "(?m)^[ \t]*(Асинх[ \t]+)?(Процедура|Функция)[ \t]+$([regex]::Escape($name))[ \t]*\(", ''), "(?<![\wА-Яа-яЁё])$([regex]::Escape($name))\s*\(")).Count
            $prm = [regex]::Match(($raw[$s0..([Math]::Min($e0, $s0 + 5))] -join ' '), '\(([^)]*)\)').Groups[1].Value
            $prm = ((@($prm -split ',') | ForEach-Object { ($_ -replace '=.*$', '' -replace '^\s*Знач\s+', '').Trim() } | Where-Object { $_ }) -join ', ')
            [void]$rows.Add([pscustomobject]@{ File = $f; Line = $s0 + 1; Name = $name; New = $isNew; Kind = $kind; Signs = ($sign -join ', '); CallsInModule = $callsIn; Params = $prm; HdrTouched = $addedByFile[$f].Contains($s0) })
            # Опасные сочетания - строка, на которую ревьюер отвечает (Р2 с усилением): доступ с сервера к данным без проверки
            # прав (!214, !198, !162) и запись в журнал (источник текста: маска до обрезки, !223).
            if (-not $isTest) {
                $srv = ($kind -eq 'форма' -and @($ann | Where-Object { $_ -match '^&НаСервере' }).Count) -or ($exp -and $kind -ne 'форма')
                $accTouched = $isNew -or $tt -match 'Новый\s+Запрос|\.Выполнить(Пакет\w*)?\s*\(|\.ПолучитьОбъект\s*\(|\.НайтиПо\w+\s*\(|\.Записать\s*\(|УстановитьПривилегированныйРежим|\)\s*Экспорт|Запрос\w*\.Текст\s*=|\.УстановитьПараметр\s*\(|\.Выбрать\s*\(' -or ($tl -join "`n") -match '(?m)^\s*\|'   # задета строка текста запроса
                if ($srv -and $accTouched -and ($sign -contains 'запись' -or $sign -contains 'запрос' -or $sign -contains 'привилегированный режим' -or $sign -contains 'чтение объекта') -and $sign -notcontains 'проверка прав') {
                    [void]$ask.Add("  - ${f}:$($s0 + 1) $name - доступ к данным с сервера без проверки прав в методе: где проверяется право (вызывающий, роль, ПравоДоступа)? (опись, №186)") }
                # №200: маска номеров в методе есть (ТекстБезНомеров и др.) - вопрос не задаётся: порядок маски и обрезки проверяет д7
                if ($sign -contains 'журнал' -and $body -notmatch '(ТекстБезНомеров|ТекстОшибкиДляЖурнала|ТекстБезДлинныхЧисел|НачалоТекстаБезДлинныхЧисел)\s*\(' -and ($isNew -or $tt -match 'ЗаписьЖурналаРегистрации|Лев\s*\(|Сред\s*\(|ПредставлениеОшибки|ОписаниеОшибки')) { [void]$ask.Add("  - ${f}:$($s0 + 1) $name - запись в журнал: источник текста и маска номеров до обрезки (опись, №186)") }
            }
            if ($isNew -and -not $exp -and -not $isTest -and $callsIn -eq 0 -and -not @($ann | Where-Object { $_ -notmatch '^&На' }).Count -and
                $text -notmatch ('"' + [regex]::Escape($name) + '"')) {
                $inXml = @(& git -c core.quotepath=off -C $wt grep --untracked -l -F -w -e $name -- 'src/*.xml' 2>$null).Count
                if (-not $inXml) { [void]$unused.Add("  - ${f}:$($s0 + 1) новый неэкспортный метод $name без вызова в модуле (не обработчик: нет в XML и в строках модуля)") }
            }
            $i = $e0
        }
    }
    return [pscustomobject]@{ Rows = $rows; Unused = $unused; Ask = $ask }
}

# №201 (экзамен 26.12: 6 из 8 пропусков - «чего нет в коде или тестах»: клетка сочетаний, граница и тип поля входа). Строки,
# на которые отвечает отдельный проверяющий клеток (grill-architecture, запуск «клетки»): условие из 2 и более признаков -
# клетки «каждый признак ложен при остальных истинных» и «все истинны».
# №206 (проба E02, E15, E17 на верном коммите): «клетки входа» по параметру целиком не находили границу и тип поля - вместо
# них поля, которые метод читает у параметра-структуры и у элементов параметра-коллекции (Парам.Поле, Свойство("Поле"),
# Парам["Поле"]): клетки «поля нет» и «поле другого типа». Сравнение длины, начала, конца или шаблона строки в задетом
# условии - вопрос о значении, которое проходит условие, но не из задуманного набора. Только условия рабочего кода в задетых
# строках (Get-AzConditions); многострочное условие - одна строка.
# №207 (проверка на E15: из четырёх полей названо одно - остальные читались в функции того же модуля, куда передан параметр):
# поля переменной $v в тексте (Пер.Поле, Пер.Свойство("Поле"), Пер["Поле"]), элементов «Для Каждого Эл Из Пер» и, если
# переменная передана аргументом в метод того же модуля, - поля его параметра в его теле (до $depth уровней).
function Add-AzVarFields([string]$text, [string]$v, [string]$pre, [string[]]$ls, [int]$depth, $fl) {
    $ve = [regex]::Escape($v)
    foreach ($m in [regex]::Matches($text, "(?<![\wА-Яа-яЁё.])$ve\.([\wА-Яа-яЁё]+)(?![\wА-Яа-яЁё]|\s*\()")) { $x = "$pre.$($m.Groups[1].Value)"; if (-not $fl.Contains($x)) { [void]$fl.Add($x) } }
    foreach ($m in [regex]::Matches($text, "(?<![\wА-Яа-яЁё.])$ve\.Свойство\s*\(\s*`"([^`"]+)`"")) { $x = "$pre.$($m.Groups[1].Value)"; if (-not $fl.Contains($x)) { [void]$fl.Add($x) } }
    foreach ($m in [regex]::Matches($text, "(?<![\wА-Яа-яЁё.])$ve\s*\[\s*`"([^`"]+)`"\s*\]")) { $x = "$pre.$($m.Groups[1].Value)"; if (-not $fl.Contains($x)) { [void]$fl.Add($x) } }
    foreach ($m in [regex]::Matches($text, "(?i)Для\s+Каждого\s+([\wА-Яа-яЁё]+)\s+Из\s+$ve\s+Цикл")) { Add-AzVarFields $text $m.Groups[1].Value "$pre[]" $ls $depth $fl }
    if ($depth -le 0) { return }
    foreach ($m in [regex]::Matches($text, '(?<![\wА-Яа-яЁё.])([\wА-Яа-яЁё]+)\s*\(([^()]*)\)')) {
        $cargs = @($m.Groups[2].Value -split ',' | ForEach-Object { $_.Trim() }); $ai = [Array]::IndexOf($cargs, $v); if ($ai -lt 0) { continue }
        $cn = [regex]::Escape($m.Groups[1].Value)
        for ($q = 0; $q -lt $ls.Count; $q++) {
            if ($ls[$q] -notmatch "^\s*(Процедура|Функция)\s+$cn\s*\(([^)]*)\)") { continue }
            $cp = @($Matches[2] -split ',' | ForEach-Object { ($_ -replace '^\s*Знач\s+', '' -replace '=.*$', '').Trim() })
            if ($ai -ge $cp.Count -or -not $cp[$ai]) { break }
            $q1 = $q; while ($q1 + 1 -lt $ls.Count -and $ls[$q1] -notmatch '^\s*Конец(Процедуры|Функции)') { $q1++ }
            $ct = (@($ls[$q..$q1] | ForEach-Object { $c = $_.IndexOf('//'); if ($c -ge 0) { $_.Substring(0, $c) } else { $_ } })) -join "`n"
            Add-AzVarFields $ct $cp[$ai] $pre $ls ($depth - 1) $fl; break
        }
    }
}

function Get-AzCellAsks($conds, $rows, [string]$wt = '', $addedByFile = $null) {
    $ask = New-Object Collections.ArrayList
    foreach ($c in @($conds | Where-Object { $_.Signs -ge 2 })) {
        # клетки по связке: у И каждый признак решает, когда остальные истинны; у ИЛИ - когда остальные ложны
        $how = switch ($c.Op) { 'И' { 'каждый признак ложен при остальных истинных, все истинны' } 'ИЛИ' { 'каждый признак истинен при остальных ложных, все ложны' }
            default { 'по скобкам: внутри И - признак ложен при остальных истинных, внутри ИЛИ - истинен при остальных ложных; плюс исход Истина и исход Ложь' } }
        [void]$ask.Add("  - $($c.File):$($c.Start) клетки условия из $($c.Signs) признаков: $($c.Signs + 1) клеток ($how) - по строке на клетку: тест или находка (О10)") }
    foreach ($c in @($conds | Where-Object { [string]$_.Cond -match '(?<![\wА-Яа-яЁё])(СтрДлина|СтрНачинаетсяС|СтрЗаканчиваетсяС|Лев|Прав|Сред|СтрСравнить|ПодобноСтроке)\s*\(|СтрНайти\s*\([^)]*\)\s*(=|<>|>=|<=)\s*[1-9]' })) {
        [void]$ask.Add("  - $($c.File):$($c.Start) сравнение длины, начала, конца или шаблона строки: значение, которое проходит условие, но не из задуманного набора, - тест на него или находка (О10)") }
    if (-not $wt) { return , $ask }
    foreach ($r in @($rows | Where-Object { $_.Signs -match 'экспорт' -and $_.File -notlike 'src/extensions/Buh42_CRM_Tests/*' -and $_.Params })) {
        $full = Join-Path $wt $r.File; if (-not (Test-Path -LiteralPath $full)) { continue }
        $ls = [IO.File]::ReadAllLines($full); $b0 = [int]$r.Line - 1; $b1 = $b0
        while ($b1 + 1 -lt $ls.Count -and $ls[$b1] -notmatch '^\s*Конец(Процедуры|Функции)') { $b1++ }
        # новый метод или с изменённым заголовком - все поля; иначе только поля, прочитанные в добавленных строках (меньше строк)
        $whole = [bool]($r.New -or $r.HdrTouched)
        $code = @($ls[$b0..$b1] | ForEach-Object { $q = $_.IndexOf('//'); if ($q -ge 0) { $_.Substring(0, $q) } else { $_ } })
        $body = $code -join "`n"
        $addTxt = if ($whole) { $body } elseif ($addedByFile -and $addedByFile.ContainsKey($r.File)) {
            (@(for ($k = $b0; $k -le $b1; $k++) { if ($addedByFile[$r.File].Contains($k)) { $code[$k - $b0] } })) -join "`n" } else { '' }
        if (-not $addTxt.Trim()) { continue }
        $names = @(@($r.Params -split ',') | ForEach-Object { ($_ -replace '^\s*Знач\s+', '' -replace '=.*$', '').Trim() } | Where-Object { $_ })
        # элементы коллекции: «Для Каждого Эл Из Парам Цикл» - поля Эл считаются полями элементов Парам
        $alias = @{}
        foreach ($m in [regex]::Matches($body, '(?i)Для\s+Каждого\s+([\wА-Яа-яЁё]+)\s+Из\s+([\wА-Яа-яЁё]+)\s+Цикл')) { if ($names -contains $m.Groups[2].Value) { $alias[$m.Groups[1].Value] = $m.Groups[2].Value + '[]' } }
        $fl = New-Object Collections.ArrayList
        foreach ($v in @($names) + @($alias.Keys)) {
            $pre = if ($alias.ContainsKey($v)) { $alias[$v] } else { $v }; $ve = [regex]::Escape($v)
            foreach ($m in [regex]::Matches($addTxt, "(?<![\wА-Яа-яЁё.])$ve\.([\wА-Яа-яЁё]+)(?![\wА-Яа-яЁё]|\s*\()")) { $x = "$pre.$($m.Groups[1].Value)"; if (-not $fl.Contains($x)) { [void]$fl.Add($x) } }
            foreach ($m in [regex]::Matches($addTxt, "(?<![\wА-Яа-яЁё.])$ve\.Свойство\s*\(\s*`"([^`"]+)`"")) { $x = "$pre.$($m.Groups[1].Value)"; if (-not $fl.Contains($x)) { [void]$fl.Add($x) } }
            foreach ($m in [regex]::Matches($addTxt, "(?<![\wА-Яа-яЁё.])$ve\s*\[\s*`"([^`"]+)`"\s*\]")) { $x = "$pre.$($m.Groups[1].Value)"; if (-not $fl.Contains($x)) { [void]$fl.Add($x) } }
        }
        # №207: параметр передан в метод того же модуля - поля из его тела (2 уровня)
        foreach ($v in $names) {
            $cf = New-Object Collections.ArrayList; $own = New-Object Collections.ArrayList
            Add-AzVarFields $addTxt $v $v $ls 2 $cf; Add-AzVarFields $addTxt $v $v $ls 0 $own
            foreach ($x in $cf) { if (-not $own.Contains($x) -and -not $fl.Contains($x)) { [void]$fl.Add($x) } } }
        if ($fl.Count) { [void]$ask.Add("  - $($r.File):$($r.Line) поля входа $($r.Name): $($fl -join ', ') - по каждому полю клетки «поля нет» и «поле другого типа»: тест или находка (О4)") }
    }
    return , $ask
}

# №201, №206: строки О22 для проверяющего клеток. Проба 26.12 на верном коммите E17: перехваты тестового расширения ревьюер
# находит сам - строка остаётся только у перехвата, который повышает права (УстановитьПривилегированныйРежим(Истина)).
# Режим загрузки обмена: строки на методы тестов указывали не туда - вместо них обработчик записи РАБОЧЕГО кода, который
# выходит по ОбменДанными.Загрузка раньше добавленной строки: согласовано ли в постановке, что при загрузке она не идёт.
function Get-AzInterceptAsks([string]$wt, $addedByFile) {
    $ask = New-Object Collections.ArrayList
    foreach ($f in @($addedByFile.Keys | Sort-Object)) {
        if ($f -like 'src/extensions/YAXUNIT/*') { continue }
        $full = Join-Path $wt $f; if (-not (Test-Path -LiteralPath $full)) { continue }
        $raw = [IO.File]::ReadAllLines($full); $isT = $f -like 'src/extensions/Buh42_CRM_Tests/*'
        for ($i = 0; $i -lt $raw.Count; $i++) {
            if ($isT) {
                if ($raw[$i] -notmatch '^\s*&(Перед|После|Вместо|ИзменениеИКонтроль)\s*\(\s*"([^"]+)"\s*\)') { continue }
                $ann = $Matches[1]; $tgt = $Matches[2]
                $h = $i + 1; while ($h -lt $raw.Count -and $raw[$h] -match '^\s*&') { $h++ }
                $e = $h; while ($e + 1 -lt $raw.Count -and $raw[$e] -notmatch '^\s*Конец(Процедуры|Функции)') { $e++ }
                $tch = $false; for ($k = $i; $k -le $e; $k++) { if ($addedByFile[$f].Contains($k)) { $tch = $true; break } }
                if ($tch -and (($raw[$h..$e]) -join "`n") -match 'УстановитьПривилегированныйРежим\s*\(\s*Истина') {
                    [void]$ask.Add("  - ${f}:$($i + 1) перехват &$ann(`"$tgt`") повышает права: что тест из-за этого не видит (проверка прав рабочего кода), снимается ли режим при исключении? (О22)") }
                $i = $e; continue
            }
            # «Если Не … Загрузка» - не ранний выход, не берётся; только модули объекта и набора записей (помощник с похожим именем в общем модуле - не обработчик)
            if ($f -notmatch '(ObjectModule|RecordSetModule)\.bsl$' -or $raw[$i] -notmatch '^\s*Процедура\s+([\wА-Яа-яЁё]*(ПередЗаписью|ПриЗаписи|ПередУдалением)[\wА-Яа-яЁё]*)\s*\(') { continue }
            $hn = $Matches[1]; $e = $i; while ($e + 1 -lt $raw.Count -and $raw[$e] -notmatch '^\s*КонецПроцедуры') { $e++ }
            $ld = -1; for ($k = $i; $k -le $e; $k++) { if ($raw[$k] -match '^\s*Если\s+(ЭтотОбъект\.)?ОбменДанными\.Загрузка(\s*=\s*Истина)?\s+Тогда') { $ld = $k; break } }
            if ($ld -ge 0) {
                $nw = -1; for ($k = $ld + 1; $k -le $e; $k++) { if ($addedByFile[$f].Contains($k) -and $raw[$k] -notmatch '^\s*($|//)') { $nw = $k; break } }
                if ($nw -ge 0) { [void]$ask.Add("  - ${f}:$($ld + 1) обработчик $hn выходит по ОбменДанными.Загрузка раньше новой строки $($nw + 1): при загрузке обмена она не выполнится - согласовано ли это в постановке? (О22)") } }
            $i = $e
        }
    }
    return , $ask
}

# Признаки сложных условий (А3): у нового или изменённого условия «Если/ИначеЕсли/Пока … Тогда/Цикл» и «?(…)» из k
# признаков (k-1 связок И/ИЛИ) в таблице порчи нужно k строк порчи на строках этого условия.
function Get-AzConditions([string]$wt, $addedByFile) {
    $res = New-Object Collections.ArrayList
    foreach ($f in @($addedByFile.Keys)) {
        if ($f -like 'src/extensions/Buh42_CRM_Tests/*' -or $f -like 'src/extensions/YAXUNIT/*') { continue }
        $full = Join-Path $wt $f; if (-not (Test-Path -LiteralPath $full)) { continue }
        foreach ($st in (Get-BslStatements ([IO.File]::ReadAllLines($full)))) {
            $hit = $false; for ($k = $st.Start; $k -le $st.End; $k++) { if ($addedByFile[$f].Contains($k)) { $hit = $true; break } }
            if (-not $hit) { continue }
            $cond = ''
            if ($st.Code -match '^\s*(Если|ИначеЕсли|Пока)\s+(.*)\s+(Тогда|Цикл)\s*$') { $cond = $Matches[2] }
            elseif ($st.Code -match '\?\s*\(') { $cond = $st.Code }
            if (-not $cond) { continue }
            $n = [regex]::Matches($cond, '(?<![\wА-Яа-яЁё])(И|ИЛИ|AND|OR)(?![\wА-Яа-яЁё])', 'IgnoreCase').Count
            # №200: порча нужна каждому задетому условию (простому - одна строка), кроме «Пока Истина» и подобных
            $ops = @([regex]::Matches($cond, '(?<![\wА-Яа-яЁё])(И|ИЛИ|AND|OR)(?![\wА-Яа-яЁё])', 'IgnoreCase') | ForEach-Object { if ($_.Value -match '^(ИЛИ|OR)$') { 'ИЛИ' } else { 'И' } } | Sort-Object -Unique)
            $op = if ($ops.Count -gt 1) { 'смешанное' } elseif ($ops.Count) { $ops[0] } else { '' }
            if ($cond.Trim() -notmatch '^(Истина|Ложь|True|False)$') { [void]$res.Add([pscustomobject]@{ File = $f; Start = $st.Start + 1; End = $st.End + 1; Signs = $n + 1; Op = $op; Cond = $cond }) }
        }
    }
    return , $res
}

# Сколько строк таблицы порчи приходится на строки условия.
function Test-AzConditionRows($conds, [string[]]$tableRows) {
    $bad = New-Object Collections.ArrayList
    foreach ($c in $conds) {
        # разные порчи: столбец «что заменено» не повторяется (три порчи одного признака - одна)
        $cnt = @($tableRows | Where-Object { $_ -match '^\s*\|\s*([^|\s]+\.bsl):(\d+)\s*\|' -and $Matches[1] -eq $c.File -and [int]$Matches[2] -ge $c.Start -and [int]$Matches[2] -le $c.End } |
            ForEach-Object { (@(($_.Trim().Trim('|')) -split '\|'))[1].Trim().ToLower() } | Sort-Object -Unique).Count
        if ($cnt -lt $c.Signs) { [void]$bad.Add("  - $($c.File):$($c.Start) условие из $($c.Signs) признаков: строк порчи $cnt, нужно по одной на каждый признак") }
    }
    return , $bad
}

# Закрытие находок ревью (Р4): отчёты кругов одного этапа по порядку. Находка - строка «Н<число>» в начале пункта
# («Н3 (ошибка) …», «- Н3: …»). В следующем круге по каждой находке прошлого: «Н3 закрыта: файл:строка, тест <Имя>»
# (тест есть в коде тестов) или «Н3 не закрыта: …» (тогда закрывается позже) или «Н3 решение пользователя: <журнал, №>».
# Последний круг - чистый, открытых находок нет.
function Test-AzReviewRounds([string[]]$files, [string]$wt, [object]$testText = $null, [string]$journal = '') {
    $bad = New-Object Collections.ArrayList; $open = [ordered]@{}
    $closeRx = '(?<![\wА-Яа-яЁё])Н(\d+)\s+(закрыта|не закрыта|решение пользователя)\s*:\s*(.*)$'
    for ($r = 0; $r -lt $files.Count; $r++) {
        if (-not (Test-Path -LiteralPath $files[$r])) { [void]$bad.Add("  - нет отчёта круга $($r + 1): $($files[$r])"); continue }
        $lines = @(Get-Content -LiteralPath $files[$r] -Encoding UTF8)
        $closed = @{}
        foreach ($l in $lines) {
            $m = [regex]::Match($l, $closeRx); if (-not $m.Success) { continue }
            $id = $m.Groups[1].Value; $how = $m.Groups[2].Value; $rest = $m.Groups[3].Value
            if ($how -eq 'закрыта') {
                $tm = [regex]::Match($rest, 'тест\s+([\wА-Яа-яЁё.]+)')
                if ($rest -notmatch '[^\s,]+\.bsl:\d+' -or -not $tm.Success) { [void]$bad.Add("  - круг $($r + 1): Н$id закрыта без «файл:строка, тест <имя>»"); continue }
                $tn = ($tm.Groups[1].Value -split '\.')[-1]
                if ($null -ne $testText) { $found = $testText -match "(?<![\wА-Яа-яЁё])$([regex]::Escape($tn))(?![\wА-Яа-яЁё])" }   # тест добавлен или изменён этой правкой
                else { $found = @(& git -c core.quotepath=off -C $wt grep --untracked -l -w -F -e $tn -- 'src/extensions/Buh42_CRM_Tests/' 2>$null).Count -gt 0 }
                if (-not $found) { [void]$bad.Add("  - круг $($r + 1): Н$id закрыта тестом $tn, а среди тестов, добавленных или изменённых правкой, его нет"); continue }
                $closed[$id] = 1
            } elseif ($how -eq 'решение пользователя') {
                if ($rest -notmatch '№\s*(\d+)') { [void]$bad.Add("  - круг $($r + 1): Н$id - решение пользователя без номера строки журнала"); continue }
                $jn = $Matches[1]
                if (-not $journal -or -not (Test-Path -LiteralPath $journal)) { [void]$bad.Add("  - круг $($r + 1): Н$id - решение пользователя №$jn не сверено: нет журнала фичи (-FeatureJournal)"); continue }
                $jrow = @(Get-Content -LiteralPath $journal -Encoding UTF8 | Where-Object { $_ -match "^\|\s*$jn\s*\|" })
                if (-not $jrow.Count -or $jrow[0] -notmatch '\|\s*вы\b' -or $jrow[0] -notmatch '\|\s*действует') { [void]$bad.Add("  - круг $($r + 1): Н$id - строка №$jn журнала не решение пользователя «вы» со статусом «действует»"); continue }
                $closed[$id] = 1
            }
        }
        if ($r -gt 0) {
            foreach ($id in @($open.Keys)) {
                if ($closed.ContainsKey($id)) { $open.Remove($id) }
                elseif (-not @($lines | Where-Object { $_ -match "(?<![\wА-Яа-яЁё])Н$id\s+не закрыта" }).Count) { [void]$bad.Add("  - круг $($r + 1): нет ответа по Н$id из круга $($open[$id])") }
            }
        }
        foreach ($l in $lines) {
            if ($l -match $closeRx) { continue }
            # !237: «расширение объёма» только со словами, что подтверждённый объём без этого работает верно
            if ($l -match '(?i)расширение объ[её]ма' -and $l -match '(?<![\wА-Яа-яЁё])Н(\d+)' -and $l -notmatch '(?i)подтвержд[её]нный объ[её]м без этого работает верно') {
                [void]$bad.Add("  - круг $($r + 1): Н$($Matches[1]) «расширение объёма» без «подтверждённый объём без этого работает верно на …»") }
            if ($l -match '^\s*(?:[-*]\s*|\d+[.)]\s*|#+\s*)?\**Н(\d+)\**(?:\s*\(|\s*[:.\-—–]|\s+)') { if (-not $open.Contains($Matches[1]) -and -not $closed.ContainsKey($Matches[1])) { $open[$Matches[1]] = $r + 1 } }
        }
    }
    foreach ($id in $open.Keys) { [void]$bad.Add("  - Н$id из круга $($open[$id]) не закрыта к последнему кругу") }
    return , $bad
}

# Требования стандартов машиной (№187, мера Р6м): то, чего нет в анализаторе (ОбменДанными.Загрузка и «Отказ = Ложь» он
# проверяет сам: DataExchangeLoading, UsingCancelParameter), - места в задетых методах рабочего кода, по которым ревьюер обязан
# ответить «исправить» или «не ошибка: почему». Сначала только вопрос: числа ложных срабатываний на нашем коде нет.
function Get-AzStandardAsks([string]$wt, $addedByFile) {
    $ask = New-Object Collections.ArrayList
    $extRx = 'ВызватьИнструмент\s*\(|Новый\s+(HTTPСоединение|WSПрокси|FTPСоединение|ИнтернетПочта|COMОбъект)(?![\wА-Яа-яЁё])|\.ВызватьHTTPМетод\s*\(|\.ОтправитьДляОбработки\s*\('
    foreach ($f in @($addedByFile.Keys | Sort-Object)) {
        if ($f -like 'src/extensions/Buh42_CRM_Tests/*' -or $f -like 'src/extensions/YAXUNIT/*') { continue }
        $full = Join-Path $wt $f; if (-not (Test-Path -LiteralPath $full)) { continue }
        $raw = [IO.File]::ReadAllLines($full)
        $sts = @(Get-BslStatements $raw)
        $m0 = -1; $mName = ''; $mAnn = @(); $inTr = $false; $mTouched = $false; $mBody = New-Object Collections.ArrayList
        foreach ($st in $sts) {
            $c = $st.Code
            $hit = $false; for ($k = $st.Start; $k -le $st.End; $k++) { if ($addedByFile[$f].Contains($k)) { $hit = $true; break } }
            if ($c -match '^\s*(Асинх\s+)?(Процедура|Функция)\s+([\wА-Яа-яЁё]+)') {
                $m0 = $st.Start; $mName = $Matches[3]; $inTr = $false; $mTouched = $hit; [void]$mBody.Clear()
                $mAnn = @(); $k = $st.Start - 1; while ($k -ge 0 -and $raw[$k] -match '^\s*&') { $mAnn += $raw[$k].Trim(); $k-- }
                continue
            }
            if ($hit) { $mTouched = $true }
            [void]$mBody.Add($c)
            if ($c -match 'НачатьТранзакцию\s*\(') { $inTr = $true }
            if ($c -match '(ЗафиксироватьТранзакцию|ОтменитьТранзакцию)\s*\(') { $inTr = $false }
            if ($hit -and $c -match '(?<![\wА-Яа-яЁё.])ОписаниеОшибки\s*\(') { [void]$ask.Add("  - ${f}:$($st.Start + 1) ОписаниеОшибки(): вместо неё ИнформацияОбОшибке(): в журнал ПодробноеПредставлениеОшибки, пользователю КраткоеПредставлениеОшибки (№187)") }
            if ($hit -and $inTr -and $c -match $extRx) { [void]$ask.Add("  - ${f}:$($st.Start + 1) внешний вызов внутри транзакции: транзакция держит блокировки, пока ждёт ответа; вызов до НачатьТранзакцию или после фиксации (№187)") }
            if ($c -match '^\s*Конец(Процедуры|Функции)' -and $m0 -ge 0) {
                $body = $mBody -join "`n"
                if ($mTouched -and @($mAnn | Where-Object { $_ -match '^&Вместо' }).Count -and $body -notmatch 'ПродолжитьВызов\s*\(') {
                    [void]$ask.Add("  - ${f}:$($m0 + 1) $mName с &Вместо без ПродолжитьВызов: типовой метод не выполняется совсем - так задумано? (№187)") }
                $m0 = -1
            }
        }
    }
    return , $ask
}
