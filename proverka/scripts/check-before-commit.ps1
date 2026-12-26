param(
    [Parameter(Mandatory = $true)][string]$Worktree,      # рабочая копия, например C:\projects\buh42-crm-2e-tax
    [Parameter(Mandatory = $true)][string]$Base,          # базовая ветка, например origin/test
    [string]$Review = '',                                 # отметка ревью: "<раунд>:<итог>", например "3:чисто"
    [string]$FailingTest = '',                            # тест, который падал на старом коде (имя и как проверено)
    [string]$RealStand = '',                              # проверка на реальном стенде: "<стенд>; <базы и версии>; <что вызвано>; <сверка с базой: совпало>"
    [string]$MainLoadScript = '',                         # скрипт, приводящий основную конфигурацию локальной CRM к ветке
    [switch]$SkipTests,
    [switch]$StaticOnly,                                  # только статические шаги, без базы (№185): до ревью кода (шаг 3а) - итог «static=ok|FAIL»
    [switch]$BslWithMetadata,                             # анализатор с корнем и для расширений (у каждого свой корень, №185); основная конфигурация - по умолчанию у новых веток
    [switch]$BslNoMetadata,                               # анализатор по копиям изменённых файлов, как до №185
    [ValidateSet('all', 'unit', 'changed')][string]$TestScope = 'unit', # all - все Тест_*; unit - Тест_Юнит_*; changed - свои и вызывающие изменённое (№160)
    [string[]]$FullRunDone = @(),                         # для -TestScope changed: отчёты (.json/.md) полных прогонов (unit, «г» пройден): первый - этой ветки,
                                                          # следующие - запросов, чьи правки влиты сюда; у старого отчёта без Commit - «путь@коммит» (№162)
    [string[]]$DispatcherModules = @('СервисныеОперации'), # вызов только из них общим кодом не считается (диспетчер операций, №160); имя сверить с CRM
    [switch]$KeepWork,                                    # не удалять рабочий каталог (логи 1С, отчеты анализатора)
    [switch]$ReuseReport,                                 # шаги а-д - из последнего отчета ветки с тем же хешем; заново - только отметки е
    [string]$Name = '',                                   # имя для отчета вместо ветки (например, шаг цепочки local/chain)
    [string]$MutationTable = '',                          # таблица порчи строк (файл): строки «| файл:строка | что заменено | какой тест упал |» и метка @<8 знаков хеша состояния>
    [string]$CoverageXml = '',                            # genericCoverage XML от run-cov.ps1, снятый на этом состоянии; проверяется coverage-check.ps1
    [string]$SizeApproved = '',
    [string]$SizeBase = '',
    [string]$CleanBaseReport = $env:BUH42_CLEAN_BASE_REPORT, # отчёт (.json) полного прогона чистой test: её падения не новые (№163)
    [string[]]$ReviewRounds = @(),                        # отчёты кругов итогового ревью (шаг 6) по порядку, через запятую: закрытие каждой находки «Н№» (№186)
    [string]$FeatureJournal = '',                         # журнал фичи (resheniya/<фича>.md): «Н№ решение пользователя: №N» сверяется с ним - «вы», «действует»
    [string]$MrDescription = '',                          # файл описания запроса - для предупреждения о внутренних номерах (№154)                               # база только для шага д5 (ветка поверх неслитого запроса - его ветка); пусто - $Base                           # согласие пользователя на запрос больше 400 строк: «где и когда сказал» (№151)
    [string]$CoverageExceptions = ''                      # исключения покрытия (шаг 4 порядка): «файл:строка - причина; ...», каждая непокрытая строка должна быть названа
)
# Локальная проверка рабочей копии до коммита: файлы, BSL LS, CheckModules/CheckConfig, YaXUnit, запрещенное в диффе,
# отметки о падающем тесте и ревью. Итог «готово к коммиту» - только если пройдены все шаги. Отчет - в reports.
# В отчет не пишутся строки диффа: только имена файлов, номера строк и вид находки.
# Ошибки нативных команд (git) проверяются по коду возврата; вывод git - в UTF-8 (пути с кириллицей).
$ErrorActionPreference = 'Continue'
if ($StaticOnly) { $SkipTests = [switch]$true }   # №185: базы нет, шаги в, г, е, ж не выполняются и в итог статических шагов не входят
# Ошибка выполнения внутри любого шага (№176): записывается, итог «не готово» (шаг «з»), а не тихий «пройден».
$ScriptErrors = New-Object Collections.ArrayList
trap { [void]$ScriptErrors.Add("строка $($_.InvocationInfo.ScriptLineNumber): $($_.Exception.Message)"); continue }
[Console]::OutputEncoding = New-Object Text.UTF8Encoding $false
$OutputEncoding = [Console]::OutputEncoding
$Tools = $PSScriptRoot
$Root = Split-Path $Tools -Parent
$Reports = Join-Path $Root 'reports'
$Work = Join-Path $env:TEMP ('check-before-commit-' + [guid]::NewGuid().ToString('N').Substring(0, 8))
$Java = $(if ($env:BUH42_JAVA) { $env:BUH42_JAVA } else { 'C:\Tools\jdk\jdk-21.0.12.1+1\bin\java.exe' })
$BslJar = 'C:\Tools\1c-ai\bsl-language-server-1.1.0-rc.5-exec.jar'
$BslRules = Join-Path $Tools 'bsl-language-server.json'   # правила анализатора: пределы параметров метода 7 и 3 со значениями по умолчанию (стандарт ИТС, решение №115)
$V8 = Join-Path $(if ($env:BUH42_V8_BIN) { $env:BUH42_V8_BIN } else { 'C:\Program Files (x86)\1cv8\8.5.4.1306\bin' }) '1cv8.exe'
$Ps32 = 'C:\Windows\SysWOW64\WindowsPowerShell\v1.0\powershell.exe'
# База только явно (№171): без BUH42_CRM_IB и с -SkipTests в базу ничего не грузится - можно попасть в чужую базу.
$Ib = [string]$env:BUH42_CRM_IB
$NoBase = $SkipTests -or -not $Ib
$NoBaseText = $(if ($SkipTests) { 'не выполнялась (-SkipTests: база не нужна)' } else { 'не выполнялась: не задана BUH42_CRM_IB (путь базы указывается явно)' })
$IbUser = $(if ($env:BUH42_CRM_USER) { $env:BUH42_CRM_USER } else { 'Andrey_D_Beta' })
$Conn = @('DESIGNER', '/F', "`"$Ib`"", "/N`"$IbUser`"", '/DisableStartupDialogs')
New-Item -ItemType Directory -Force $Work, $Reports | Out-Null
$Utf8 = New-Object Text.UTF8Encoding $false

function Invoke-GitText([string[]]$a) {
    $o = & git -c core.quotepath=off -C $Worktree @a 2>$null
    if ($LASTEXITCODE -ne 0) { throw "git $($a -join ' '): код $LASTEXITCODE" }
    return $o
}
function Run-V8([string[]]$a, [string]$log, [int]$timeoutSec = 1800) {
    $p = Start-Process -FilePath $V8 -ArgumentList ($a + @('/Out', "`"$log`"")) -PassThru -WindowStyle Hidden
    if (-not $p.WaitForExit($timeoutSec * 1000)) { Stop-Process -Id $p.Id -Force; return -1 }
    return $p.ExitCode
}
$Steps = [ordered]@{}
$script:AllFailures = @(); $script:FailureKeys = @()
# -CleanBaseReport (№163): отчёт полного прогона чистой test (-TestScope unit на коммите test без правок, снят этим скриптом).
# Падение, которое есть и там (тот же модуль, тест и представление), шаг «г» называет отдельно и новым не считает; новое сверх
# них блокирует. В yaxunit-known-failures.txt такие падения не вносить: там они скроют настоящую поломку этих тестов.
$BaseFail = $null; $BaseFailText = ''
function Get-FailKey($n) { $tc = $n.ParentNode; "$([string]$tc.classname)|$([string]$tc.name)|$([string]$tc.context)" }   # модуль.процедура|представление варианта|контекст
if ($CleanBaseReport) {
    $bp = $CleanBaseReport -replace '[.]md$', '.json'
    if (-not (Test-Path -LiteralPath $bp)) { $BaseFailText = "отчёта чистой test нет: $bp" }
    else {
        $bj = Get-Content -LiteralPath $bp -Raw -Encoding UTF8 | ConvertFrom-Json
        $ba = @($bj.Steps | Where-Object { $_.Name -eq 'а. Файлы' })[0]; $bg = @($bj.Steps | Where-Object { $_.Name -eq 'г. Тесты YaXUnit' })[0]
        $bc = $(if ($bj.PSObject.Properties['Commit']) { [string]$bj.Commit } else { '' })
        if (-not $bg -or $bg.Text -notmatch '^область: unit' -or $bg.Text -notmatch 'тестов: [1-9]') { $BaseFailText = "$bp - не полный прогон unit" }
        elseif (-not $ba -or $ba.Text -notmatch '^изменено файлов: 0') { $BaseFailText = "$bp - прогон не на чистой test (в копии были правки)" }
        elseif (-not $bj.PSObject.Properties['FailureKeys'] -or -not $bc) { $BaseFailText = "$bp - снят скриптом до №163 (нет FailureKeys или Commit), снимите заново" }
        else {
            & git -C $Worktree merge-base --is-ancestor $bc $Base 2>$null
            if ($LASTEXITCODE -ne 0) { $BaseFailText = "$bp - коммит $bc не из $Base" }
            else { $BaseFail = New-Object 'Collections.Generic.HashSet[string]'; foreach ($k in @($bj.FailureKeys)) { [void]$BaseFail.Add([string]$k) }
                $BaseFailText = "чистая test $($bc.Substring(0, 8)) ($(Split-Path $bp -Leaf)), падений там: $($BaseFail.Count)" }
        }
    }
}
# NotRun - «не запускался локально» (не «упал»): итог не блокирует, только для шага «ж» (№51, №147); любой другой шаг
# с NotRun и любой упавший шаг итог «готово» не дают.
function Step([string]$name, [bool]$ok, [string]$text, [switch]$NotRun) { $Steps[$name] = [pscustomobject]@{ Ok = $ok; Text = $text; NotRun = [bool]$NotRun } }
function Test-StepBlocks($s, [string]$name) { -not $s.Ok -and -not ($s.NotRun -and $name -like 'ж.*') }
function Get-StepMark($s, [string]$name) { if ($s.Ok) { 'пройден' } elseif (-not (Test-StepBlocks $s $name)) { 'не запускался локально (не блокирует, №51)' } else { 'НЕ пройден' } }

# --- (а) файлы: изменения рабочей копии относительно базы, включая незакоммиченные и новые
$branch = (Invoke-GitText @('rev-parse', '--abbrev-ref', 'HEAD')) -join ''
if ($Name) { $branch = $Name }
$changed = @(@(Invoke-GitText @('diff', '--name-only', $Base)) + @(Invoke-GitText @('ls-files', '--others', '--exclude-standard')) |
    Where-Object { $_ } | Sort-Object -Unique)
$deleted = @(@(Invoke-GitText @('diff', '--name-only', '--diff-filter=D', $Base)) | Where-Object { $_ })
$sha = [Security.Cryptography.SHA256]::Create()
$sb = New-Object Text.StringBuilder
foreach ($f in $changed) {
    $full = Join-Path $Worktree $f
    if (Test-Path -LiteralPath $full) { $h = [BitConverter]::ToString($sha.ComputeHash([IO.File]::ReadAllBytes($full))) -replace '-' }
    else { $h = 'deleted' }
    [void]$sb.Append("$f`t$h`n")
}
$StateHash = ([BitConverter]::ToString($sha.ComputeHash($Utf8.GetBytes($sb.ToString()))) -replace '-').ToLower()
$safeBranch = $branch -replace '[\\/:*?"<>|]', '_'
$reused = $null
if ($ReuseReport) {
    $prev = Get-ChildItem $Reports -Filter "$safeBranch-*.json" -ErrorAction SilentlyContinue | Sort-Object LastWriteTime -Descending | Select-Object -First 1
    if ($prev) { $j = Get-Content $prev.FullName -Raw -Encoding UTF8 | ConvertFrom-Json; if ($j.Hash -eq $StateHash -and $j.Base -eq $Base) { $reused = $j } }
}
if ($reused) {
    foreach ($st in $reused.Steps) { if ($st.Name -notlike 'е*' -and $st.Name -notlike 'д*' -and $st.Name -notlike 'ж*') { Step $st.Name ([bool]$st.Ok) ($st.Text + "`n(из отчета $($reused.Report))") } }
    # Тесты: упавшие из прошлого отчета пересчитываются по текущему списку известных отказов среды.
    if ($reused.PSObject.Properties['Failures'] -and $Steps.Contains('г. Тесты YaXUnit')) {
        $script:AllFailures = @($reused.Failures)
        $knownFile = Join-Path $Tools 'yaxunit-known-failures.txt'
        $knownFail = if (Test-Path $knownFile) { @(Get-Content $knownFile -Encoding UTF8 | Where-Object { $_ }) } else { @() }
        $rk = $(if ($reused.PSObject.Properties['FailureKeys']) { @($reused.FailureKeys) } else { @() })
        $baseOnly = @($script:AllFailures | Where-Object { $nm = $_; $BaseFail -and $rk.Count -and $knownFail -notcontains $nm -and
            -not @($rk | Where-Object { ($_ -split '\|')[1] -eq $nm -and -not $BaseFail.Contains([string]$_) }).Count })   # №163
        $newFail = @($script:AllFailures | Where-Object { $knownFail -notcontains $_ -and $baseOnly -notcontains $_ })
        $g = $Steps['г. Тесты YaXUnit']
        $keepOk = $g.Text -notmatch 'исключены измененные в ветке' -and $g.Text -match 'тестов: [1-9]'
        $unconf = @($script:AllFailures | Where-Object { $knownFail -contains $_ }); $script:FailureKeys = $rk
        Step 'г. Тесты YaXUnit' ($keepOk -and $newFail.Count -eq 0) ($g.Text + "`nпересчет по известным отказам среды: новых $($newFail.Count); не подтверждено (ждут базового прогона на test): $($unconf.Count)" +
            $(if ($unconf.Count) { "`n  не подтверждено: " + ($unconf -join '; ') } else { '' }) +
            $(if ($baseOnly.Count) { "`n  падают и на чистой test ($BaseFailText): " + ($baseOnly -join '; ') } else { '' }) +
            $(if ($newFail.Count) { "`n" + (($newFail | Select-Object -First 30 | ForEach-Object { "  - $_" }) -join "`n") } else { '' }))
    }
} else {
Step 'а. Файлы' ($changed.Count -gt 0) ("изменено файлов: $($changed.Count), удалено: $(@($deleted).Count), .bsl: " +
    @($changed | Where-Object { $_ -like '*.bsl' }).Count)

# Ветки, начатые до проверок №185 (26.12.2026 10:30 UTC), - прежнее поведение (4 задачи уже пишут код): дата автора самого
# раннего коммита ветки после точки отхода от базы; ветка без своих коммитов - новая.
$Rules185Cutoff = [DateTimeOffset]::Parse('2026-12-26T10:30:00Z')
$firstOwn185 = @(Invoke-GitText @('log', '--reverse', '--format=%aI', "$((Invoke-GitText @('merge-base', 'HEAD', $Base)) -join '')..HEAD")) | Select-Object -First 1
$OldBranch185 = [bool]($firstOwn185 -and [DateTimeOffset]::Parse($firstOwn185) -lt $Rules185Cutoff)
# Корни, где анализатор видит метаданные (№185): основная конфигурация у новых веток; расширения - только с -BslWithMetadata
# (пока не проверены ложные «нет объекта» на втором компьютере); -BslNoMetadata - прежний способ для всех.
$MetaRoots = @(if (-not $BslNoMetadata) { if ($BslWithMetadata -or -not $OldBranch185) { 'src/configuration' } }) + @(if ($BslWithMetadata -and -not $BslNoMetadata) { 'src/extensions/*' })
# <путь-бсл-начало>
function Get-BslRelPath([string]$lp, [string]$relBase, [string]$srcRel, $set) {
    # №189: путь файла из отчёта анализатора -> путь в рабочей копии. С метаданными анализатор пишет путь от каталога
    # исходников, приставленный к своему текущему каталогу, - тогда узнаём файл по хвосту, только среди файлов этого корня.
    if ($lp.StartsWith($relBase, [StringComparison]::OrdinalIgnoreCase)) { $rel = $lp.Substring($relBase.Length); if ($set.Contains($rel)) { return $rel } }
    $best = $null
    foreach ($f in $set) {
        if ($srcRel -and -not $f.StartsWith($srcRel, [StringComparison]::OrdinalIgnoreCase)) { continue }
        $tail = '/' + $f.Substring($srcRel.Length)
        if ($lp.EndsWith($tail, [StringComparison]::OrdinalIgnoreCase) -and (-not $best -or $f.Length -gt $best.Length)) { $best = $f }
    }
    $best
}
# <путь-бсл-конец>
$script:bslAsk = @()   # №187: находки анализатора, по которым ревьюер обязан ответить
# --- (б) BSL LS по измененным .bsl: версия ветки и версия базы, новые замечания - разница
$bsl = @($changed | Where-Object { $_ -like '*.bsl' -and (Test-Path -LiteralPath (Join-Path $Worktree $_)) })
if ($bsl.Count -eq 0) { Step 'б. BSL LS' $true 'измененных .bsl нет' }
else {
    $diag = @{}
    # Без файла правил шаг не пройден: пределы должны быть заданы явно.
    $noRules = -not (Test-Path -LiteralPath $BslRules)
    $bslOk = -not $noRules
    $bslSet = New-Object 'Collections.Generic.HashSet[string]' ([StringComparer]::OrdinalIgnoreCase); foreach ($f in $bsl) { [void]$bslSet.Add($f) }
    # Запуски анализатора: (вид, каталог исходников, каталог, от которого считается путь файла).
    $runs = New-Object Collections.ArrayList
    # №185: в корне конфигурации или своего расширения анализатор видит метаданные и все модули (без этого 34 проверки
    # молчат, в том числе выполнение кода в общем модуле и серверный вызов в событии формы). Старая версия - отдельная
    # рабочая копия базы (git worktree), в отчёт идут только изменённые файлы. Остальные файлы - копиями, как раньше.
    $metaFiles = @($bsl | Where-Object { $f = $_; @($MetaRoots | Where-Object { $f -like "$_/*" }).Count })
    $copyFiles = @($bsl | Where-Object { $metaFiles -notcontains $_ })
    $roots = @($metaFiles | ForEach-Object { if ($_ -match '^(src/configuration|src/extensions/[^/]+)/') { $Matches[1] } } | Sort-Object -Unique)
    $oldWt = Join-Path $Work 'bsl-old-wt'; $oldWtOk = $false
    if ($roots.Count) {
        & git -C $Worktree worktree add --detach -q $oldWt $Base 2>$null | Out-Null
        $oldWtOk = $LASTEXITCODE -eq 0
        if (-not $oldWtOk) { $bslOk = $false }
        foreach ($r in $roots) {
            [void]$runs.Add(@('new', (Join-Path $Worktree $r), $Worktree, "$r/"))
            if ($oldWtOk -and (Test-Path -LiteralPath (Join-Path $oldWt $r))) { [void]$runs.Add(@('old', (Join-Path $oldWt $r), $oldWt, "$r/")) }
        }
    }
    if ($copyFiles.Count) {
        foreach ($kind in 'new', 'old') { New-Item -ItemType Directory -Force (Join-Path $Work "bsl-$kind") | Out-Null }
        foreach ($f in $copyFiles) {
            $n = Join-Path $Work "bsl-new\$f"; New-Item -ItemType Directory -Force (Split-Path $n) | Out-Null
            Copy-Item -LiteralPath (Join-Path $Worktree $f) $n
            $old = & git -c core.quotepath=off -C $Worktree show "${Base}:$f" 2>$null
            if ($LASTEXITCODE -eq 0) {
                $o = Join-Path $Work "bsl-old\$f"; New-Item -ItemType Directory -Force (Split-Path $o) | Out-Null
                [IO.File]::WriteAllText($o, (($old -join "`r`n") + "`r`n"), (New-Object Text.UTF8Encoding $true))
            }
        }
        foreach ($kind in 'new', 'old') { [void]$runs.Add(@($kind, (Join-Path $Work "bsl-$kind"), (Join-Path $Work "bsl-$kind"), '')) }
    }
    foreach ($kind in 'new', 'old') { $diag[$kind] = @{} }
    $ri = 0
    foreach ($run in $runs) {
        $kind = $run[0]; $src = $run[1]; $relBase = (($run[2] -replace '\\', '/').TrimEnd('/')) + '/'; $ri++
        $out = Join-Path $Work "bsl-rep-$ri"
        New-Item -ItemType Directory -Force $out | Out-Null
        $p = Start-Process -FilePath $Java -ArgumentList @('-Xmx4g', '-Dserver.port=0', '-jar', "`"$BslJar`"", 'analyze', '-q', '-s', "`"$src`"",
            '-w', "`"$src`"", '-c', "`"$BslRules`"", '-r', 'json', '-o', "`"$out`"") -PassThru -WindowStyle Hidden -WorkingDirectory $src
        if (-not $p.WaitForExit(1800000)) { Stop-Process -Id $p.Id -Force; $bslOk = $false; continue }
        $json = Get-ChildItem $out -Filter *.json | Select-Object -First 1
        if ($json) {
            $r = Get-Content $json.FullName -Raw -Encoding UTF8 | ConvertFrom-Json
            foreach ($fi in $r.fileinfos) {
                # Путь в отчете анализатора - URI; относительный путь - от каталога рабочей копии (или по хвосту, №189).
                $lp = ([uri]$fi.path).LocalPath -replace '\\', '/'
                $rel = Get-BslRelPath $lp $relBase $run[3] $bslSet
                if (-not $rel) { continue }   # корень целиком: в отчёт только изменённые файлы
                foreach ($d in $fi.diagnostics) {
                    # №189: из корня расширения основную конфигурацию не видно - заимствованные модули и объекты дают ложные находки
                    if ($run[3] -like 'src/extensions/*' -and $d.code -in @('MissingCommonModuleMethod', 'QueryToMissingMetadata', 'CommonModuleInvalidType')) { continue }
                    # Числа в тексте (сложность 61 -> 62) не делают старое замечание новым. Исключение - число параметров:
                    # метод, у которого параметров стало больше (5 -> 7), - новое замечание.
                    $msg = if ($d.code -eq 'NumberOfParams') { $d.message } else { $d.message -replace '\d+', '#' }
                    $key = "$rel|$($d.code)|$msg"
                    if (-not $diag[$kind].ContainsKey($key)) { $diag[$kind][$key] = New-Object Collections.ArrayList }
                    [void]$diag[$kind][$key].Add([pscustomobject]@{ Line = $d.range.start.line + 1; Severity = $d.severity; Code = $d.code; Msg = $d.message })
                }
            }
        } else { $bslOk = $false }
    }
    if ($roots.Count) { & git -C $Worktree worktree remove --force $oldWt 2>$null | Out-Null; & git -C $Worktree worktree prune 2>$null | Out-Null }
    # Новое замечание - сверх числа таких же (файл, правило, текст) в версии базы.
    $new = New-Object Collections.ArrayList
    # <б-задетые-начало>
    # №200: строки, задетые диффом (по файлам, с 1). Сверх числа старых новыми считаются замечания на задетых строках, а не
    # первые по порядку: иначе старое замечание ниже по файлу выдавалось новым (!222, АрхивДокументов 7730, 7850, 8552).
    $touchB = @{}; $tcur = ''
    foreach ($l in @(Invoke-GitText @('diff', '-U0', '--no-color', '--ignore-cr-at-eol', $Base))) {   # №207: смена окончаний строк - не задетая строка
        if ($l -match '^\+\+\+ b/(.*)$') { $tcur = $Matches[1]; $touchB[$tcur] = New-Object 'Collections.Generic.HashSet[int]'; continue }
        if ($tcur -and $l -match '^@@ -\d+(?:,\d+)? \+(\d+)(?:,(\d+))?') {
            $ts = [int]$Matches[1]; $tn = if ($Matches[2]) { [int]$Matches[2] } else { 1 }
            for ($q = $ts; $q -lt $ts + $tn; $q++) { [void]$touchB[$tcur].Add($q) } }
    }
    if ($diag.ContainsKey('new')) {
        foreach ($k in $diag['new'].Keys) {
            $was = if ($diag['old'] -and $diag['old'].ContainsKey($k)) { $diag['old'][$k].Count } else { 0 }
            $tk = $touchB[$k.Split('|')[0]]
            # №189: без @() одиночное замечание в PowerShell 5.1 без Count - терялось; №200: незадетые строки - первыми (их «съедают» старые)
            $items = @($diag['new'][$k] | Sort-Object @{ Expression = { if ($tk -and $tk.Contains([int]$_.Line)) { 1 } else { 0 } } }, Line)
            if ($items.Count -gt $was) { $items | Select-Object -Skip $was | ForEach-Object { [void]$new.Add([pscustomobject]@{ File = $k.Split('|')[0]; Line = $_.Line; Code = $_.Code; Severity = $_.Severity; Msg = $_.Msg }) } }
        }
    }
    # <б-задетые-конец>
    # <сложность-старая-начало>
    # №205 (!237): сложность метода, который правка трогает, бывшая выше предела и до правки, новой не считается (число в тексте
    # заменено на #) и не разбиралась. Такой метод - вопрос ревьюеру: исправить или ответить в е2.
    $cxOld = New-Object Collections.ArrayList
    if ($diag.ContainsKey('new')) {
        foreach ($k in @($diag['new'].Keys | Where-Object { $_ -match '\|(CognitiveComplexity|CyclomaticComplexity)\|' })) {
            $cf = $k.Split('|')[0]; $tk = $touchB[$cf]
            if (-not $tk -or $cf -like 'src/extensions/Buh42_CRM_Tests/*') { continue }
            $cfull = Join-Path $Worktree $cf; if (-not (Test-Path -LiteralPath $cfull)) { continue }
            $cl = [IO.File]::ReadAllLines($cfull)
            foreach ($it in @($diag['new'][$k])) {
                if (@($new | Where-Object { $_.File -eq $cf -and $_.Line -eq $it.Line -and $_.Code -eq $it.Code }).Count) { continue }
                $ce = [int]$it.Line; while ($ce -lt $cl.Count -and $cl[$ce - 1] -notmatch '^\s*Конец(Функции|Процедуры)') { $ce++ }
                $hit = $false; for ($q = [int]$it.Line; $q -le $ce; $q++) { if ($tk.Contains($q)) { $hit = $true; break } }
                if ($hit) { [void]$cxOld.Add("  - ${cf}:$($it.Line) $($it.Code): сложность выше предела была и до правки, метод задет - ответ ревьюера обязателен - исправить или «не ошибка: почему» (№205)") }
            }
        }
    }
    # <сложность-старая-конец>
    # Блокируют существенные правила (ошибки, сложность, запросы в цикле, неиспользуемое, исключения, привилегированный
    # режим, области, журнал); оформление и документирование - в отчете, но не блокируют. В тестах синтетические
    # «секреты» (UsingHardcodeSecretInformation) - не блокируют. Форма без Form.xml рядом: реквизиты формы анализатор
    # не видит - UnusedLocalVariable в модуле формы не блокирует.
    # UnusedParameters убрано (№185): у анализатора эта проверка только для OneScript (scope OS), на коде 1С не срабатывает никогда.
    $substantial = @('CognitiveComplexity', 'CyclomaticComplexity', 'CreateQueryInCycle', 'UnusedLocalVariable',
        'MethodSize', 'MissingCodeTryCatchEx', 'SetPrivilegedMode', 'TryNumber', 'ExecuteExternalCode', 'UsingHardcodeSecretInformation',
        'UsingHardcodeNetworkAddress', 'CodeOutOfRegion', 'NonExportMethodsInApiRegion', 'UsageWriteLogEvent', 'UnreachableCode',
        'FunctionShouldHaveReturn', 'AllFunctionPathMustHaveReturn', 'EmptyCodeBlock', 'IfElseDuplicatedCodeBlock', 'DisableSafeMode', 'NumberOfParams',
        'ExecuteExternalCodeInCommonModule')
    # №187 (мера Р6м): требования стандартов, по которым пока нет числа ложных срабатываний на нашем коде, - не блокируют,
    # ревьюер обязан ответить по каждой строке (е2 сверяет ответ в отчётах кругов). Две из них включены в настройке.
    $answerRequired = @('IsInRoleMethod', 'FieldsFromJoinsWithoutIsNull', 'SelectTopWithoutOrderBy', 'LogicalOrInJoinQuerySection', 'RefOveruse',
        'QueryNestedFieldsByDot', 'MissingTempStorageDeletion', 'UnusedLocalMethod', 'UsingCancelParameter')
    # №200: в тестах вложенные поля через точку и РольДоступна - не вопрос ревьюеру (данные теста, роль проверяет сам тест).
    $script:bslAsk = @($new | Where-Object { $_.Code -in $answerRequired -and -not ($_.Code -in @('QueryNestedFieldsByDot', 'IsInRoleMethod') -and $_.File -like 'src/extensions/Buh42_CRM_Tests/*') } | Sort-Object File, Line | ForEach-Object { "  - $($_.File):$($_.Line) $($_.Code): ответ ревьюера обязателен - исправить или «не ошибка: почему» (№187)" })
    $script:bslAsk = @($script:bslAsk) + @($cxOld)
    $blocking = @($new | Where-Object { ($_.Code -in $substantial -or ($_.Severity -eq 'Error')) -and $_.Code -notin $answerRequired -and
        -not ($_.Code -eq 'UsingHardcodeSecretInformation' -and $_.File -like 'src/extensions/Buh42_CRM_Tests/*') -and
        -not ($_.Code -eq 'UnusedLocalVariable' -and $_.File -like '*/Form/Module.bsl') })
    # <б-ложные-начало>
    # №200 (ложные блоки по 8 запросам 26.12): в тестах PairingBrokenTransaction, если пара (Отменить/ЗафиксироватьТранзакцию) есть в модуле (в другом методе теста, !222);
    # UnusedLocalVariable на счётчике цикла «Для Сч = 1 По N Цикл» (повтор N раз, !236, !238); MethodSize метода, тело которого -
    # один литерал (строки «|» не считаются, остальных строк кода не больше 2). Они уходят в неблокирующие (ответ по строке).
    $falseB = @($blocking | Where-Object {
        $bf = Join-Path $Worktree $_.File; $bl = if (Test-Path -LiteralPath $bf) { [IO.File]::ReadAllLines($bf) } else { @() }
        if ($_.Code -eq 'PairingBrokenTransaction') { $_.File -like 'src/extensions/Buh42_CRM_Tests/*' -and ($bl -join "`n") -match '(ОтменитьТранзакцию|ЗафиксироватьТранзакцию)\s*\(' }
        elseif ($_.Code -eq 'UnusedLocalVariable' -and $_.Line -le $bl.Count) {
            $vn = [regex]::Match([string]$_.Msg, '"([^"]+)"').Groups[1].Value
            $bl[$_.Line - 1] -match ('^\s*Для\s+' + $(if ($vn) { [regex]::Escape($vn) } else { '[\wА-Яа-яЁё]+' }) + '\s*=') }
        elseif ($_.Code -eq 'MethodSize' -and $_.Line -le $bl.Count) {
            $mc = 0; $q = $_.Line
            while ($q -lt $bl.Count -and $bl[$q] -notmatch '^\s*Конец(Функции|Процедуры)') {
                if ($bl[$q] -notmatch '^\s*($|//|\|)') { $mc++ }; $q++ }
            $mc -le 2 }
        else { $false } })
    if ($falseB.Count) { $blocking = @($blocking | Where-Object { $falseB -notcontains $_ }) }
    # <б-ложные-конец>
    # <недоступ-начало>
    # №199: метод платформы «доступен с версии X» при режиме совместимости ниже - не блок, если тот же метод уже есть в рабочем
    # коде базы ($Base, без тестов): он там работает; ответ ревьюера обязателен (на проде та же платформа?). Иначе - блок.
    foreach ($b in @($blocking | Where-Object { $_.Code -eq 'UnavailableMemberCall' -and $_.Msg -match '"([^"]+)"' })) {
        $mn = [regex]::Match($b.Msg, '"([^"]+)"').Groups[1].Value
        $inBase = @(& git -c core.quotepath=off -C $Worktree grep -l -F -w -e $mn $Base -- 'src/*.bsl' 2>$null | Where-Object { $_ -notmatch 'src/extensions/(Buh42_CRM_Tests|YAXUNIT)/' })
        if ($inBase.Count) {
            $blocking = @($blocking | Where-Object { $_ -ne $b })
            $script:bslAsk = @($script:bslAsk) + @("  - $($b.File):$($b.Line) UnavailableMemberCall $mn - уже есть в рабочем коде базы ($($inBase.Count) файлов): ответ ревьюера обязателен - работает ли на платформе прода при текущем режиме совместимости (№199)")
        }
    }
    # <недоступ-конец>
    # <прив-начало>
    # №198: привилегированный режим, который прямо требует подтверждённая постановка, - только по решению пользователя (права):
    # у строки или строкой выше «// привилегированный режим: постановка <пункт>, решение пользователя №N», и в журнале фичи
    # (-FeatureJournal) строка №N с «вы», «действует» и словом «привилегирован». Решение Claude исключением не считается.
    # №200: так же пустое «Исключение» (EmptyCodeBlock), которое пользователь решил оставить: «// пустое исключение: <причина>,
    # решение пользователя №N» у строки, строкой выше или ниже (целиком комментарий), в журнале фичи - «исключени».
    $privAccepted = New-Object Collections.ArrayList
    $udRules = @(@{ Code = 'SetPrivilegedMode'; Rx = '//\s*привилегированный режим:\s*постановка\s+[^,\r\n]{2,},\s*решение пользователя\s*№\s*(\d+)'; Word = 'привилегирован'; Below = $false },
        @{ Code = 'EmptyCodeBlock'; Rx = '//\s*пустое исключение:\s*[^,\r\n]{5,},\s*решение пользователя\s*№\s*(\d+)'; Word = 'исключени'; Below = $true })
    foreach ($ur in $udRules) {
        foreach ($b in @($blocking | Where-Object { $_.Code -eq $ur.Code })) {
            $pl = @(); $pf = Join-Path $Worktree $b.File
            if (Test-Path -LiteralPath $pf) {   # своя строка и соседняя, только если она целиком комментарий (не хвост соседнего вызова)
                $all = [IO.File]::ReadAllLines($pf); if ($b.Line -le $all.Count) { $pl = @($all[$b.Line - 1]) }
                if ($b.Line -ge 2 -and $all[$b.Line - 2] -match '^\s*//') { $pl += $all[$b.Line - 2] }
                if ($ur.Below -and $b.Line -lt $all.Count -and $all[$b.Line] -match '^\s*//') { $pl += $all[$b.Line] } }
            $pm = [regex]::Match(($pl -join "`n"), $ur.Rx)
            if (-not $pm.Success -or -not $FeatureJournal -or -not (Test-Path -LiteralPath $FeatureJournal)) { continue }
            $jn = $pm.Groups[1].Value
            $jr = @(Get-Content -LiteralPath $FeatureJournal -Encoding UTF8 | Where-Object { $_ -match "^\|\s*$jn\s*\|" })
            if ($jr.Count -and $jr[0] -match '\|\s*вы\b' -and $jr[0] -match '\|\s*действует' -and $jr[0] -match $ur.Word) {
                [void]$privAccepted.Add("  - $($b.File):$($b.Line) $($ur.Code) - по решению пользователя №$jn (журнал фичи)") }
        }
    }
    if ($privAccepted.Count) { $blocking = @($blocking | Where-Object { $k = "  - $($_.File):$($_.Line) $($_.Code)"; -not @($privAccepted | Where-Object { $_.StartsWith($k + ' ') }).Count }) }
    # <прив-конец>
    $lines = $new | Group-Object Code | Sort-Object Count -Descending | ForEach-Object { "$($_.Name): $($_.Count)" }
    $detail = $blocking | Select-Object -First 40 | ForEach-Object { "  - $($_.File):$($_.Line) $($_.Code) ($($_.Severity))" }
    # №185: остальные новые замечания - список, по которому ревьюер отвечает по каждой строке («исправлено» или «не ошибка: почему»).
    $privKeys = @($privAccepted | ForEach-Object { ($_ -split ' - по решению')[0] })   # принятые - своим списком, не среди неблокирующих
    $nonBlock = @($new | Where-Object { $blocking -notcontains $_ -and $privKeys -notcontains "  - $($_.File):$($_.Line) $($_.Code)" } | Sort-Object File, Line)
    if ($privAccepted.Count) { $detail = @($detail) + @("по решению пользователя (привилегированный режим, пустое исключение; ревьюер сверяет с постановкой и журналом): $($privAccepted.Count)") + @($privAccepted) }
    # №195: в рабочем коде - по строке, в тестах - по виду (числом): ответ ревьюера по каждой из сотен строк тестов невыполним
    $nbWork = @($nonBlock | Where-Object { $_.File -notlike 'src/extensions/Buh42_CRM_Tests/*' })
    $nbTest = @($nonBlock | Where-Object { $_.File -like 'src/extensions/Buh42_CRM_Tests/*' } | Group-Object Code | Sort-Object Count -Descending)
    if ($nonBlock.Count) { $detail = @($detail) + @("неблокирующие новые: $($nonBlock.Count) (рабочий код $($nbWork.Count) - ответ ревьюера по каждой строке; тесты - по виду)") +
        @($nbWork | Select-Object -First 60 | ForEach-Object { "  · $($_.File):$($_.Line) $($_.Code) ($($_.Severity))" }) +
        @($nbTest | ForEach-Object { "  · тесты: $($_.Name) ×$($_.Count) ($((@($_.Group | ForEach-Object { $_.File.Split('/')[-3] + ':' + $_.Line } | Select-Object -First 3)) -join ', '))" }) }
    Step 'б. BSL LS' ($bslOk -and $blocking.Count -eq 0) (("файлов: $($bsl.Count); новых замечаний: $($new.Count), блокирующих: $($blocking.Count)" +
        $(if ($roots.Count) { "; с метаданными: $($roots -join ', ') ($($metaFiles.Count) файлов)" } else { '' }) +
        $(if ($copyFiles.Count) { "; без метаданных (проверки, которым нужна конфигурация, молчат): $($copyFiles.Count) файлов" + $(if ($OldBranch185 -and -not $BslWithMetadata) { ' - ветка начата до №185' } else { '' }) } else { '' }) +
        $(if ($noRules) { '; нет файла правил bsl-language-server.json рядом со скриптом' } elseif (-not $bslOk) { '; анализатор не завершился' } else { '' }) + "`n" + ($lines -join '; ') + "`n" + ($detail -join "`n")).Trim())
}

if ($NoBase) {
    $loadOk = $false; Step 'Загрузка в локальную CRM' $false $NoBaseText; Step 'в. CheckModules и CheckConfig' $false $NoBaseText
} else {
# --- загрузка в локальную CRM: расширения рабочей копии; основная конфигурация - скриптом, если ее файлы менялись
$extNames = @($changed | Where-Object { $_ -like 'src/extensions/*' } | ForEach-Object { $_.Split('/')[2] } | Sort-Object -Unique)
$mainChanged = @($changed | Where-Object { $_ -like 'src/configuration/*' }).Count -gt 0
$loadOk = $true; $loadText = @()
if ($mainChanged) {
    if ($MainLoadScript -and (Test-Path $MainLoadScript)) {
        $o = & $MainLoadScript 2>&1 | Out-String
        $ok = $o -match 'load exit=0' -and $o -match 'updatedb exit=0'
        $loadOk = $loadOk -and $ok; $loadText += "основная конфигурация: " + $(if ($ok) { 'загружена' } else { 'ошибка загрузки' })
    } else { $loadOk = $false; $loadText += 'основная конфигурация изменена, но не загружена (нет -MainLoadScript)' }
}
# Оба расширения - из рабочей копии (состояние ветки целиком), даже если в ветке они не менялись.
foreach ($e in @('Buh42_CRM_Agent', 'Buh42_CRM_Tests')) {
    $dir = Join-Path $Worktree "src\extensions\$e"
    if (-not (Test-Path $dir)) { continue }
    $c1 = Run-V8 ($Conn + @('/LoadConfigFromFiles', "`"$dir`"", '-Extension', $e)) (Join-Path $Work "load-$e.log")
    $c2 = if ($c1 -eq 0) { Run-V8 ($Conn + @('/UpdateDBCfg', '-Extension', $e)) (Join-Path $Work "upd-$e.log") } else { -2 }
    $loadOk = $loadOk -and $c1 -eq 0 -and $c2 -eq 0; $loadText += "$e`: загрузка $c1, обновление $c2"
}
Step 'Загрузка в локальную CRM' $loadOk ($loadText -join '; ')

# --- (в) CheckModules (основная и расширения) и CheckConfig (расширения; известные предупреждения - в базовом списке)
$cm = @()
$cmOk = $true
foreach ($t in @(@{ N = 'основная'; A = @() }, @{ N = 'Buh42_CRM_Agent'; A = @('-Extension', 'Buh42_CRM_Agent') }, @{ N = 'Buh42_CRM_Tests'; A = @('-Extension', 'Buh42_CRM_Tests') })) {
    $log = Join-Path $Work "cm-$($t.N).log"
    $code = Run-V8 ($Conn + @('/CheckModules', '-ThinClient', '-Server', '-ExternalConnection') + $t.A) $log
    $text = (Get-Content $log -Encoding UTF8 -ErrorAction SilentlyContinue) -join ' '
    # Тестовое расширение: клиентский вызов движка YaXUnit не виден без расширения YAxUnit в режиме проверки - известное.
    $known = $t.N -eq 'Buh42_CRM_Tests' -and $text -match 'ЮТИсполнительСлужебныйКлиент' -and ($text -split '\{').Count -le 2
    $ok = $code -eq 0 -or $known
    $cmOk = $cmOk -and $ok
    $cm += "$($t.N): " + $(if ($code -eq 0) { 'ошибок нет' } elseif ($known) { 'только известное (ЮТИсполнительСлужебныйКлиент)' } else { "ошибки, код $code" })
}
$ccLog = Join-Path $Work 'checkconfig.log'
[void](Run-V8 ($Conn + @('/CheckConfig', '-ConfigLogIntegrity', '-IncorrectReferences', '-ThinClient', '-Server', '-ExternalConnection',
    '-ExtendedModulesCheck', '-CheckUseModality', '-CheckUseSynchronousCalls', '-UnreferenceProcedures', '-HandlersExistence',
    '-EmptyHandlers', '-AllExtensions')) $ccLog)
$baselineFile = Join-Path $Tools 'checkconfig-baseline.txt'
$baseline = if (Test-Path $baselineFile) { Get-Content $baselineFile -Encoding UTF8 } else { @() }
# Сообщение без номеров строк (они сдвигаются при правках); базовый список - сообщения, известные до правок.
$ccAll = @(Get-Content $ccLog -Encoding UTF8 -ErrorAction SilentlyContinue | Where-Object { $_ -match 'Buh42_CRM_Agent|Buh42_CRM_Tests' } |
    ForEach-Object { ($_.Trim() -replace '\(\d+,\d+\)', '') } | Sort-Object -Unique)
$ccNew = @($ccAll | Where-Object { $baseline -notcontains $_ })
# «Возможно ошибочное свойство/параметр» - обращения расширения к объектам основной конфигурации и динамические
# обращения: в отчете, но не блокируют; блокирует все остальное новое.
$ccBlock = @($ccNew | Where-Object { $_ -notmatch 'Возможно ошибочн' })
# Известные сообщения по модулям, которые изменены в ветке, - показываются отдельно (базовый список их не прячет).
$changedModules = @($changed | Where-Object { $_ -match '/(CommonModules|Reports|InformationRegisters|Catalogs|DataProcessors)/([^/]+)/' } |
    ForEach-Object { $Matches[2] } | Sort-Object -Unique)
$ccKnownChanged = @($ccAll | Where-Object { $baseline -contains $_ } | Where-Object { $m = $_; @($changedModules | Where-Object { $m -match ('\.' + [regex]::Escape($_) + '\.') }).Count -gt 0 })
Step 'в. CheckModules и CheckConfig' ($cmOk -and $ccBlock.Count -eq 0) (($cm -join '; ') + "; CheckConfig расширений: новых сообщений $($ccNew.Count) (блокирующих $($ccBlock.Count)), известных в измененных модулях $($ccKnownChanged.Count)" +
    $(if ($ccNew.Count) { "`n" + (($ccNew | Select-Object -First 20 | ForEach-Object { "  - $_" }) -join "`n") } else { '' }))
}

# --- (г) YaXUnit: тестовые модули рабочей копии (unit - Тест_Юнит_*, all - все Тест_*); Tormozit выключается и
# включается обратно. Модуль, который не инициализируется в локальной CRM (ссылается на объекты основной конфигурации,
# которых в копии нет), исключается из прогона с записью в отчет; исключение модуля, измененного в ветке, - провал шага.
# Общий код (№160): изменённый объект рабочего кода (общий модуль, отчёт, регистр, справочник, обработка), к которому
# обращается рабочий код вне изменённых файлов запроса (кроме диспетчера операций -DispatcherModules). Задет - после первой
# отправки нужен полный прогон (-TestScope unit, как у первого полного прогона).
$workChanged = @($changed | Where-Object { $_ -like 'src/*' -and $_ -notlike 'src/extensions/Buh42_CRM_Tests/*' -and $_ -notlike 'src/extensions/YAXUNIT/*' })
# -FullRunDone (№162): отметка проверяется по отчёту - шаг «г» пройден в области unit, известен коммит прогона. Считаются
# только правки после прогона этой ветки; файл, совпадающий с версией в коммите другого полного прогона или в $Base
# (влитые правки соседнего запроса и test), прогоном уже покрыт.
$frErr = New-Object Collections.ArrayList; $frNotes = New-Object Collections.ArrayList; $frCommits = New-Object Collections.ArrayList
foreach ($fr in @($FullRunDone | ForEach-Object { $_ -split ',' } | Where-Object { $_ -and $_.Trim() })) {   # -File передаёт список одной строкой
    $path = $fr.Trim(); $cm = ''
    if ($path -match '^(.*)@([0-9a-fA-F]{7,40})$') { $path = $Matches[1]; $cm = $Matches[2] }
    $jp = $path -replace '[.]md$', '.json'
    if (-not (Test-Path -LiteralPath $jp)) { [void]$frErr.Add("нет отчёта $jp"); continue }
    $j = Get-Content -LiteralPath $jp -Raw -Encoding UTF8 | ConvertFrom-Json
    $g = @($j.Steps | Where-Object { $_.Name -eq 'г. Тесты YaXUnit' })[0]
    if (-not $g -or $g.Text -notmatch '^область: unit' -or $g.Text -notmatch 'тестов: [1-9]' -or $g.Text -match 'исключены измененные в ветке') { [void]$frErr.Add("${jp}: шаг «г» не в области unit или исключены свои модули"); continue }
    if (-not $g.Ok) {
        # Прогон принимается, если каждое его падение (и «не подтверждено») есть на чистой test (№163); отчёт до №163 - по имени теста.
        if (-not $BaseFail) { [void]$frErr.Add("${jp}: шаг «г» не пройден, отчёта чистой test нет ($BaseFailText)"); continue }
        $baseNames = @($BaseFail | ForEach-Object { ($_ -split '\|')[1] })
        $extra = $(if ($j.PSObject.Properties['FailureKeys']) { @($j.FailureKeys | Where-Object { -not $BaseFail.Contains([string]$_) }) }
            else { [void]$frNotes.Add("$(Split-Path $jp -Leaf) сверен с чистой test только по имени теста (отчёт до №163)"); @($j.Failures | Where-Object { $baseNames -notcontains $_ }) })
        if (-not @($j.Failures).Count -or $extra.Count) { [void]$frErr.Add("${jp}: шаг «г» не пройден, падений сверх чистой test: $($extra.Count)$(if ($extra.Count) { ' (' + (@($extra | Select-Object -First 5) -join '; ') + ')' })"); continue }
    }
    if (-not $cm -and $j.PSObject.Properties['Commit']) { $cm = [string]$j.Commit }
    if (-not $cm) { [void]$frErr.Add("${jp}: в отчёте нет коммита - укажите «путь@коммит»"); continue }
    & git -C $Worktree cat-file -e "$cm^{commit}" 2>$null
    if ($LASTEXITCODE -ne 0) { [void]$frErr.Add("${jp}: коммита $cm нет в рабочей копии"); continue }
    [void]$frCommits.Add($cm)
}
function Get-WtBlob([string]$f) { $full = Join-Path $Worktree $f; if (Test-Path -LiteralPath $full) { (& git -C $Worktree hash-object -- $full 2>$null) -join '' } else { 'deleted' } }
function Get-RevBlob([string]$rev, [string]$f) { $o = (& git -c core.quotepath=off -C $Worktree rev-parse "${rev}:$f" 2>$null) -join ''; if ($LASTEXITCODE -eq 0) { $o } else { 'deleted' } }
# Код .bsl без комментариев и пустых строк (№164): «//» внутри строкового литерала (в том числе многострочного, «|») - не
# комментарий; директивы «&» и «#Область» - код. Правка только комментария или пустых строк файл изменённым не делает.
function Get-BslCode([string]$text) {
    $sb = New-Object Text.StringBuilder; $inStr = $false; $i = 0; $n = $text.Length
    while ($i -lt $n) {
        $c = $text[$i]
        if ($c -eq '"') { $inStr = -not $inStr; [void]$sb.Append($c); $i++; continue }
        if (-not $inStr -and $c -eq '/' -and $i + 1 -lt $n -and $text[$i + 1] -eq '/') { while ($i -lt $n -and $text[$i] -ne "`n") { $i++ }; continue }
        [void]$sb.Append($c); $i++
    }
    (@($sb.ToString() -split "`r?`n" | ForEach-Object { $_.Trim() } | Where-Object { $_ }) -join "`n")
}
function Get-WtCode([string]$f) { $full = Join-Path $Worktree $f; if (Test-Path -LiteralPath $full) { Get-BslCode ([IO.File]::ReadAllText($full)) } else { $null } }
function Get-RevCode([string]$rev, [string]$f) { $o = & git -c core.quotepath=off -C $Worktree show "${rev}:$f" 2>$null; if ($LASTEXITCODE -eq 0) { Get-BslCode (@($o) -join "`n") } else { $null } }
$scopeFiles = $workChanged
if ($TestScope -eq 'changed' -and $frCommits.Count -and -not $frErr.Count) {
    $own = $frCommits[0]
    $since = @(@(Invoke-GitText @('diff', '--name-only', $own)) + @(Invoke-GitText @('ls-files', '--others', '--exclude-standard')) |
        Where-Object { $_ -like 'src/*' -and $_ -notlike 'src/extensions/YAXUNIT/*' } | Sort-Object -Unique)
    $others = @(@($frCommits | Select-Object -Skip 1) + @($Base))
    $scopeFiles = @($since | Where-Object { $f = $_; $wb = Get-WtBlob $f; -not @($others | Where-Object { (Get-RevBlob $_ $f) -eq $wb }).Count })
    # Изменён только комментарий или пустые строки - файл не изменён (№164), сравнение с каждым полным прогоном и базой.
    $scopeFiles = @($scopeFiles | Where-Object { $f = $_; if ($f -notlike '*.bsl') { return $true }; $wc = Get-WtCode $f
        $null -eq $wc -or -not @(@($frCommits) + @($Base) | Where-Object { $rc = Get-RevCode $_ $f; $null -ne $rc -and $rc -ceq $wc }).Count })
}
$scopeWork = @($scopeFiles | Where-Object { $_ -notlike 'src/extensions/Buh42_CRM_Tests/*' })
$workObjs = @($scopeWork | Where-Object { $_ -match '/(CommonModules|Reports|InformationRegisters|Catalogs|DataProcessors)/([^/]+)/' } | ForEach-Object { $Matches[2] } | Sort-Object -Unique)
$sharedObjs = New-Object Collections.ArrayList
foreach ($o in $workObjs) {
    $users = @(& git -c core.quotepath=off -C $Worktree grep -l -F -e "$o." -- 'src/' ':!src/extensions/Buh42_CRM_Tests/' ':!src/extensions/YAXUNIT/' 2>$null |
        Where-Object { $_ -like '*.bsl' -and $workChanged -notcontains $_ -and $_ -notmatch "/$([regex]::Escape($o))/" } |
        Where-Object { $u = $_; -not @($DispatcherModules | Where-Object { $u -match "/CommonModules/$([regex]::Escape($_))/" }).Count })
    if ($users.Count) { [void]$sharedObjs.Add("$o (вызывают вне запроса: $($users.Count))") }
}
$sharedText = $(if ($sharedObjs.Count) { "задет общий код: " + ($sharedObjs -join ', ') } else { 'общий код не задет' }) +
    $(if ($TestScope -eq 'changed' -and $frCommits.Count) { "; файлов после полного прогона $($frCommits[0].Substring(0, [Math]::Min(8, $frCommits[0].Length))), не покрытых другими прогонами и test: $($scopeFiles.Count)$(if ($frNotes.Count) { '; ' + ($frNotes -join '; ') })" } else { '' })
if ($SkipTests) { Step 'г. Тесты YaXUnit' $false 'пропущены (-SkipTests)' }
elseif ($NoBase) { Step 'г. Тесты YaXUnit' $false $NoBaseText }
elseif ($TestScope -eq 'changed' -and ($sharedObjs.Count -or -not $frCommits.Count -or $frErr.Count)) {
    Step 'г. Тесты YaXUnit' $false ("область changed не допускается: " + $(if ($frErr.Count) { 'отметка полного прогона не подтверждена: ' + ($frErr -join '; ') } elseif (-not $frCommits.Count) { 'нет -FullRunDone (отчёт полного прогона этой ветки)' } else { $sharedText + ' - нужен полный прогон -TestScope unit' }) + " (№160)")
}
else {
    $mask = if ($TestScope -eq 'unit') { 'Тест_Юнит_*.xml' } else { 'Тест_*.xml' }
    $mods = New-Object Collections.ArrayList
    Get-ChildItem (Join-Path $Worktree 'src\extensions\Buh42_CRM_Tests\CommonModules') -Filter $mask | ForEach-Object { [void]$mods.Add($_.BaseName) }
    if ($TestScope -eq 'changed') {
        # Свои тесты (изменённые модули тестов) и тесты мест, которые обращаются к изменённым объектам рабочего кода.
        $keep = @($mods | Where-Object { $m = $_; $mf = Join-Path $Worktree "src\extensions\Buh42_CRM_Tests\CommonModules\$m\Ext\Module.bsl"
            (@($scopeFiles) -match "Buh42_CRM_Tests/CommonModules/$([regex]::Escape($m))/").Count -gt 0 -or
            ((Test-Path -LiteralPath $mf) -and @($workObjs | Where-Object { Select-String -LiteralPath $mf -SimpleMatch -Quiet -Pattern ($_ + '.') }).Count -gt 0) })
        $mods.Clear(); foreach ($k in $keep) { [void]$mods.Add($k) }
    }
    $changedTests = @($changed | Where-Object { $_ -match 'Buh42_CRM_Tests/CommonModules/([^/]+)/' } | ForEach-Object { $Matches[1] } | Sort-Object -Unique)
    $excluded = New-Object Collections.ArrayList
    $rep = Join-Path $Work 'yax-report.xml'; $yaxLog = Join-Path $Work 'yax-log.txt'
    & $Ps32 -NoProfile -ExecutionPolicy Bypass -File (Join-Path $Tools 'tormozit.ps1') -Mode off | Out-Null
    try {
        for ($try = 1; $try -le 15 -and $mods.Count -gt 0; $try++) {
            Remove-Item $rep, $yaxLog -ErrorAction SilentlyContinue
            $cfg = @{ filter = @{ modules = @($mods) }; reportFormat = 'jUnit'; reportPath = $rep; closeAfterTests = $true; showReport = $false
                exitCode = (Join-Path $Work 'yax-exit.txt'); logging = @{ enable = (-not $env:BUH42_YAX_NOLOG); file = $yaxLog } } | ConvertTo-Json -Depth 5
            [IO.File]::WriteAllText((Join-Path $Work 'yax.json'), $cfg, $Utf8)
            $p = Start-Process -FilePath $V8 -ArgumentList @('ENTERPRISE', '/F', "`"$Ib`"", "/N`"$IbUser`"", '/DisableStartupDialogs', '/DisableStartupMessages', '/AllowExecuteScheduledJobs', '-Off',
                '/Out', "`"$(Join-Path $Work 'yax-out.log')`"", "/C`"RunUnitTests=$(Join-Path $Work 'yax.json')`"") -PassThru -WindowStyle Hidden
            if (-not $p.WaitForExit(3600000)) { Stop-Process -Id $p.Id -Force; break }
            if (Test-Path $rep) { break }
            $bad = @(Get-Content $yaxLog -Encoding UTF8 -ErrorAction SilentlyContinue | ForEach-Object {
                if ($_ -match 'Ошибка инициализации модуля: Buh42_CRM_Tests ОбщийМодуль\.([^.\s]+)\.Модуль') { $Matches[1] } } | Sort-Object -Unique)
            if ($bad.Count -eq 0) { break }
            foreach ($b in $bad) { [void]$mods.Remove($b); [void]$excluded.Add($b) }
        }
    } finally {
        & $Ps32 -NoProfile -ExecutionPolicy Bypass -File (Join-Path $Tools 'tormozit.ps1') -Mode on | Out-Null
    }
    $exclText = if ($excluded.Count) { "`nисключены (не инициализируются в локальной CRM): " + ($excluded -join ', ') } else { '' }
    $exclChanged = @($excluded | Where-Object { $changedTests -contains $_ })
    if (Test-Path $rep) {
        [xml]$yaxXml = Get-Content $rep -Raw -Encoding UTF8
        $suites = $yaxXml.SelectNodes("//*[local-name()='testsuite']")
        $t = ($suites | Measure-Object -Property tests -Sum).Sum
        $fl = ($suites | ForEach-Object { [int]$_.failures + [int]$_.errors } | Measure-Object -Sum).Sum
        # Упавшие тесты: «известные» (tools\yaxunit-known-failures.txt - падают в локальной CRM-копии прода на всех ветках,
        # в модулях, которые ветки не меняют) не блокируют; остальные - блокируют.
        $failed = @($yaxXml.SelectNodes("//*[local-name()='failure' or local-name()='error']") | ForEach-Object { [string]$_.ParentNode.name } | Sort-Object -Unique)
        $knownFile = Join-Path $Tools 'yaxunit-known-failures.txt'
        $knownFail = if (Test-Path $knownFile) { @(Get-Content $knownFile -Encoding UTF8 | Where-Object { $_ }) } else { @() }
        $fnodes = @($yaxXml.SelectNodes("//*[local-name()='failure' or local-name()='error']"))
        $script:FailureKeys = @($fnodes | ForEach-Object { Get-FailKey $_ } | Sort-Object -Unique)
        # Падения, которые есть и на чистой test (№163): тест засчитан, если все его падения там есть.
        $baseOnly = @($failed | Where-Object { $nm = $_; $BaseFail -and $knownFail -notcontains $nm -and
            -not @($fnodes | Where-Object { [string]$_.ParentNode.name -eq $nm -and -not $BaseFail.Contains((Get-FailKey $_)) }).Count })
        $newFail = @($failed | Where-Object { $knownFail -notcontains $_ -and $baseOnly -notcontains $_ })
        $script:AllFailures = $failed
        $fl = $newFail.Count
        $names = $newFail | Select-Object -First 30 | ForEach-Object { "  - $_" }
        Step 'г. Тесты YaXUnit' ($t -gt 0 -and $fl -eq 0 -and $exclChanged.Count -eq 0) ("область: $TestScope$(if ($TestScope -eq 'changed') { " (полный прогон: $($FullRunDone -join ', '); $sharedText; модули: $($mods -join ', '))" } else { "; $sharedText" }); модулей в прогоне: $($mods.Count), тестов: $t, упало новых: $fl, не подтверждено (падают в локальной копии прода во всех ветках, ждут базового прогона на test): $($failed.Count - $fl)" +
            $(if (@($failed | Where-Object { $knownFail -contains $_ }).Count) { "`n  не подтверждено: " + ((@($failed | Where-Object { $knownFail -contains $_ })) -join '; ') } else { '' }) +
            $(if ($baseOnly.Count) { "`n  падают и на чистой test ($BaseFailText): " + ($baseOnly -join '; ') } elseif ($CleanBaseReport -and -not $BaseFail) { "`n  чистая test не учтена: $BaseFailText" } else { '' }) +
            $exclText + $(if ($exclChanged.Count) { "`nисключены измененные в ветке: " + ($exclChanged -join ', ') } else { '' }) +
            $(if ($fl) { "`n" + ($names -join "`n") } else { '' }))
    } else { Step 'г. Тесты YaXUnit' $false ('отчета YaXUnit нет (тесты не запустились или не завершились)' + $exclText) }
}

}

# --- (д) запрещенное в диффе: данные клиентов, секреты, правки только пробелов и переводов строк, чужие файлы
$added = New-Object Collections.ArrayList   # (файл, строка, текст) - текст в отчет не пишется
$cur = ''; $ln = 0
foreach ($l in (Invoke-GitText @('diff', '-U0', '--no-color', '--ignore-cr-at-eol', $Base))) {   # №207: окончания строк не делают строку изменённой (их ловит шаг «д»)
    if ($l -match '^\+\+\+ b/(.*)$') { $cur = $Matches[1]; continue }
    if ($l -match '^@@ -\d+(?:,\d+)? \+(\d+)') { $ln = [int]$Matches[1]; continue }
    if ($l.StartsWith('+') -and -not $l.StartsWith('+++')) { [void]$added.Add(@($cur, $ln, $l.Substring(1))); $ln++ }
}
foreach ($f in (Invoke-GitText @('ls-files', '--others', '--exclude-standard'))) {
    $full = Join-Path $Worktree $f
    if ((Get-Item -LiteralPath $full).Length -gt 5MB) { continue }
    $i = 0; foreach ($l in [IO.File]::ReadAllLines($full)) { $i++; [void]$added.Add(@($f, $i, $l)) }
}
function Test-InnChecksum([string]$v) {
    $d = @($v.ToCharArray() | ForEach-Object { [int]::Parse([string]$_) })
    if ($d.Count -eq 10) {
        $k = 2, 4, 10, 3, 5, 9, 4, 6, 8; $c = 0; for ($i = 0; $i -lt 9; $i++) { $c += $k[$i] * $d[$i] }
        return ($c % 11 % 10) -eq $d[9]
    }
    $k1 = 7, 2, 4, 10, 3, 5, 9, 4, 6, 8; $k2 = 3, 7, 2, 4, 10, 3, 5, 9, 4, 6, 8; $c1 = 0; $c2 = 0
    for ($i = 0; $i -lt 10; $i++) { $c1 += $k1[$i] * $d[$i] }
    for ($i = 0; $i -lt 11; $i++) { $c2 += $k2[$i] * $d[$i] }
    return (($c1 % 11 % 10) -eq $d[10]) -and (($c2 % 11 % 10) -eq $d[11])
}
$hashFile = Join-Path $Tools 'prod-names.sha256'   # SHA-256 имен баз прода (сами имена не хранятся)
$prodHashes = @{}; if (Test-Path $hashFile) { Get-Content $hashFile | ForEach-Object { $prodHashes[$_.Trim()] = 1 } }
$rules = @(
    @{ N = 'пароль/токен/секрет со значением'; R = '(?i)(парол|password|passwd|token|токен|secret|секрет|apikey|api_key|bearer)\w*\s*[:=]\s*["''][^"''\s]{6,}' },
    @{ N = 'заголовок авторизации'; R = '(?i)authorization["'']?\s*[:,=]\s*["''](basic|bearer)\s+[A-Za-z0-9+/=._-]{8,}' },
    @{ N = 'строка соединения'; R = '(?i)(Srvr\s*=|Ref\s*=|Usr\s*=\s*"?[^";]+;\s*Pwd\s*=)' },
    @{ N = 'адрес прода'; R = '(?i)https?://[^\s"''<>]*(42clouds|buh42)\.[a-z]+' }
)
$hits = New-Object Collections.ArrayList
foreach ($a in $added) {
    $text = $a[2]
    # Рабочий код (не расширение тестов) не знает о тестах и не выполняет код строкой (журнал процесса №83): ссылка на
    # тестовые модули и отключение проверки Вычислить/Выполнить или безопасного режима - только с согласия пользователя.
    if ($a[0] -notlike 'src/extensions/Buh42_CRM_Tests/*') {
        if ($text -match '(ТестыMCP|Тест_Юнит_\w+|Эмулятор_\w+|ЮТест|ЮТ_\w+|Мокито)') { [void]$hits.Add("  - $($a[0]):$($a[1]) ссылка на тестовый модуль в рабочем коде") }
        if ($text -match 'BSLLS:(ExecuteExternalCode|DisableSafeMode)-off') { [void]$hits.Add("  - $($a[0]):$($a[1]) отключена проверка $($Matches[1]) (нужно согласие пользователя)") }
    }
    if ($a[0] -like 'src/extensions/Buh42_CRM_Tests/*' -and $text -match 'synthetic') { continue }   # синтетика тестов
    foreach ($r in $rules) { if ($text -match $r.R) { [void]$hits.Add("  - $($a[0]):$($a[1]) $($r.N)") } }
    # ИНН - 10 или 12 цифр (не внутри шестнадцатеричных строк и UUID) с верной контрольной суммой: синтетические
    # значения тестов ее обычно не проходят. КПП (9 цифр) без ИНН клиента не определяет - не проверяется.
    foreach ($mm in [regex]::Matches($text, '(?<![0-9A-Fa-f-])(\d{12}|\d{10})(?![0-9A-Fa-f-])')) {
        if (Test-InnChecksum $mm.Value) { [void]$hits.Add("  - $($a[0]):$($a[1]) ИНН (контрольная сумма верна)") }
    }
    if ($prodHashes.Count) {
        foreach ($tok in ([regex]::Matches($text, '[A-Za-z0-9_\-]{4,}') | ForEach-Object { $_.Value.ToLower() })) {
            $h = ([BitConverter]::ToString($sha.ComputeHash($Utf8.GetBytes($tok))) -replace '-').ToLower()
            if ($prodHashes.ContainsKey($h)) { [void]$hits.Add("  - $($a[0]):$($a[1]) имя базы прода") }
        }
    }
}
# Файлы, где изменились только пробелы или переводы строк, и файлы вне src (чужие).
$wsOnly = @()
foreach ($f in (Invoke-GitText @('diff', '--name-only', $Base))) {
    $real = Invoke-GitText @('diff', '--ignore-all-space', '--ignore-cr-at-eol', '--ignore-blank-lines', '--name-only', $Base, '--', $f)
    if (-not $real) { $wsOnly += "  - $f" }
}
$eol = @()
foreach ($f in (Invoke-GitText @('diff', '--name-only', $Base))) {
    $n1 = @(Invoke-GitText @('diff', '--numstat', $Base, '--', $f)) -join ''; $n2 = @(Invoke-GitText @('diff', '--numstat', '--ignore-cr-at-eol', $Base, '--', $f)) -join ''
    if ($n1 -ne $n2) { $eol += "  - $f (меняются переводы строк)" }
}
# Новые файлы (в диффе и неотслеживаемые) - без одиночных LF: формат файлов репозитория - CRLF (ревью !162, 22.12;
# сравнение с базой выше новый файл не ловит).
$newFiles = @(Invoke-GitText @('diff', '--name-only', '--diff-filter=A', $Base)) + @(Invoke-GitText @('ls-files', '--others', '--exclude-standard'))
foreach ($f in ($newFiles | Where-Object { $_ -match '\.(bsl|xml)$' })) {
    $full = Join-Path $Worktree $f; if (-not (Test-Path -LiteralPath $full)) { continue }
    $bytes = [IO.File]::ReadAllBytes($full); $lf = 0
    for ($i = 0; $i -lt $bytes.Length; $i++) { if ($bytes[$i] -eq 10 -and ($i -eq 0 -or $bytes[$i - 1] -ne 13)) { $lf++ } }
    if ($lf) { $eol += "  - $f (новый файл: строк с LF без CR - $lf)" }
}
$foreign = @($changed | Where-Object { $_ -notlike 'src/*' } | ForEach-Object { "  - $_" })
$dOk = $hits.Count -eq 0 -and $wsOnly.Count -eq 0 -and $eol.Count -eq 0 -and $foreign.Count -eq 0
$dText = "данные клиентов и секреты: $($hits.Count); только пробелы/переводы строк: $($wsOnly.Count); смена переводов строк: $($eol.Count); файлы вне src: $($foreign.Count)" +
    $(if (-not $prodHashes.Count) { '; список имен баз прода не задан (prod-names.sha256)' } else { '' })
$all = @($hits) + $wsOnly + $eol + $foreign
if ($all.Count) { $dText += "`n" + (($all | Select-Object -First 40) -join "`n") }
Step 'д. Запрещенное в диффе' $dOk $dText

# --- (д2) оформление добавленных строк .bsl (внешнее ревью !198 и !162, 21-23.12; журнал процесса): строка не длиннее
# 120 знаков (табуляция - 4), без «ё» (кроме старого текста в тесте, №134), псевдоним запроса и имя переменной не из одной буквы, результат запроса
# не выгружается цепочкой Выполнить().Выгрузить()/Выбрать() - сначала проверка Пустой(); текст с переменной - СтрШаблон;
# литералы не склеиваются; решение не принимается сравнением со строкой (№131); запуск клиента 1С - с -Off (№136).
# Текст строк в отчет не пишется.
# <д6-ложные-начало>
# №200: признаки ложных предупреждений д2а и д6 (разбор 8 запросов 26.12). Каждая функция отвечает «да, не предупреждать».
# Числовое имя: начинается с безопасного корня или кончается им (ОбщаяСумма); короткие счётчики - только целым словом.
$d6Num = '(Сумм|Количеств|Итог|Сч[её]тчик|Индекс|Размер|Длин|Смещени|Остат|Лимит|Порог|Процент|Ширин|Высот|Секунд|Минут)'
$d6NumWord = '^(Сч|Инд|Поз|Н|К|Кол|Шаг|Всего|Позиция|Номер|НомерСтроки|Сдвиг)$'
$d6Cache = @{}
function Read-D6Lines([string]$rel) {
    if (-not $d6Cache.ContainsKey($rel)) { $fp = Join-Path $Worktree $rel; $d6Cache[$rel] = if (Test-Path -LiteralPath $fp) { [IO.File]::ReadAllLines($fp) } else { @() } }
    return , $d6Cache[$rel]
}
function Test-D6NumPlus([string]$code) {
    # «+» сложение чисел: у каждого «+» хотя бы один операнд - числовое имя (Сумма, Количество, Индекс...) или числовая функция.
    $ms = [regex]::Matches($code, '([\wА-Яа-яЁё.]+(\([^()]*\))?)\s*\+\s*([\wА-Яа-яЁё.]+(\([^()]*\))?)')
    if (-not $ms.Count) { return $false }
    foreach ($m in $ms) {
        $l = $m.Groups[1].Value; $r = $m.Groups[3].Value
        $isNum = { param($t) $tail = ($t -replace '\(.*$', '').Split('.')[-1]
            $tail -match "^$d6Num" -or $tail -match "$d6Num(а|ы|ов|ей|и|е|я)?$" -or $tail -match $d6NumWord -or
                $t -match '^(СтрДлина|Число|Макс|Мин|Окр|Цел|Год|Месяц|День|Час|Минута|Секунда|СтрЧислоВхождений|СтрНайти)\s*\(' -or $t -match '\.Количество\s*\(' }
        if (-not ((& $isNum $l) -or (& $isNum $r))) { return $false }
    }
    return $true
}
function Test-D6FullSentences([string]$text) {
    # НСтр аргументом СтрШаблон - готовое предложение (кончается . ! ?): одно предложение из кусков не собирается.
    $ns = @([regex]::Matches($text, 'НСтр\s*\(\s*"ru\s*=\s*''([^'']*)''') | ForEach-Object { $_.Groups[1].Value })
    if ($text -match 'СтрШаблон\s*\(\s*НСтр\s*\(') { $ns = @($ns | Select-Object -Skip 1) }
    return ($ns.Count -gt 0 -and @($ns | Where-Object { $_.TrimEnd() -notmatch '[.!?]$' }).Count -eq 0)
}
function Test-D6PosGuard([string[]]$ls, [int]$ln, [string]$pos) {
    # Позиция СтрНайти уже ограничена условием рядом (строка вызова и 6 строк выше): Если/?(/Пока с её именем и сравнением.
    $v = [regex]::Match($pos, '[A-Za-zА-Яа-яЁё_][\wА-Яа-яЁё]*').Value; if (-not $v) { return $false }
    $vr = "(?<![\wА-Яа-яЁё.])$([regex]::Escape($v))(?![\wА-Яа-яЁё])"
    for ($k = [Math]::Max(0, $ln - 7); $k -le [Math]::Min($ls.Count - 1, $ln - 1); $k++) {
        $t = $ls[$k] -replace '"[^"]*"', '""' -replace '//.*$', ''
        if ($t -match '(Если|ИначеЕсли|Пока|\?\s*\()' -and $t -match $vr -and $t -match '(<=|>=|<>|<|>)') { return $true } }
    return $false
}
function Test-D6CreatedObj([string[]]$ls, [int]$ln) {
    # ПолучитьОбъект() у ссылки, которую тест создал сам: в том же методе выше переменная присвоена из Создать...() или <Объект>.Ссылка.
    if ($ln -lt 1 -or $ln -gt $ls.Count) { return $false }
    $m = [regex]::Match($ls[$ln - 1], '([\wА-Яа-яЁё]+)\.ПолучитьОбъект\s*\('); if (-not $m.Success) { return $false }
    $v = [regex]::Escape($m.Groups[1].Value)
    for ($k = $ln - 2; $k -ge 0 -and $ls[$k] -notmatch '^\s*(Асинх\s+)?(Процедура|Функция)\s'; $k--) {
        if ($ls[$k] -match "^\s*$v\s*=\s*[^;]*(Создать[\wА-Яа-яЁё]*\s*\(|\.Ссылка\s*;)") { return $true } }
    return $false
}
function Test-D6SessionFilter([string[]]$ls, [int]$ln) {
    # Выгрузка журнала с отбором по своему сеансу (строка вызова и 15 строк выше): чужие записи не засчитываются.
    for ($k = [Math]::Max(0, $ln - 16); $k -le [Math]::Min($ls.Count - 1, $ln - 1); $k++) {
        if ($ls[$k] -notmatch '^\s*//' -and $ls[$k] -match '(Сеанс\w*\s*=|"Сеанс"|НомерСеансаИнформационнойБазы\s*\()') { return $true } }
    return $false
}
function Test-D6ConsumerNamed([string[]]$desc, [string]$name) {
    # Новая экспортная без вызова: описание называет метод в строке с запросом, который начнёт его вызывать (!N или «следующий запрос/итерация»).
    return @($desc | Where-Object { $_ -match "(?<![\wА-Яа-яЁё])$([regex]::Escape($name))(?![\wА-Яа-яЁё])" -and
        $_ -match '(?i)(![0-9]+|следующ\w*\s+(запрос|итераци))' }).Count -gt 0
}
# <д6-ложные-конец>
# <д6-202-начало>
# №202 (проверка !247): попутная правка без теста или ручного случая (раздел «Попутно» или строка карты правок со словом
# «попутно»; названный Тест_… ищется в тестовом расширении); раздел «Проверки» нет, строка проверки без хеша или код (src/)
# менялся после её коммита (после переноса ветки проверку повторить); параметры &НаСервереБезКонтекста без Знач.
function Get-D6DescWarn([string[]]$dl) {
    $w = New-Object Collections.ArrayList; $sec = ''; $n = 0; $hasChecks = $false
    $hexRx = '(?<![0-9a-fA-F])(?=[0-9]*[a-f])[0-9a-f]{7,40}(?![0-9a-fA-F])'   # хотя бы одна буква: число из цифр - не хеш
    foreach ($x in $dl) { $n++
        if ($x -match '^\s*#{1,6}\s*(.+)$' -or $x -match '^\s*\*\*([^*]+)\*\*\s*:?\s*$') { $sec = $Matches[1].Trim(); if ($sec -match '(?i)^проверк') { $hasChecks = $true }; continue }
        if ($x -notmatch '^\s*([-*]|\d+[.)]|\|)\s*\S' -or $x -match '^\s*\|\s*-{3}') { continue }
        $q = $x.Trim(); if ($q.Length -gt 80) { $q = $q.Substring(0, 80) + '…' }
        if ($sec -match '(?i)^попутно' -or $x -match '(?i)(?<![\wА-Яа-яЁё])попутн') {
            $tn = @([regex]::Matches($x, 'Тест_[\wА-Яа-яЁё]+') | ForEach-Object { $_.Value })
            if ($x -notmatch '(?i)(Тест_\S|вручную\s*:)') { [void]$w.Add("  - описание, строка ${n}: «$q» - попутная правка без теста или ручного случая («Тест_<имя>» или «вручную: …», №202)") }
            foreach ($t in $tn) { if (-not @(& git -c core.quotepath=off -C $Worktree grep -l -w -F -e $t -- 'src/extensions/Buh42_CRM_Tests/' 2>$null).Count) {
                [void]$w.Add("  - описание, строка ${n}: тест $t не найден в тестовом расширении (№202)") } }
        }
        # №208 (!246): «как до правки» - тестом, а не ссылкой на старое поведение
        if ($x -match '(?i)как\s+(до\s+правки|раньше|прежде)|поведение\s+не\s+меня|не\s+изменил(ось|ся|ись)' -and $x -notmatch 'Тест_\S') {
            [void]$w.Add("  - описание, строка ${n}: «$q» - «как до правки» без теста, который это проверяет (Тест_…, №208)") }
        # №208: «автотестом не покрыть» - сначала поиск подмены &Вместо в тестовом расширении
        if ($x -match '(?i)автотест\w*\s+не\b|не\s+покрыт\w*\s+автотест|без\s+автотест|автотест\w*\s+невозможн') {
            $sub = @(@([regex]::Matches($x, '(?<![\wА-Яа-яЁё])[А-ЯЁA-Z][\wА-Яа-яЁё]*[А-ЯЁA-Z][\wА-Яа-яЁё]*') | ForEach-Object { $_.Value } | Sort-Object -Unique) | Where-Object {
                # без кавычек в аргументе git: Windows PowerShell 5.1 портит вложенные кавычки у внешней команды
                $sn = $_; @(& git -c core.quotepath=off -C $Worktree grep -h -F -e $sn -- 'src/extensions/Buh42_CRM_Tests/' 2>$null | Where-Object { $_ -match ('&Вместо\s*\(\s*"' + [regex]::Escape($sn) + '"\s*\)') }).Count })
            $msg = if ($sub.Count) { "подмена &Вместо уже есть для: $($sub -join ', ') - автотест возможен" } else { 'можно ли подменить внешний вызов через &Вместо в тестовом расширении?' }
            [void]$w.Add("  - описание, строка ${n}: «$q» - «автотестом не покрыть»: $msg (№208)") }
        # №208: число записей - с датой замера
        if ($x -match '(?i)\d+\s+(записей|записи|запись|баз|организаци)' -and $x -notmatch '(?i)тест' -and $x -notmatch '(?<![\d.])(0[1-9]|[12]\d|3[01])\.(0[1-9]|1[0-2])(\.(\d{4}|\d{2}))?(?![\d.])') {
            [void]$w.Add("  - описание, строка ${n}: «$q» - число записей без даты замера (ДД.ММ, №208)") }
        if ($sec -match '(?i)^проверк' -and $x -match '(?i)(порч|покрыт|прогон|стенд|BSL|YaXUnit|check-before-commit)') {
            $hm = @([regex]::Matches($x, $hexRx) | ForEach-Object { $_.Value })
            if (-not $hm.Count) { [void]$w.Add("  - описание, строка ${n}: «$q» - проверка без короткого хеша коммита, на котором снята (№202)"); continue }
            $fresh = $false
            foreach ($h in $hm) {
                if ($StateHash -and $StateHash.StartsWith($h)) { $fresh = $true; continue }
                & git -C $Worktree cat-file -e "$h^{commit}" 2>$null; if ($LASTEXITCODE -ne 0) { continue }
                & git -C $Worktree diff --quiet $h -- 'src/' 2>$null; if ($LASTEXITCODE -eq 0) { $fresh = $true } }
            if (-not $fresh) { [void]$w.Add("  - описание, строка ${n}: «$q» - код (src/) менялся после коммита проверки или коммита нет в копии: повторить проверку на текущем коде (№202)") }
        }
    }
    if ($dl.Count -and -not $hasChecks) { [void]$w.Add("  - описание: нет раздела «Проверки» (машинные проверки с коротким хешем коммита, №202)") }
    return , $w
}
function Test-D6Znach([string[]]$ls, [int]$ln) {
    # заголовок метода на строке $ln с &НаСервереБезКонтекста строкой выше: параметры без Знач
    if ($ln -lt 2 -or $ln -gt $ls.Count -or $ls[$ln - 1] -notmatch '^\s*(Процедура|Функция)\s+[\wА-Яа-яЁё]+\s*\(([^)]*)\)') { return '' }
    $prm = $Matches[2]; $k = $ln - 2; $isNbk = $false
    while ($k -ge 0 -and $ls[$k] -match '^\s*&') { if ($ls[$k] -match '^\s*&НаСервереБезКонтекста') { $isNbk = $true }; $k-- }
    if (-not $isNbk) { return '' }
    $no = @(@($prm -split ',') | ForEach-Object { $_.Trim() } | Where-Object { $_ -and $_ -notmatch '^Знач\s' } | ForEach-Object { ($_ -replace '=.*$', '').Trim() })
    return ($no -join ', ')
}
# №208 (!246: «Мониторинг сервиса» через ПолучитьБазыПоОперации не назван): места вызова задетого экспортного метода рабочего
# кода из других модулей - имя вызывающего метода или его модуля должно быть в описании, иначе предупреждение (до 15 строк).
function Get-D6CallerWarn([string]$wt, $rows, [string]$desc) {
    $w = New-Object Collections.ArrayList
    foreach ($r in @($rows | Where-Object { $_.Signs -match 'экспорт' -and $_.File -notlike 'src/extensions/Buh42_CRM_Tests/*' -and $_.File -notlike 'src/extensions/YAXUNIT/*' })) {
        if ($desc -notmatch ('(?<![\wА-Яа-яЁё])' + [regex]::Escape($r.Name) + '(?![\wА-Яа-яЁё])')) { continue }   # метод не назван - не изменённый отбор описания
        foreach ($g in @(& git -c core.quotepath=off -C $wt grep -n -w -F --untracked -e $r.Name -- 'src/*.bsl' ':!src/extensions/Buh42_CRM_Tests/' ':!src/extensions/YAXUNIT/' 2>$null)) {
            if ($w.Count -ge 15) { break }
            if ("$g" -notmatch '^(.+?):(\d+):(.*)$') { continue }
            $gf = $Matches[1]; $gn = [int]$Matches[2]; $gt = $Matches[3]
            if ($gf -eq $r.File -or $gt -match '^\s*(//|(Процедура|Функция)\s)' -or $gt -notmatch ([regex]::Escape($r.Name) + '\s*\(')) { continue }
            $gl = [IO.File]::ReadAllLines((Join-Path $wt $gf)); $k = $gn - 1; while ($k -ge 0 -and $gl[$k] -notmatch '^\s*(Процедура|Функция)\s+([\wА-Яа-яЁё]+)') { $k-- }
            $cm = if ($k -ge 0) { $Matches[2] } else { '' }
            $obj = (($gf -split '/') | Where-Object { $_ -notin @('src', 'configuration', 'extensions', 'Ext', 'CommonModules', 'Catalogs', 'Documents', 'DataProcessors', 'Reports', 'InformationRegisters', 'Forms', 'Form') -and $_ -notmatch '\.bsl$' } | Select-Object -Last 1)
            if (($cm -and $desc -match [regex]::Escape($cm)) -or ($obj -and $desc -match [regex]::Escape($obj))) { continue }
            [void]$w.Add("  - описание: $($r.Name) вызывается из ${gf}:$gn ($cm) - этого места нет в описании: поведение там меняется? (№208)")
        }
    }
    return , $w
}
# <д6-202-конец>
$style = New-Object Collections.ArrayList
$plusWarn = New-Object Collections.ArrayList
# «ё» в строке (теста или рабочего кода) допустима только внутри литералов и только в словах, которые уже есть в рабочем
# коде базовой ветки (src вне Buh42_CRM_Tests): старые тексты уже на проде, менять их вне задачи нельзя (№134, №158). Пометке не верим -
# совпадение проверяется по $Base; литерал короче 6 знаков или «ё» вне литерала - нарушение.
$yoBase = New-Object 'Collections.Generic.Dictionary[string,bool]'   # регистр учитывается
# Слово с «ё» допустимо, если оно (с учётом регистра) уже есть в рабочем коде базовой ветки: старый текст мог быть
# разбит на части иначе, получить «%1» или стать одним литералом (№158, детализация Claude 25.12).
function Test-YoFromBase([string]$file, [string]$text) {
    if (($text -replace '"[^"]*"', '""') -cmatch '[ёЁ]') { return $false }   # «ё» вне литерала, в том числе в комментарии
    foreach ($m in [regex]::Matches($text, '"([^"]*)"')) {
        foreach ($w in [regex]::Matches($m.Groups[1].Value, '[А-Яа-яЁё]*[ёЁ][А-Яа-яЁё]*')) {
            $word = $w.Value
            if (-not $yoBase.ContainsKey($word)) {
                & git -c core.quotepath=off -C $Worktree grep -q -w -F -e $word $Base -- 'src/*.bsl' ':!src/extensions/Buh42_CRM_Tests/' 2>$null
                $yoBase[$word] = ($LASTEXITCODE -eq 0)
            }
            if (-not $yoBase[$word]) { return $false }
        }
    }
    return $true
}
# Операторы BSL (№179): строки склеиваются до «;» или ключевого слова (Тогда, Цикл, Иначе, Попытка, Исключение, Конец…);
# литералы (и многострочные «|») заменены на "", комментарии убраны. Проверки ниже смотрят оператор, а не строку, -
# иначе пропускают вызовы с аргументами на строках-продолжениях (д7 в !223, д6 «НСтр в СтрШаблон»).
function Get-BslStatements([string[]]$L) {
    $res = New-Object Collections.ArrayList; $buf = New-Object Text.StringBuilder; $st0 = -1; $inStr = $false
    for ($k = 0; $k -lt $L.Count; $k++) {
        $line = $L[$k]; $c = New-Object Text.StringBuilder; $i = 0
        if ($inStr) { $j = $line.IndexOf('"'); if ($j -lt 0) { continue } ; $i = $j + 1; $inStr = $false }
        while ($i -lt $line.Length) {
            $ch = $line[$i]
            if ($ch -eq '"') { $j = $line.IndexOf('"', $i + 1); while ($j -ge 0 -and $j + 1 -lt $line.Length -and $line[$j + 1] -eq '"') { $j = $line.IndexOf('"', $j + 2) }
                [void]$c.Append('""'); if ($j -lt 0) { $inStr = $true; break }; $i = $j + 1; continue }
            if ($ch -eq '/' -and $i + 1 -lt $line.Length -and $line[$i + 1] -eq '/') { break }
            [void]$c.Append($ch); $i++
        }
        $code = $c.ToString()
        if (-not $code.Trim()) { continue }
        if ($st0 -lt 0) { $st0 = $k }
        [void]$buf.Append(' ').Append($code)
        if (-not $inStr -and ($code -match ';\s*$' -or $code -match '(?<![\wА-Яа-яЁё])(Тогда|Цикл|Иначе|Попытка|Исключение|Конец\w*)\s*$' -or
                $code -match '^\s*(&|#)' -or $code -match '^\s*(Асинх\s+)?(Функция|Процедура)\s.*\)\s*(Экспорт)?\s*$')) {
            [void]$res.Add([pscustomobject]@{ Start = $st0; End = $k; Code = $buf.ToString() }); [void]$buf.Clear(); $st0 = -1 }
    }
    if ($st0 -ge 0) { [void]$res.Add([pscustomobject]@{ Start = $st0; End = $L.Count - 1; Code = $buf.ToString() }) }
    return $res
}
# Аргументы первого вызова $fn в тексте (скобки учитываются, литералы уже "").
function Get-CallArgs([string]$code, [string]$fn) {
    $m = [regex]::Match($code, "(?<![\wА-Яа-яЁё.])$fn\s*\("); if (-not $m.Success) { return @() }
    $dep = 0; $ca = @(''); foreach ($ch in $code.Substring($m.Index + $m.Length).ToCharArray()) {
        if ($ch -eq '(') { $dep++ } elseif ($ch -eq ')') { if ($dep -eq 0) { break }; $dep-- } elseif ($ch -eq ',' -and $dep -eq 0) { $ca += ''; continue }
        $ca[-1] += $ch }
    return $ca
}
# Многострочные операторы, задетые диффом (одно­строчные проверяются построчно выше и ниже).
$multiStmts = New-Object Collections.ArrayList
$addedByFile = @{}
foreach ($a in $added) { if ($a[0] -like 'src/*.bsl' -and $a[0] -notlike 'src/extensions/YAXUNIT/*') {
    if (-not $addedByFile.ContainsKey($a[0])) { $addedByFile[$a[0]] = New-Object 'Collections.Generic.HashSet[int]' }; [void]$addedByFile[$a[0]].Add([int]$a[1] - 1) } }
foreach ($f in $addedByFile.Keys) {
    $full = Join-Path $Worktree $f; if (-not (Test-Path -LiteralPath $full)) { continue }
    foreach ($s in (Get-BslStatements ([IO.File]::ReadAllLines($full)))) {
        if ($s.End -eq $s.Start) { continue }
        $hit = $false; for ($k = $s.Start; $k -le $s.End; $k++) { if ($addedByFile[$f].Contains($k)) { $hit = $true; break } }
        if ($hit) { [void]$multiStmts.Add([pscustomobject]@{ File = $f; Start = $s.Start + 1; End = $s.End + 1; Code = $s.Code }) }
    }
}
$longNstr = New-Object Collections.ArrayList; $stmtWarn = New-Object Collections.ArrayList; $stmtD8 = New-Object Collections.ArrayList
foreach ($a in $added) {
    if ($a[0] -notlike '*.bsl') { continue }
    $text = $a[2].TrimEnd("`r"); $where = "  - $($a[0]):$($a[1])"
    $wide = $text.Replace("`t", '    ')
    if ($wide.Length -gt 120) {
        # Исключение (№178, правило 17а): единственный литерал строки - аргумент одного НСтр, и сам вызов НСтр с отступом
        # не помещается в 120 знаков - короче законно не написать (перенос «|» меняет текст, несколько НСтр и «+» запрещены).
        # Если длинной строку делает код вокруг НСтр, его можно перенести - блок остаётся.
        $nm = [regex]::Match($wide, 'НСтр\s*\(\s*"(?:[^"]|"")*"\s*\)')
        $indent = $wide.Length - $wide.TrimStart().Length
        $onlyNstr = $nm.Success -and ($wide.Remove($nm.Index, $nm.Length) -replace '//.*$', '') -notmatch '"'
        if ($onlyNstr -and $indent + $nm.Length + 2 -gt 120) { [void]$longNstr.Add("$where длиннее 120 знаков: один НСтр, короче не записать (17а)") }
        else { [void]$style.Add("$where длиннее 120 знаков$(if ($onlyNstr) { ' (НСтр помещается отдельной строкой - перенести код вокруг)' })") }
    }
    if ($text -cmatch '[ёЁ]' -and -not (Test-YoFromBase $a[0] $text)) { [void]$style.Add("$where буква «ё»") }
    # Псевдоним: только КАК прописными и не в строке комментария («как в ...» в тексте - не псевдоним).
    if ($text -notmatch '^\s*//' -and $text -cmatch '(?<![\wА-Яа-яЁё])КАК\s+[A-Za-zА-Яа-яЁё]\d?(?=[\s,;)"]|$)') { [void]$style.Add("$where однобуквенный псевдоним в запросе") }
    if ($text -match '^\s*[A-Za-zА-Яа-яЁё]\d?\s*=(?!=)' -or $text -match '(?i)^\s*Для\s+Каждого\s+[A-Za-zА-Яа-яЁё]\d?\s+Из\b') {
        [void]$style.Add("$where однобуквенное имя переменной")
    }
    # НСтр - один литерал: склейка внутри НСтр ломает перевод (ревью !162 22.12, !198 23.12). Длинный текст -
    # СтрШаблон с параметром или перенос внутри литерала не делать, а разбить на НСтр-шаблон и подстановки.
    if ($text -match 'НСтр\(\s*"[^"]*"\s*(\+|$)') { [void]$style.Add("$where склейка строк внутри НСтр") }
    # Текст с переменной - через СтрШаблон, а не склейкой (замечание пользователя 23.12, !198). Строки комментариев
    # и текста запроса (|) не проверяются.
    if ($text -notmatch '^\s*(//|\|)' -and ($text -match '"[^"]*"\s*\+\s*[^\s"]' -or $text -match '[\wА-Яа-яЁё)\]]\s*\+\s*"')) {
        [void]$style.Add("$where склейка текста с переменной (нужен СтрШаблон)")
    }
    # Склейка литералов тоже запрещена (замечание пользователя 24.12, !222; журнал процесса №131): длинный текст -
    # СтрШаблон("%1 %2", ...) или одна длинная строка, список - массив и СтрСоединить.
    if ($text -notmatch '^\s*(//|\|)' -and ($text -match '"\s*\+\s*"' -or $text -match '^\s*\+\s*"' -or $text -match '"\s*\+\s*$')) {
        [void]$style.Add("$where склейка литералов через «+»")
    }
    # Склейка без кавычки рядом с «+» (замечание из !223, 24.12): строки и комментарий убираются, затем «+» вплотную
    # к вызову строковой функции (до или после) - ошибка; прочий «+» между именами - предупреждение для ревью (сложение чисел
    # от склейки без типов не отличить), сложение с числовым литералом не выдается.
    $code = ($text -replace '"[^"]*"', '""') -replace '//.*$', ''
    if ($code -notmatch '^\s*\|' -and $code -match '\+') {
        $fn = '(НСтр|СтрШаблон|СтрСоединить|Формат|Строка|СокрЛП|СокрЛ|СокрП|ВРег|НРег|ТРег|Лев|Прав|Сред|СтрЗаменить)'
        if ($code -match ('\+\s*(\?\(\s*)?(?<![\wА-Яа-яЁё.])' + $fn + '\s*\(') -or
            $code -match ('(?<![\wА-Яа-яЁё.])' + $fn + '\s*\([^()]*(\([^()]*\)[^()]*)*\)\s*\+')) {
            [void]$style.Add("$where склейка строки через «+» рядом со строковой функцией")
        } elseif ($code -match '[\wА-Яа-яЁё)\]]\s*\+\s*[\wА-Яа-яЁё(?]' -and $code -notmatch '(\+\s*\d)|(\d\s*\+)' -and -not (Test-D6NumPlus $code)) {
            [void]$plusWarn.Add("$where «+» между значениями: склейка или сложение чисел")
        }
    }
    # Решение по строке (журнал процесса №131): сравнение с литералом - признак текста-кода. Закрытый набор - булево
    # (2 варианта) или перечисление; текст из НСтр не сравнивается. Литерал внешнего формата (поле JSON, параметр
    # HTTP) помечается в той же строке комментарием «// внешний формат: <что>».
    if ($text -notmatch '^\s*(//|\|)' -and $text -notmatch '//\s*внешний формат' -and
        ($text -match '<>\s*"[^"]+"' -or $text -match '"[^"]+"\s*(<>|=)\s*[\wА-Яа-яЁё]' -or
         ($text -match '(?i)(^\s*(Если|ИначеЕсли|Пока)\b|\bТогда\s*$|\b(И|Или)\b|\?\()' -and $text -match '[^<>]=\s*"[^"]+"'))) {
        [void]$style.Add("$where сравнение со строкой (булево, перечисление или пометка «внешний формат»)")
    }
    if ($text -match 'Выполнить\(\)\s*\.\s*(Выгрузить|Выбрать)\(') { [void]$style.Add("$where результат запроса без проверки Пустой()") }
    # Права (внешнее ревью !214 23.12): метод формы доступен клиенту, привилегированное чтение - в модуле менеджера.
    if ($a[0] -match '/Forms/' -and $text -match '^\s*УстановитьПривилегированныйРежим\(\s*Истина') { [void]$style.Add("$where привилегированный режим в модуле формы") }
    # Все поля в запросе (там же читался пароль): строка текста запроса «| *» или «| Таблица.*».
    if ($text -match '(\||ВЫБРАТЬ[^|]*)\s*([\wА-Яа-яЁё]+\.)?\*\s*,?\s*"?;?\s*$' -and $text -notmatch '^\s*//') { [void]$style.Add("$where выбор всех полей (*) в запросе") }
}
# Клиент 1С, запущенный из кода (тест сам открывает дочерний сеанс), не наследует ключ /AllowExecuteScheduledJobs -Off
# у родителя: без ключа регламентные задания тестовой базы могут отправить настоящие письма (№136, мера по !214).
# Новая строка с запуском клиента - файл целиком должен содержать «/AllowExecuteScheduledJobs -Off».
$launchFiles = @($added | Where-Object { $_[0] -like '*.bsl' -and $_[2] -notmatch '^\s*//' -and
        $_[2] -match '(?<![\wА-Яа-яЁё.])(ЗапуститьСистему|ЗапуститьПриложение|НачатьЗапускПриложения|ЗапуститьПриложениеАсинх|КомандаСистемы)\s*\(|1cv8|"\s*ENTERPRISE\b' } |
    ForEach-Object { $_[0] } | Sort-Object -Unique)
foreach ($f in $launchFiles) {
    $full = Join-Path $Worktree $f
    if ((Test-Path -LiteralPath $full) -and ([IO.File]::ReadAllText($full) -notmatch '/AllowExecuteScheduledJobs\s+-Off')) {
        [void]$style.Add("  - $f запуск клиента 1С без «/AllowExecuteScheduledJobs -Off»")
    }
}
# Те же проверки по многострочным операторам (№179).
$warn6Pre = @()
foreach ($s in $multiStmts) {
    $where = "  - $($s.File):$($s.Start) (оператор строк $($s.Start)-$($s.End))"; $c = $s.Code
    # Уже найденное построчно в одной из строк оператора второй раз не пишется.
    $lineHits = @(@($style) + @($warn6Pre) + @($plusWarn) | Where-Object { $_ -match "^  - $([regex]::Escape($s.File)):(\d+) " -and [int]$Matches[1] -ge $s.Start -and [int]$Matches[1] -le $s.End })
    $seen = { param($msg) @($lineHits | Where-Object { $_ -like "*$msg*" }).Count -gt 0 }
    if ($c -match '""\s*\+\s*[^\s"]' -or $c -match '[\wА-Яа-яЁё)\]]\s*\+\s*""') { if (-not (& $seen 'склейка текста с переменной')) { [void]$style.Add("$where склейка текста с переменной (нужен СтрШаблон)") } }
    if ($c -match '""\s*\+\s*""' -and -not (& $seen 'склейка литералов')) { [void]$style.Add("$where склейка литералов через «+»") }
    $sa = @(Get-CallArgs $c 'СтрШаблон'); if ($s.File -notlike 'src/extensions/Buh42_CRM_Tests/*' -and -not (Test-D6FullSentences $c) -and @($sa | Select-Object -Skip 1 | Where-Object { $_ -match 'НСтр\s*\(' }).Count) { [void]$stmtWarn.Add("$where НСтр аргументом СтрШаблон: одно предложение собрано из нескольких НСтр? (№171)") }
    $fa = @(Get-CallArgs $c 'СтрНайти'); if ($s.File -notlike 'src/extensions/Buh42_CRM_Tests/*' -and $fa.Count -ge 4 -and $fa[3] -match '[+-]' -and
        -not (Test-D6PosGuard (Read-D6Lines $s.File) ($s.Start) $fa[3])) { [void]$stmtWarn.Add("$where СтрНайти с позицией «$($fa[3].Trim())»: может быть 0 или больше длины? (№175)") }
    if ($s.File -notlike 'src/extensions/Buh42_CRM_Tests/*' -and $c -match '(?<![\wА-Яа-яЁё.])Лев\s*\([^;]*,\s*(\d{3,})\s*\)' -and [int]$Matches[1] -ge 100 -and $c -notmatch '(ТекстБезНомеров|ТекстОшибкиДляЖурнала|ТекстБезДлинныхЧисел|НачалоТекстаБезДлинныхЧисел)\s*\(') { [void]$stmtWarn.Add("$where обрезка Лев(..., $($Matches[1])) без маски номеров в операторе (О17)") }
    if ($s.File -like 'src/extensions/Buh42_CRM_Tests/*') {
        if ($c -match 'ОжидаетЧто\s*\(.*ВыгрузитьЖурналРегистрации') { [void]$stmtWarn.Add("$where выгрузка журнала в аргументах проверки - только в ветке сбоя (№167)") }
        if ($c -match 'Пока\s.*Текущая(Универсальная)?Дата(Сеанса)?\s*\(') { [void]$stmtD8.Add("$where ожидание по времени в тесте - метка запуска и границы «до/после» вместо ожидания") }
    }
}
$styleText = "нарушений: $($style.Count)"
if ($style.Count) { $styleText += "`n" + (($style | Select-Object -First 40) -join "`n") }
Step 'д2. Оформление' ($style.Count -eq 0) $styleText
# Предупреждения «+» между значениями - не блокируют, каждое разбирает ревью (вопрос реестра О25).
$plusText = "мест: $($plusWarn.Count)"
if ($plusWarn.Count) { $plusText += "`n" + (($plusWarn | Select-Object -First 40) -join "`n") }
Step 'д2а. «+» между значениями (предупреждение для ревью)' $true $plusText

# --- (д4) версии (№138, правило пользователя 24.12): изменён src основной конфигурации или расширения - его свойство
# «Версия» выше, чем в базовой ветке. Тестовое Buh42_CRM_Tests и стороннее YAXUNIT не проверяются. Версии сравниваются
# по числам частей (3.1.1.10 > 3.1.1.9).
function Get-CfgVersion([string]$xml) {
    if ($xml -match '(?i)<Version>\s*([0-9][0-9.]*)\s*</Version>') { return $Matches[1] } else { return '' }
}
function Compare-CfgVersion([string]$a, [string]$b) {   # >0 - a выше b
    $x = @($a.Split('.') | ForEach-Object { [long]$_ }); $y = @($b.Split('.') | ForEach-Object { [long]$_ })
    for ($i = 0; $i -lt [Math]::Max($x.Count, $y.Count); $i++) {
        $p = if ($i -lt $x.Count) { $x[$i] } else { 0 }; $q = if ($i -lt $y.Count) { $y[$i] } else { 0 }
        if ($p -ne $q) { return [Math]::Sign($p - $q) }
    }
    return 0
}
$verRoots = @($changed | Where-Object { $_ -like 'src/configuration/*' -or ($_ -like 'src/extensions/*' -and $_ -notlike 'src/extensions/Buh42_CRM_Tests/*' -and $_ -notlike 'src/extensions/YAXUNIT/*') } |
    ForEach-Object { $s = $_.Split('/'); if ($s[1] -eq 'configuration') { 'src/configuration' } else { "src/extensions/$($s[2])" } } | Sort-Object -Unique)
$verBad = @(); $verOk = @()
foreach ($r in $verRoots) {
    $cf = "$r/Configuration.xml"; $full = Join-Path $Worktree $cf
    if (-not (Test-Path -LiteralPath $full)) { $verBad += "  - ${r}: нет $cf"; continue }
    $now = Get-CfgVersion ([IO.File]::ReadAllText($full))
    $old = Get-CfgVersion ((& git -c core.quotepath=off -C $Worktree show "${Base}:$cf" 2>$null) -join "`n")
    if (-not $now) { $verBad += "  - ${r}: версия не задана"; continue }
    if (-not $old) { $verOk += "  - ${r}: $now (в базе нет)"; continue }
    if ((Compare-CfgVersion $now $old) -le 0) { $verBad += "  - ${r}: версия $now не выше, чем в $Base ($old)" } else { $verOk += "  - ${r}: $old -> $now" }
}
$verSkip = @($changed | Where-Object { $_ -like 'src/extensions/Buh42_CRM_Tests/*' -or $_ -like 'src/extensions/YAXUNIT/*' } | ForEach-Object { $_.Split('/')[2] } | Sort-Object -Unique)
$verText = "проверено: $($verRoots.Count); без поднятой версии: $($verBad.Count)$(if ($verSkip.Count) { "; не проверяются по правилу (№140): " + ($verSkip -join ', ') })"
if ($verBad.Count + $verOk.Count) { $verText += "`n" + ((@($verBad) + $verOk) -join "`n") }
Step 'д4. Версии конфигурации и расширений' ($verBad.Count -eq 0) $verText

# --- (д5) размер запроса (№150, №151): изменённые строки .bsl рабочего кода (добавлено + удалено) от точки ветвления
# с базой, без тестового Buh42_CRM_Tests и стороннего YAXUNIT, вместе с неотслеживаемыми файлами. Больше 400 - только
# с отметкой -SizeApproved (где и когда пользователь согласился), иначе запрос делится на итерации.
$sizeLimit = 400
$sizeRef = if ($SizeBase.Trim()) { $SizeBase.Trim() } else { $Base }
$mb = (& git -c core.quotepath=off -C $Worktree merge-base HEAD $sizeRef 2>$null) -join ''
if (-not $mb) { $mb = $sizeRef }
$sizeAdd = 0; $sizeDel = 0
foreach ($l in (Invoke-GitText @('diff', '--numstat', '--ignore-cr-at-eol', $mb, '--', 'src/', ':!src/extensions/Buh42_CRM_Tests/', ':!src/extensions/YAXUNIT/'))) {
    $c = $l -split "`t"
    if ($c.Count -ge 3 -and $c[2] -like '*.bsl' -and $c[0] -match '^\d+$') { $sizeAdd += [int]$c[0]; $sizeDel += [int]$c[1] }
}
foreach ($f in (Invoke-GitText @('ls-files', '--others', '--exclude-standard', '--', 'src/'))) {
    if ($f -like '*.bsl' -and $f -notlike 'src/extensions/Buh42_CRM_Tests/*' -and $f -notlike 'src/extensions/YAXUNIT/*') {
        $sizeAdd += @([IO.File]::ReadAllLines((Join-Path $Worktree $f))).Count
    }
}
$size = $sizeAdd + $sizeDel
$sizeOk = $size -le $sizeLimit -or [bool]$SizeApproved.Trim()
$sizeText = "строк рабочего кода: $size (+$sizeAdd/-$sizeDel) от точки ветвления с $sizeRef $($mb.Substring(0, [Math]::Min(8, $mb.Length))), предел $sizeLimit" +
    $(if ($size -gt $sizeLimit) { if ($SizeApproved.Trim()) { "; больше предела с согласия пользователя: $SizeApproved" } else { '; БОЛЬШЕ ПРЕДЕЛА - делить на итерации или -SizeApproved с согласием пользователя (№150)' } } else { '' })
Step 'д5. Размер запроса' $sizeOk $sizeText

# --- (д6) предупреждения для ревью (№154): не блокируют, каждое разбирает итоговое ревью.
$warn6 = New-Object Collections.ArrayList
foreach ($w in @($stmtWarn)) { [void]$warn6.Add($w) }   # №200: длинная строка с одним НСтр (17а) разрешена - не предупреждение
# <комм-имена-начало>
# №205 (!237): после разреза цепочки, переноса или переименования шапки и комментарии остались от всей цепочки. Добавленный
# комментарий рабочего кода, который называет имя (СоставноеСлово), которого нет ни в одной строке кода src (вне комментариев),
# - предупреждение: шапка и комментарии сверены с этой частью?
$cmCand = [ordered]@{}
foreach ($a in $added) {
    if ($a[0] -notlike 'src/*.bsl' -or $a[0] -like 'src/extensions/Buh42_CRM_Tests/*' -or $a[0] -like 'src/extensions/YAXUNIT/*') { continue }
    $ci = $a[2].IndexOf('//'); if ($ci -lt 0) { continue }
    foreach ($m in [regex]::Matches($a[2].Substring($ci), '(?<![\wА-Яа-яЁё])[А-ЯЁ][а-яё0-9]+(?:[А-ЯЁ][а-яё0-9]+)+(?![\wА-Яа-яЁё])')) {
        if (-not $cmCand.Contains($m.Value)) { $cmCand[$m.Value] = "$($a[0]):$($a[1])" } }
}
if ($cmCand.Count) {
    $ga = @('-c', 'core.quotepath=off', '-C', $Worktree, 'grep', '-h', '-w', '-F', '--untracked'); foreach ($w in $cmCand.Keys) { $ga += @('-e', $w) }
    $cmSeen = New-Object 'Collections.Generic.HashSet[string]'
    foreach ($gl in @(& git @ga -- 'src/*.bsl' 2>$null)) {
        $gc = "$gl"; $gp = $gc.IndexOf('//'); if ($gp -ge 0) { $gc = $gc.Substring(0, $gp) }
        foreach ($m in [regex]::Matches($gc, '[\wА-Яа-яЁё]+')) { [void]$cmSeen.Add($m.Value) } }
    foreach ($w in @($cmCand.Keys)) { if (-not $cmSeen.Contains($w)) {
        [void]$warn6.Add("  - $($cmCand[$w]) комментарий называет $w, в коде его нет: после разреза, переноса или переименования шапка, комментарии и описание сверены с этой частью? (№205)") } }
}
# <комм-имена-конец>
$sizeTestAdd = 0; $sizeTestDel = 0
foreach ($l in (Invoke-GitText @('diff', '--numstat', '--ignore-cr-at-eol', $mb, '--', 'src/extensions/Buh42_CRM_Tests/'))) {
    $c = $l -split "`t"; if ($c.Count -ge 3 -and $c[2] -like '*.bsl' -and $c[0] -match '^\d+$') { $sizeTestAdd += [int]$c[0]; $sizeTestDel += [int]$c[1] }
}
foreach ($f in (Invoke-GitText @('ls-files', '--others', '--exclude-standard', '--', 'src/extensions/Buh42_CRM_Tests/'))) {
    if ($f -like '*.bsl') { $sizeTestAdd += @([IO.File]::ReadAllLines((Join-Path $Worktree $f))).Count }
}
$sizeTest = $sizeTestAdd + $sizeTestDel
if ($size -gt 0 -and $sizeTest -gt 3 * $size) { [void]$warn6.Add("  - тестов $sizeTest строк, втрое больше кода ($size): что можно удалить, не потеряв критериев (О1)") }
$newExports = New-Object Collections.ArrayList; $d8 = New-Object Collections.ArrayList
foreach ($w in $stmtD8) { [void]$d8.Add($w) }
foreach ($a in $added) {
    # (д8, №171) Журнал регистрации в тестах читается только общим помощником модуля ТестыMCP (свой сеанс, прирост «после минус до»):
    # прямой вызов в другом модуле тестов засчитывает чужие записи (!223, !236).
    if ($a[0] -like 'src/extensions/Buh42_CRM_Tests/*.bsl' -and $a[0] -notmatch '/CommonModules/ТестыMCP/' -and $a[2] -notmatch '^\s*//' -and $a[2] -match 'ВыгрузитьЖурналРегистрации\s*\(') {
        # №200: с отбором по своему сеансу рядом - предупреждение (прирост «после минус до» ревьюер сверяет сам)
        if (Test-D6SessionFilter (Read-D6Lines $a[0]) ([int]$a[1])) {
            [void]$warn6.Add("  - $($a[0]):$($a[1]) журнал в тесте напрямую с отбором по сеансу: прирост «после минус до»? Лучше помощник ТестыMCP"); continue }
        [void]$d8.Add("  - $($a[0]):$($a[1]) журнал регистрации в тесте напрямую - только помощником ТестыMCP (свой сеанс, прирост)") }
    if ($a[0] -match '/CommonModules/ТестыMCP/' -and $a[2] -match 'ВыгрузитьЖурналРегистрации\s*\(' -and $a[2] -notmatch 'Сеанс|Метк') {
        [void]$warn6.Add("  - $($a[0]):$($a[1]) выгрузка журнала: отбор по сеансу или метке запуска (фоновое задание) задан? (№171, №173)") }
    # Ожидание по времени в тестах (№173): смена секунды, пауза, цикл по текущей дате.
    if ($a[0] -like 'src/extensions/Buh42_CRM_Tests/*.bsl' -and $a[2] -notmatch '^\s*//' -and $a[2] -match '(ПриостановитьВыполнение\s*\(|(?<![\wА-Яа-яЁё.])Пауза\s*\(|Пока\s.*Текущая(Универсальная)?Дата(Сеанса)?\s*\()') {
        [void]$d8.Add("  - $($a[0]):$($a[1]) ожидание по времени в тесте - метка запуска и границы «до/после» вместо ожидания") }
    # Метки эмулятора поиском подстроки (№173): метки сравниваются целиком.
    if ($a[0] -match '/CommonModules/Эмулятор_' -and $a[2] -notmatch '^\s*//' -and $a[2] -match 'СтрНайти\s*\(' ) {
        [void]$warn6.Add("  - $($a[0]):$($a[1]) СтрНайти в эмуляторе: метка сценария сравнивается поиском подстроки? (№173)") }
    # История ревью в комментариях кода (№171): комментарий объясняет код, а не круги ревью и долги.
    if ($a[0] -like 'src/*.bsl' -and $a[0] -notlike 'src/extensions/YAXUNIT/*' -and $a[2] -match '//(.*)$') {
        $cmt = $Matches[1]; $codePart = $a[2].Substring(0, $a[2].Length - $cmt.Length - 2)
        if (($codePart -replace '"[^"]*"', '').Length -eq $codePart.Length -or $codePart -notmatch '"') {
            # «О» с цифрой - номер вопроса только рядом со словом вопрос/реестр (иначе это обозначение данных: О1, О2 в тестах).
            if ($cmt -match '(?i)(ревью|ревьюер|круг(е|а|у)?\s+\d|долг(а|у)?\s*№|замечани[еяй]\s+(проверяющ|внешн))' -or
                ($cmt -match '(?<![\wА-Яа-яЁё])О\d{1,2}(?![\dА-Яа-яЁё])' -and $cmt -match '(?i)(вопрос|реестр)')) {
                [void]$d8.Add("  - $($a[0]):$($a[1]) история ревью в комментарии (ревью, круг, долг, О№) - в журнал фичи, не в код") }
            elseif ($cmt -match '№\s*\d') { [void]$warn6.Add("  - $($a[0]):$($a[1]) номер «№» в комментарии: ссылка на журнал или ревью? (№171)") }
        }
    }
    # СтрНайти с начальной позицией-выражением (№175): позиция обязана быть 1..длина, иначе «Недопустимое значение параметра».
    if ($a[0] -like 'src/*.bsl' -and $a[0] -notlike 'src/extensions/YAXUNIT/*' -and $a[0] -notlike 'src/extensions/Buh42_CRM_Tests/*' -and $a[2] -notmatch '^\s*//' -and $a[2] -match 'СтрНайти\s*\(') {
        $rest = $a[2].Substring($a[2].IndexOf('СтрНайти')); $dep = 0; $args4 = @(''); $q = $false
        foreach ($ch in $rest.Substring($rest.IndexOf('(') + 1).ToCharArray()) {
            if ($ch -eq '"') { $q = -not $q } elseif (-not $q) { if ($ch -eq '(') { $dep++ } elseif ($ch -eq ')') { if ($dep -eq 0) { break }; $dep-- } elseif ($ch -eq ',' -and $dep -eq 0) { $args4 += ''; continue } }
            $args4[-1] += $ch }
        if ($args4.Count -ge 4 -and $args4[3] -match '[+-]' -and -not (Test-D6PosGuard (Read-D6Lines $a[0]) ([int]$a[1]) $args4[3])) { [void]$warn6.Add("  - $($a[0]):$($a[1]) СтрНайти с позицией «$($args4[3].Trim())»: может быть 0 или больше длины? Тест, где знак последний и где его нет (№175)") }
    }
    # Одно предложение из нескольких НСтр (№171): НСтр аргументом СтрШаблон.
    if ($a[0] -like 'src/*.bsl' -and $a[0] -notlike 'src/extensions/Buh42_CRM_Tests/*' -and $a[2] -match 'СтрШаблон\s*\(.*,\s*НСтр\s*\(' -and -not (Test-D6FullSentences $a[2])) { [void]$warn6.Add("  - $($a[0]):$($a[1]) НСтр аргументом СтрШаблон: одно предложение собрано из нескольких НСтр? (№171)") }
    # Тест меняет данные, которые не создавал? (№170)
    if ($a[0] -like 'src/extensions/Buh42_CRM_Tests/*.bsl' -and $a[2] -notmatch '^\s*//' -and $a[2] -match '\.ПолучитьОбъект\s*\(\s*\)' -and
        -not (Test-D6CreatedObj (Read-D6Lines $a[0]) ([int]$a[1]))) {
        [void]$warn6.Add("  - $($a[0]):$($a[1]) ПолучитьОбъект() в тесте: объект создан этим тестом? Чужие данные только читать") }
    # Журнал регистрации в тестах выгружается только при сбое (№166): вызов в аргументах проверки выполняется и при успехе.
    if ($a[0] -like 'src/extensions/Buh42_CRM_Tests/*.bsl' -and $a[2] -match 'ОжидаетЧто\s*\(.*ВыгрузитьЖурналРегистрации') {
        [void]$warn6.Add("  - $($a[0]):$($a[1]) выгрузка журнала в аргументах проверки: выполняется и при успехе - только в ветке сбоя (ДиагностикаПриСбое)") }
    if ($a[0] -notlike 'src/*.bsl' -or $a[0] -like 'src/extensions/Buh42_CRM_Tests/*') { continue }
    $text = $a[2].TrimEnd("`r")
    # Обрезка чужого текста без маски номеров: маска - раньше обрезки (О17).
    if ($text -notmatch '^\s*//' -and $text -match '(?<![\wА-Яа-яЁё.])Лев\s*\([^;]*,\s*(\d{3,})\s*\)' -and [int]$Matches[1] -ge 100 -and $text -notmatch '(ТекстБезНомеров|ТекстОшибкиДляЖурнала|ТекстБезДлинныхЧисел|НачалоТекстаБезДлинныхЧисел)\s*\(') {
        [void]$warn6.Add("  - $($a[0]):$($a[1]) обрезка Лев(..., $($Matches[1])) без маски номеров в строке: маска раньше обрезки? (О17)")
    }
    $zn = Test-D6Znach (Read-D6Lines $a[0]) ([int]$a[1])
    if ($zn) { [void]$warn6.Add("  - $($a[0]):$($a[1]) &НаСервереБезКонтекста, параметры без Знач: $zn - сверить со стандартом (№202)") }
    if ($text -match '^\s*(Функция|Процедура)\s+([\wА-Яа-яЁё]+)\s*\(.*\)\s*Экспорт') { [void]$newExports.Add(@($a[0], $a[1], $Matches[2])) }
}
$mrDesc = if ($MrDescription -and (Test-Path -LiteralPath $MrDescription)) { @(Get-Content -LiteralPath $MrDescription -Encoding UTF8) } else { @() }
foreach ($e in $newExports) {
    $hits = @(& git -c core.quotepath=off -C $Worktree grep -n -w -F -e $e[2] -- 'src/' ':!src/extensions/Buh42_CRM_Tests/' ':!src/extensions/YAXUNIT/' 2>$null |
        Where-Object { $_ -notmatch '^\s*[^:]+:\d+:\s*//' -and $_ -notmatch '(Функция|Процедура)\s+' + [regex]::Escape($e[2]) + '\s*\(' })
    if (-not $hits.Count -and -not (Test-D6ConsumerNamed $mrDesc $e[2])) { [void]$warn6.Add("  - $($e[0]):$($e[1]) новая экспортная $($e[2]) без вызова в рабочем коде: вызовет следующий запрос - назвать его в описании; экспорт ради теста запрещён") }
}
if ($MrDescription -and (Test-Path -LiteralPath $MrDescription)) {
    $dl = @(Get-Content -LiteralPath $MrDescription -Encoding UTF8 -TotalCount 40)
    $ids = @($dl | Where-Object { $_ -match '(КП-\d|(?<![\wА-Яа-яЁё])К-\d|ред\.\s*\d|(?<![\wА-Яа-яЁё])п\.\s*\d|№\s*\d)' })
    if ($ids.Count) { [void]$warn6.Add("  - описание: внутренние номера в первых 40 строках ($($ids.Count) строк): читателю без постановки они непонятны") }
} elseif ($MrDescription) { [void]$warn6.Add("  - нет файла описания $MrDescription") }
if ($MrDescription -and (Test-Path -LiteralPath $MrDescription)) { foreach ($w in (Get-D6DescWarn @(Get-Content -LiteralPath $MrDescription -Encoding UTF8))) { [void]$warn6.Add($w) } }
# Ограничения и «не проверено» в описании - только решением пользователя (№186, мера Р4): строка без ссылки на решение - предупреждение.
if ($MrDescription -and (Test-Path -LiteralPath $MrDescription)) {
    $dlN = 0
    foreach ($dlx in @(Get-Content -LiteralPath $MrDescription -Encoding UTF8)) { $dlN++
        if ($dlx -notmatch '(?i)(?<![\wА-Яа-яЁё])(ограничени[еяйю]\w*|не проверен\w*|не покрыт\w*)' -or
            $dlx -match '(?i)решени\w*\s+(пользовател|вы\b)|пользователь (решил|сказал|согласил)|по слову пользователя|вы (решили|согласились|сказали)|журнал\w*\s+(фичи\s+)?№\s*\d') { continue }
        $q = $dlx.Trim(); if ($q.Length -gt 120) { $q = $q.Substring(0, 120) + '…' }   # обрезка своего текста: цитата описания в отчёт
        [void]$warn6.Add("  - описание, строка ${dlN}: «$q» - «ограничение» или «не проверено» без решения пользователя: находку закрывает правка с тестом или строка решения пользователя (№65, №186, №199)") }
}
# --- (д10, д11) разбор правки (№186): обращения в цикле, опись изменённых методов; функции - analiz-pravki.ps1 рядом со скриптом.
$azFile = Join-Path $Tools 'analiz-pravki.ps1'
$d10 = New-Object Collections.ArrayList; $d10w = New-Object Collections.ArrayList; $azReach = @(); $d11 = New-Object Collections.ArrayList; $azRows = @(); $azConds = @(); $azAsk = @(); $azOk = $false
if (Test-Path -LiteralPath $azFile) {
    . $azFile
    $azIndex = New-AzIndex $Worktree @($addedByFile.Keys)   # №195: только модули в 3 переходах от задетых
    $azLoop = Find-AzLoopAccess $Worktree $addedByFile $azIndex
    foreach ($azx in $azLoop.Direct) { [void]$d10.Add($azx) }; foreach ($azx in $azLoop.Indirect) { [void]$d10w.Add($azx) }
    # №200: задетый метод доходит до цикла с обращением (свой незадетый цикл или в вызываемом на 1-2 уровня) - предупреждение
    $azReach = Find-AzReachLoops $Worktree $addedByFile $azIndex (@($azLoop.Direct) + @($azLoop.Indirect))
    $azInv = Get-AzInventory $Worktree $addedByFile
    if ($MrDescription -and (Test-Path -LiteralPath $MrDescription)) { foreach ($w in (Get-D6CallerWarn $Worktree $azInv.Rows ((Get-Content -LiteralPath $MrDescription -Encoding UTF8) -join "`n"))) { [void]$warn6.Add($w) } }
    $azRows = @($azInv.Rows); foreach ($azx in $azInv.Unused) { [void]$d11.Add($azx) }
    $azStd = Get-AzStandardAsks $Worktree $addedByFile   # ArrayList: через переменную, @(функция) дал бы массив из одного списка
    # <дубль-начало>
    # №199: UnusedLocalMethod на месте, которое уже названо д11 (новый метод без вызова), - не второй строкой
    $azUnusedAt = @($azInv.Unused | ForEach-Object { if ($_ -match '^\s*-\s*(\S+:\d+) ') { $Matches[1] } })
    $bslAskD = @($script:bslAsk | Where-Object { -not ($_ -match '^\s*-\s*(\S+:\d+) UnusedLocalMethod' -and $azUnusedAt -contains $Matches[1]) })
    # <дубль-конец>
    $azConds = Get-AzConditions $Worktree $addedByFile   # ArrayList: без @(), иначе массив из одного списка
    # <клетки-сбор-начало>
    # №203: функции отдают список одним объектом («return , $список»); @(вызов) дал бы массив из самого списка, и в д6 вышло бы
    # «System.Collections.ArrayList» - сначала в переменную, потом @(переменная).
    $azC1 = Get-AzCellAsks $azConds $azInv.Rows $Worktree $addedByFile; $azC2 = Get-AzInterceptAsks $Worktree $addedByFile
    $azCells = @($azC1) + @($azC2)   # №201: клетки - ответ отдельного проверяющего клеток
    # <клетки-сбор-конец>
    $azAsk = @($azInv.Ask) + @($azStd) + @($bslAskD) + @($azCells); foreach ($azx in $azAsk) { [void]$warn6.Add($azx) }
    $azOk = $true
}
foreach ($azx in $d10w) { [void]$warn6.Add("$azx (через функцию: ревьюер считает ошибкой без пометки исключения, №186)") }
foreach ($azx in @($azReach)) { if ($azx) { [void]$warn6.Add("$azx (д10: пакетом до цикла или пометка исключения у цикла; ревьюер отвечает, №200)") } }
# --- (д7) обрезка текста, уходящего в исключение или журнал, без маски номеров (№166, №168; повтор О17 в !223).
# В каждой процедуре, которую задел дифф (старый код в ней - тоже, №156), ищется обрезка Лев/Сред/Прав(..., <число>) любой длины:
#   - внутри оператора (до «;», строки-продолжения склеиваются) с ВызватьИсключение, ЗаписьЖурналаРегистрации, обёртками
#     Вызвать(Неожиданный|Ошибку)… или присваиванием переменной «…Ошибк…/…Причин…»;
#   - в переменную (Пер = Лев(...)), которая ниже попадает в такую строку;
#   - выше вызова маски в той же процедуре.
# Не нарушение: маска в самом выражении обрезки (Лев(ТекстБезНомеров(Т), 50)) или вызов единой функции маски и обрезки.
# Законный случай (обрезается не чужой текст) - комментарий «// обрезка своего текста: <почему>» в строке обрезки, его видит ревью.
# В остальных процедурах изменённых файлов то же - предупреждением д6.
# <д7-начало> (этот блок читает и proverka/scripts/poisk-obrezki.ps1 - не переименовывать метки)
$maskRx = '(ТекстБезНомеров|ТекстОшибкиДляЖурнала|ТекстБезДлинныхЧисел|НачалоТекстаБезДлинныхЧисел)\s*\('   # маски и единая функция маски и обрезки
$cutRx = '(?<![\wА-Яа-яЁё.])(Лев|Сред|Прав)\s*\([^;]*?,\s*([1-9]\d+)\s*\)'   # №195: длина от 10 - Лев(Части[И], 1) берёт знак, а не обрезает текст
$sinkRx = '(?<![\wА-Яа-яЁё])(ВызватьИсключение|ЗаписьЖурналаРегистрации|Вызвать(Неожиданный|Ошибку)[\wА-Яа-яЁё]*)(?![\wА-Яа-яЁё])|^\s*[\wА-Яа-яЁё.]*(Ошибк|Причин)[\wА-Яа-яЁё]*\s*='   # и присваивание тексту ошибки или причине
$cutBad = New-Object Collections.ArrayList; $cutWarn = New-Object Collections.ArrayList
$touched = @{}
foreach ($a in $added) {
    if ($a[0] -notlike 'src/*.bsl' -or $a[0] -like 'src/extensions/Buh42_CRM_Tests/*' -or $a[0] -like 'src/extensions/YAXUNIT/*') { continue }
    if (-not $touched.ContainsKey($a[0])) { $touched[$a[0]] = New-Object 'Collections.Generic.HashSet[int]' }
    [void]$touched[$a[0]].Add([int]$a[1] - 1)
}
foreach ($f in $touched.Keys) {
    $full = Join-Path $Worktree $f; if (-not (Test-Path -LiteralPath $full)) { continue }
    $L = [IO.File]::ReadAllLines($full); $s = -1
    for ($i = 0; $i -lt $L.Count; $i++) {
        if ($L[$i] -match '^\s*(Асинх\s+)?(Функция|Процедура)\s') { $s = $i }
        if ($s -ge 0 -and $L[$i] -match '^\s*Конец(Функции|Процедуры)') {
            $hit = $false; for ($k = $s; $k -le $i; $k++) { if ($touched[$f].Contains($k)) { $hit = $true; break } }
            $cutVars = @{}; $cutLine = -1; $found = New-Object Collections.ArrayList
            # Операторы: строки склеиваются до «;» или ключевого слова (Тогда, Цикл, Иначе, Конец…), строка-продолжение «|» - в литерале.
            $stmts = New-Object Collections.ArrayList; $buf = ''; $bufRaw = ''; $st0 = -1
            $b0 = $s; while ($b0 -lt $i -and $L[$b0] -notmatch '\)\s*(Экспорт)?\s*(//.*)?$') { $b0++ }   # тело - после заголовка
            for ($k = $b0 + 1; $k -lt $i; $k++) {
                $c = (($L[$k] -replace '"[^"\r\n]*("|$)', '""') -replace '^\s*\|[^"]*("|$)', '""') -replace '//.*$', ''
                if (-not $c.Trim()) { if ($L[$k] -match '//\s*обрезка своего текста:') { $bufRaw += ' ' + $L[$k] }; continue }
                if ($st0 -lt 0) { $st0 = $k }
                $buf += ' ' + $c; $bufRaw += ' ' + $L[$k]
                if ($c -match ';\s*$' -or $c -match '(?<![\wА-Яа-яЁё])(Тогда|Цикл|Иначе|Попытка|Исключение|Конец\w*)\s*$' -or $k -eq $i - 1) {
                    [void]$stmts.Add(@($st0, $buf, $bufRaw)); $buf = ''; $bufRaw = ''; $st0 = -1 }
            }
            foreach ($stm in $stmts) {
                $k = $stm[0]; $t = $stm[1]; $raw = $stm[2]
                $own = $raw -match '//\s*обрезка своего текста:'
                $cutHere = -not $own -and $t -match $cutRx -and $t -notmatch $maskRx
                if ($cutHere -and $t -match $sinkRx) { [void]$found.Add("$($k + 1) обрезка прямо в исключении или записи журнала") }
                elseif ($cutHere -and $t -match '^\s*([\wА-Яа-яЁё.]+)\s*=') { $cutVars[$Matches[1]] = $k }
                $t = $t -replace '^\s*[\wА-Яа-яЁё.]*(Ошибк|Причин)[\wА-Яа-яЁё]*\s*=', 'ЗаписьЖурналаРегистрации ='   # приёмник для переменных ниже
                if ($cutHere -and $cutLine -lt 0) { $cutLine = $k }
                if ($t -match $sinkRx -and $t -notmatch $maskRx) {
                    foreach ($v in @($cutVars.Keys)) { if ($t -match "(?<![\wА-Яа-яЁё.])$([regex]::Escape($v))(?![\wА-Яа-яЁё])") { [void]$found.Add("$($cutVars[$v] + 1) обрезка в $v, ниже (строка $($k + 1)) - в исключение или журнал без маски"); $cutVars.Remove($v) } }
                }
                if ($cutLine -ge 0 -and $k -gt $cutLine -and $t -match $maskRx) { [void]$found.Add("$($cutLine + 1) обрезка выше маски (строка $($k + 1))"); $cutLine = -1 }
            }
            foreach ($fx in $found) { if ($hit) { [void]$cutBad.Add("  - ${f}:$fx") } else { [void]$cutWarn.Add("  - ${f}:$fx") } }
            $s = -1
        }
    }
}
# <д7-конец>
# №200: обрезка в незадетой процедуре - не предупреждение запроса (старый код вне задачи: poisk-obrezki.ps1, долг №22); число - в шаге д7.
$cutBad = @($cutBad | Sort-Object -Unique)
# --- (д9) выполнение кода строкой (№185, мера М2): Выполнить(...)/Вычислить(...) в задетых операторах рабочего кода. Метод объекта
# (Запрос.Выполнить()) и объявление своего метода с таким именем - не находка. Анализатор с этим не помогает: проверка
# «выполнение кода в общем модуле» без корня конфигурации молчит. Исключение - только с согласия пользователя:
# комментарий «// выполнение кода строкой: согласовано пользователем <когда>» на строке или строкой выше.
# <д9-начало> (блок читает тест proverka/tests/test-d9.ps1)
$d9 = New-Object Collections.ArrayList
foreach ($f in $addedByFile.Keys) {
    if ($f -like 'src/extensions/Buh42_CRM_Tests/*') { continue }
    $full = Join-Path $Worktree $f; if (-not (Test-Path -LiteralPath $full)) { continue }
    $raw = [IO.File]::ReadAllLines($full)
    foreach ($s9 in (Get-BslStatements $raw)) {
        $hit = $false; for ($k = $s9.Start; $k -le $s9.End; $k++) { if ($addedByFile[$f].Contains($k)) { $hit = $true; break } }
        if (-not $hit) { continue }
        if ($s9.Code -match '^\s*(Асинх\s+)?(Функция|Процедура|Function|Procedure)\s') { continue }
        $m9 = [regex]::Match($s9.Code, '(?<![\wА-Яа-яЁё.])(Выполнить|Вычислить|Execute|Eval)\s*\(')
        if (-not $m9.Success) { continue }
        $ok9 = $false; for ($k = [Math]::Max(0, $s9.Start - 1); $k -le $s9.End; $k++) { if ($raw[$k] -match '//\s*выполнение кода строкой:\s*согласовано пользователем\s+\S') { $ok9 = $true } }
        if (-not $ok9) { [void]$d9.Add("  - ${f}:$($s9.Start + 1) $($m9.Groups[1].Value)(...): выполнение кода строкой в рабочем коде (стандарт ИТС 770: отказаться; если нельзя - ВыполнитьВБезопасномРежиме и согласие пользователя; №185)") }
    }
}
# <д9-конец>
# Ветки, начатые до запретов д7 и д8 (25.12.2026 13:30 UTC), получают их находки предупреждением (№172): дата автора самого
# раннего коммита ветки после точки отхода от базы (переносом ветки не меняется); ветка без своих коммитов - новая.
$RulesCutoff = [DateTimeOffset]::Parse('2026-12-25T13:30:00Z')
$firstOwn = @(Invoke-GitText @('log', '--reverse', '--format=%aI', "$((Invoke-GitText @('merge-base', 'HEAD', $Base)) -join '')..HEAD")) | Select-Object -First 1
# Ветка, начатая до запретов, но без своих коммитов к этому времени, - явным списком (вторая часть сбора счетов, 2а).
$OldBranchNames = @('Bahtiyar/directbank-vidy-oshibok-sbora', 'Bahtiyar/token-status-check')
$OldBranch = [bool]($firstOwn -and [DateTimeOffset]::Parse($firstOwn) -lt $RulesCutoff) -or $OldBranchNames -contains $branch
if ($OldBranch) {
    foreach ($fx in $cutBad) { [void]$warn6.Add("$fx (д7; ветка начата $firstOwn, до запрета - исправить в строках, которые запрос и так трогает)") }
    foreach ($fx in $d8) { [void]$warn6.Add("$fx (д8; ветка начата $firstOwn, до запрета - исправить в строках, которые запрос и так трогает)") }
    $cutBad = @(); $d8 = New-Object Collections.ArrayList
}
# Ветки, начатые до проверок №186 (26.12.2026 12:00 UTC), получают находки д10, д11 и признаков условий предупреждением.
$OldBranch186 = $OldBranch -or $OldBranch185 -or [bool]($firstOwn185 -and [DateTimeOffset]::Parse($firstOwn185) -lt [DateTimeOffset]::Parse('2026-12-26T12:00:00Z'))
if ($OldBranch186) {
    foreach ($fx in @($d10) + @($d11)) { [void]$warn6.Add("$fx (ветка начата $firstOwn185, до проверки №186)") }
    $d10 = New-Object Collections.ArrayList; $d11 = New-Object Collections.ArrayList
}
# Ветки, начатые до проверок №185, получают находки д9 предупреждением: прежнее поведение для идущих задач.
if ($OldBranch -or $OldBranch185) {
    foreach ($fx in $d9) { [void]$warn6.Add("$fx (д9; ветка начата $firstOwn, до проверки - исправить в строках, которые запрос и так трогает)") }
    $d9 = New-Object Collections.ArrayList
}
$w6Text = "предупреждений: $($warn6.Count)"
if ($warn6.Count) { $w6Text += "`n" + (($warn6 | Select-Object -First 80) -join "`n") }   # №202: 80, новые виды не вытесняют старые
Step 'д6. Предупреждения для ревью (не блокируют)' $true $w6Text
Step 'д7. Обрезка без маски номеров' ($cutBad.Count -eq 0) $($(if ($cutWarn.Count) { "в незадетых процедурах (вне запроса, долг №22): $($cutWarn.Count); " } else { '' }) + $(if ($cutBad.Count) { "найдено: $($cutBad.Count) (маска номеров до обрезки или единая функция маски и обрезки; не чужой текст - комментарий «// обрезка своего текста: <почему>»)`n" + ($cutBad -join "`n") } else { 'нет' }))
Step 'д8. Журнал и ожидания в тестах, история ревью в комментариях' ($d8.Count -eq 0) $(if ($d8.Count) { "найдено: $($d8.Count)`n" + (@($d8 | Select-Object -First 30) -join "`n") } else { 'нет' })
Step 'д10. Обращения к базе и сервисам в цикле' ($azOk -and $d10.Count -eq 0) $(if (-not $azOk) { "нет файла $azFile - шаг не выполнен" } elseif ($d10.Count) { "прямых обращений в цикле: $($d10.Count) (пакетом до цикла; исключение - «// обращение в цикле: <опрос клиентских баз | листание страниц>, предел N» у заголовка цикла и строка в постановке)`n" + (@($d10 | Select-Object -First 30) -join "`n") + $(if ($d10w.Count) { "`nчерез функцию (д6): $($d10w.Count)" } else { '' }) } else { 'нет' + $(if ($d10w.Count) { "; через вызванную функцию - $($d10w.Count), в д6" } else { '' }) })
Step 'д11. Опись изменённых методов' ($azOk -and $d11.Count -eq 0) $(if (-not $azOk) { "нет файла $azFile - шаг не выполнен" } else { "методов: $($azRows.Count) (ревьюер дополняет: точка входа, кто вызывает, куда уходит текст)" +
    $(if ($d11.Count) { "`nновые методы без вызова: $($d11.Count)`n" + ($d11 -join "`n") } else { '' }) + "`n| метод | новый | вид модуля | признаки | вызовов в модуле |`n|---|---|---|---|---|`n" +
    ((@(@($azRows | Sort-Object { $_.File -like 'src/extensions/Buh42_CRM_Tests/*' }) | Select-Object -First 80 | ForEach-Object { "| $($_.File):$($_.Line) $($_.Name) | $(if ($_.New) { 'да' } else { 'изменён' }) | $($_.Kind) | $($_.Signs) | $($_.CallsInModule) |" })) -join "`n") })
Step 'д9. Выполнение кода строкой' ($d9.Count -eq 0) $(if ($d9.Count) { "найдено: $($d9.Count) (только с согласия пользователя: комментарий «// выполнение кода строкой: согласовано пользователем <когда>»)`n" + (@($d9 | Select-Object -First 30) -join "`n") } else { 'нет' })

# --- (д3) ID элементов форм (журнал процесса №124): две ветки берут один и тот же «следующий свободный» ID, git сливает
# текст без конфликта, а платформа такую форму загружает и выгружает молча (CheckConfig ошибок не видит), в клиенте же
# поле со спорным ID теряет значение. Проверяются три состояния каждой измененной формы: рабочая копия, пробное
# слияние рабочей копии (вместе с незакоммиченным) с базовой веткой и форма, выгруженная обратно из локальной CRM после
# загрузки. Элементы, реквизиты и команды - отдельные пространства номеров, повтор ищется внутри каждого.
# Повторы с открытыми запросами, еще не влитыми в базовую ветку, шаг не видит - их закрывает правило шага 3.
function Get-FormIdDuplicates([string]$xml) {
    $out = @()
    $top = [regex]::Match($xml, '(?m)^\t<(Attributes|Commands|Parameters|CommandInterface)>')
    $items = if ($top.Success) { $xml.Substring(0, $top.Index) } else { $xml }
    $spaces = @(
        @{ N = 'элементы'; M = [regex]::Matches($items, '<(\w+) name="([^"]*)" id="(-?\d+)"') },
        @{ N = 'реквизиты'; M = [regex]::Matches($xml, '(?m)^\t\t<(Attribute) name="([^"]*)" id="(-?\d+)"') },
        @{ N = 'команды'; M = [regex]::Matches($xml, '(?m)^\t\t<(Command) name="([^"]*)" id="(-?\d+)"') })
    foreach ($sp in $spaces) {
        $sp.M | Group-Object { $_.Groups[3].Value } | Where-Object { $_.Count -gt 1 } | ForEach-Object {
            $out += "$($sp.N): id $($_.Name) - " + (($_.Group | ForEach-Object { $_.Groups[2].Value }) -join ', ')
        }
    }
    , $out
}
# Путь формы в рабочей копии -> имя для выгрузки из базы (-listFile), расширение (пусто - основная конфигурация)
# и путь файла формы внутри выгрузки.
$FormKinds = @{ Catalogs = 'Справочник'; Documents = 'Документ'; DataProcessors = 'Обработка'; Reports = 'Отчет';
    InformationRegisters = 'РегистрСведений'; AccumulationRegisters = 'РегистрНакопления'; AccountingRegisters = 'РегистрБухгалтерии';
    CalculationRegisters = 'РегистрРасчета'; ChartsOfCharacteristicTypes = 'ПланВидовХарактеристик'; ChartsOfAccounts = 'ПланСчетов';
    ChartsOfCalculationTypes = 'ПланВидовРасчета'; SettingsStorages = 'ХранилищеНастроек'; BusinessProcesses = 'БизнесПроцесс';
    Tasks = 'Задача'; ExchangePlans = 'ПланОбмена'; DocumentJournals = 'ЖурналДокументов'; Enums = 'Перечисление';
    FilterCriteria = 'КритерийОтбора' }
function Get-FormDumpName([string]$path) {
    if ($path -match '^src/(configuration|extensions/([^/]+))/(.+)/Ext/Form\.xml$') {
        $ext = $Matches[2]; $rel = $Matches[3]; $file = ($rel -replace '/', '\') + '\Ext\Form.xml'
        if ($rel -match '^CommonForms/([^/]+)$') { return @{ Name = "ОбщаяФорма.$($Matches[1])"; Ext = $ext; File = $file } }
        if ($rel -match '^(\w+)/([^/]+)/Forms/([^/]+)$' -and $FormKinds.ContainsKey($Matches[1])) {
            return @{ Name = "$($FormKinds[$Matches[1]]).$($Matches[2]).Форма.$($Matches[3])"; Ext = $ext; File = $file }
        }
    }
    $null
}
$forms = @($changed | Where-Object { $_ -match '^src/(configuration|extensions/[^/]+)/.+/Ext/Form\.xml$' -and (Test-Path -LiteralPath (Join-Path $Worktree $_)) })
$idFind = New-Object Collections.ArrayList
$idNotes = @()      # сведения, не блокируют
$idBlock = @()      # что не проверено и потому блокирует
# С -ReuseReport база не перезагружается: из прошлого отчета берется только выгрузка из базы (тот же хеш файлов),
# а рабочая копия и пробное слияние проверяются заново - базовая ветка могла сдвинуться при том же хеше.
$prevD3 = if ($reused) { @($reused.Steps | Where-Object { $_.Name -eq 'д3. ID элементов форм' })[0] } else { $null }
$dumpFromReport = $reused -and $prevD3 -and [bool]$prevD3.Ok
if ($reused -and -not $dumpFromReport) { $idBlock += 'выгрузка из базы не проверена в прошлом отчете: запустить без -ReuseReport' }
if ($true) {
    if ($forms.Count) {
        # Пробное слияние: дерево рабочей копии (вместе с незакоммиченным) через временный индекс -> коммит без ветки
        # -> merge-tree с базовой веткой. Код 1 - конфликт: дерево все равно есть, формы без конфликта проверяются.
        $mergeTree = $null
        $conflicted = @()
        $tmpIndex = Join-Path $Work 'd3-index'
        $oldIndex = $env:GIT_INDEX_FILE
        try {
            $env:GIT_INDEX_FILE = $tmpIndex
            & git -C $Worktree read-tree HEAD 2>$null; $c1 = $LASTEXITCODE
            & git -C $Worktree add -A 2>$null; $c2 = $LASTEXITCODE
            $wt = & git -C $Worktree write-tree 2>$null; $c3 = $LASTEXITCODE
        } finally { if ($null -eq $oldIndex) { Remove-Item Env:GIT_INDEX_FILE -ErrorAction SilentlyContinue } else { $env:GIT_INDEX_FILE = $oldIndex } }
        if ($c1 -eq 0 -and $c2 -eq 0 -and $c3 -eq 0) {
            $wc = & git -c user.name=check -c user.email=check@local -C $Worktree commit-tree (@($wt)[0]) -p HEAD -m 'd3' 2>$null
            if ($LASTEXITCODE -eq 0) {
                $mt = & git -c core.quotepath=off -C $Worktree merge-tree --write-tree (@($wc)[0]) $Base 2>$null
                $mc = $LASTEXITCODE
                if ($mc -le 1 -and @($mt)[0] -match '^[0-9a-f]{40,64}$') {
                    $mergeTree = @($mt)[0]
                    # Код 1 - конфликт: строки «режим хеш стадия<TAB>путь» после хеша дерева. Форма в конфликте не
                    # проверяется (маркеры дают ложные повторы) и блокирует; остальные формы проверяются.
                    $conflicted = @($mt | Select-Object -Skip 1 | Where-Object { $_ -match '^\d{6} [0-9a-f]+ \d\t(.+)$' } | ForEach-Object { $Matches[1] } | Sort-Object -Unique)
                    foreach ($cf in @($forms | Where-Object { $conflicted -contains $_ })) { $idBlock += "$cf`: форма в конфликте слияния с $Base" }
                }
                else { $idBlock += "пробное слияние с $Base не выполнено: код $mc" }
            } else { $idBlock += 'пробное слияние: коммит рабочей копии не собран' }
        } else { $idBlock += 'пробное слияние: дерево рабочей копии не собрано' }
        $dumpDir = Join-Path $Work 'form-dump'
        $byExt = $forms | ForEach-Object { Get-FormDumpName $_ } | Where-Object { $_ } | Group-Object { $_.Ext }
        $dumped = @{}
        if ($dumpFromReport) { $idNotes += "выгрузка из базы - из отчета $($reused.Report)" }
        elseif ($loadOk) {
            foreach ($g in $byExt) {
                $list = Join-Path $Work "form-list-$($g.Name).txt"
                [IO.File]::WriteAllText($list, (($g.Group | ForEach-Object { $_.Name }) -join "`r`n") + "`r`n", (New-Object Text.UTF8Encoding $true))
                $dir = Join-Path $dumpDir $(if ($g.Name) { $g.Name } else { 'main' })
                $a = $Conn + @('/DumpConfigToFiles', "`"$dir`"", '-listFile', "`"$list`"") + $(if ($g.Name) { @('-Extension', $g.Name) } else { @() })
                $code = Run-V8 $a (Join-Path $Work "form-dump-$($g.Name).log")
                if ($code -eq 0) { foreach ($f in $g.Group) { $dumped["$($f.Ext)|$($f.File)"] = Join-Path $dir $f.File } }
                else { $idBlock += "выгрузка форм из базы ($(if ($g.Name) { $g.Name } else { 'основная' })): код $code" }
            }
        } elseif ($StaticOnly) { $idNotes += 'статические шаги: формы из базы не проверялись (проверка при полном запуске)' }
        elseif (-not $reused) { $idBlock += 'база не загружена: формы из базы не проверены' }
        foreach ($f in $forms) {
            $states = @(@{ N = 'рабочая копия'; T = [IO.File]::ReadAllText((Join-Path $Worktree $f), [Text.Encoding]::UTF8) })
            if ($mergeTree -and $conflicted -notcontains $f) {
                $mx = & git -c core.quotepath=off -C $Worktree cat-file -p "$($mergeTree):$f" 2>$null
                if ($LASTEXITCODE -eq 0) { $states += @{ N = "слияние с $Base"; T = ($mx -join "`n") } }
            }
            $d = Get-FormDumpName $f
            if (-not $d) { $idNotes += "$f`: вид объекта не поддержан выгрузкой, проверены рабочая копия и слияние" }
            elseif ($loadOk -and -not $dumpFromReport) {
                $key = "$($d.Ext)|$($d.File)"
                $txt = $null
                if ($dumped.ContainsKey($key)) { try { $txt = [IO.File]::ReadAllText($dumped[$key], [Text.Encoding]::UTF8) } catch { $txt = $null } }
                if ($null -ne $txt) { $states += @{ N = 'выгрузка из базы'; T = $txt } } else { $idBlock += "$f`: из базы не выгружена" }
            }
            foreach ($st in $states) { foreach ($dup in (Get-FormIdDuplicates $st.T)) { [void]$idFind.Add("  - $f ($($st.N)): $dup") } }   # $dup, не $x: в скрипте $x объявлена [xml]
        }
    }
    $idText = "измененных форм: $($forms.Count); повторов ID: $($idFind.Count)" + $(if ($idBlock.Count + $idNotes.Count) { "; " + (@($idBlock) + @($idNotes) -join '; ') } else { '' })
    if ($idFind.Count) { $idText += "`n" + (($idFind | Select-Object -First 40) -join "`n") }
    # Не проверенное состояние (слияние, выгрузка из базы) тоже не готово: проверка «на базе» - часть шага.
    Step 'д3. ID элементов форм' ($forms.Count -eq 0 -or ($idFind.Count -eq 0 -and $idBlock.Count -eq 0)) $idText
}

# --- (ж) интеграционные тесты (Тест_* кроме Тест_Юнит_*): локальная CRM - копия прода, их модули ссылаются на объекты
# основной конфигурации, которых в ней нет, поэтому локально они не запускаются - отдельная строка, не «пройдено».
$integ = @(Get-ChildItem (Join-Path $Worktree 'src\extensions\Buh42_CRM_Tests\CommonModules') -Filter 'Тест_*.xml' |
    Where-Object { $_.BaseName -notlike 'Тест_Юнит_*' })
$objNames = @($changed | Where-Object { $_ -match '^src/(configuration|extensions/Buh42_CRM_Agent)/[^/]+/([^/.]+)' } |
    ForEach-Object { $Matches[2] } | Where-Object { $_ -ne 'Ext' } | Sort-Object -Unique)
$touch = 0
foreach ($i in $integ) {
    $mf = Join-Path $i.DirectoryName "$($i.BaseName)\Ext\Module.bsl"
    if ((Test-Path $mf) -and ($objNames | Where-Object { Select-String -LiteralPath $mf -SimpleMatch -Quiet -Pattern ($_ + '.') })) { $touch++ }
}
Step 'ж. Интеграционные тесты' $false -NotRun ("не запускались локально: модулей $($integ.Count), из них обращаются к измененным объектам $touch. " +
    'Причина: локальная CRM - копия прода; полный набор идет только на тестовой базе, собранной из ветки, как на CI.')

# --- (е) тест, падающий на старом коде, и независимое ревью - отметки человека/агента
Step 'е1. Тест падает на старом коде' ([bool]$FailingTest) $(if ($FailingTest) { $FailingTest } else { 'не отмечено (-FailingTest): напоминание - тест должен падать без правки' })
# Ревью засчитывается только с итогом «чисто» последнего круга итогового ревью: «исправлено» не засчитывается (№60).
$revOk = $Review -match '^\d+\s*:\s*(чисто|clean)'
$revText = $(if ($Review) { "раунд и итог: $Review" + $(if (-not $revOk) { ' (итог не «чисто»: нужен чистый круг после исправлений)' } else { '' }) } else { 'не отмечено (-Review "<раунд>:чисто") - не готово' })
# Закрытие находок (№186, мера Р4): с круга 2 итогового ревью - отчёты всех кругов (-ReviewRounds), каждая «Н№» закрыта
# правкой с тестом или решением пользователя; ветки до проверки - только если отчёты даны.
$revRound = if ($Review -match '^(\d+)') { [int]$Matches[1] } else { 0 }
$ReviewRounds = @($ReviewRounds | ForEach-Object { $_ -split ',' } | Where-Object { $_ -and $_.Trim() } | ForEach-Object { $_.Trim() })   # -File передаёт список одной строкой
# Тесты, которые эта правка добавила или изменила: «Н№ закрыта … тест X» засчитывается только ими.
$azTestText = (@($added | Where-Object { $_[0] -like 'src/extensions/Buh42_CRM_Tests/*' } | ForEach-Object { $_[2] }) -join "`n") +
    "`n" + (@($azRows | Where-Object { $_.File -like 'src/extensions/Buh42_CRM_Tests/*' } | ForEach-Object { $_.Name }) -join "`n")   # и тесты, у которых изменено тело (№187)
# Строки, на которые ревьюер обязан ответить (опись, стандарты), требуют отчёты кругов и при первом круге (№187).
if ($azOk -and ($ReviewRounds.Count -or (($revRound -ge 2 -or $azAsk.Count) -and -not $OldBranch186))) {
    if ($ReviewRounds.Count -ne $revRound) { $revOk = $false; $revText += "`nотчётов кругов (-ReviewRounds): $($ReviewRounds.Count), круг $revRound - нужен отчёт каждого круга (№186)" }
    $revBad = Test-AzReviewRounds $ReviewRounds $Worktree $azTestText $FeatureJournal
    # Опасные сочетания из описи (д6 «право», «источник текста») - ответ ревьюера по каждой строке в отчётах кругов.
    $roundText = (@($ReviewRounds | Where-Object { Test-Path -LiteralPath $_ } | ForEach-Object { Get-Content -LiteralPath $_ -Raw -Encoding UTF8 }) -join "`n")
    # <клетки-е2-начало>
    # №201: строка клеток условия - по строке ответа на каждую клетку (место «файл:строка» в стольких строках отчётов)
    $rtLines = @($roundText -split "\r?\n")
    foreach ($aw in @($azAsk | Where-Object { $_ -match 'клетки условия из \d+ признаков: (\d+) клеток' })) {
        $need = [int]([regex]::Match($aw, ': (\d+) клеток').Groups[1].Value); $plc = [regex]::Match($aw, '^\s*-\s*([^\s]+:\d+)').Groups[1].Value; $pl = [regex]::Escape($plc) + '(?!\d)'
        $got = @($rtLines | Where-Object { $_ -match $pl }).Count
        if ($got -gt 0 -and $got -lt $need) { [void]$revBad.Add("  - клетки ${plc}: строк ответа $got, клеток $need (по строке на клетку, №201)") } }
    foreach ($aw in $azAsk) { if ($aw -match '^\s*-\s*([^\s]+:\d+)' -and $roundText -notmatch ([regex]::Escape($Matches[1]) + '(?!\d)')) { [void]$revBad.Add("  - нет ответа ревьюера по строке описи $($Matches[1]) (д6, №186)") } }
    # <клетки-е2-конец>
    if ($revBad.Count) { $revOk = $false; $revText += "`nнаходки не закрыты (№186):`n" + ($revBad -join "`n") } elseif ($ReviewRounds.Count) { $revText += "`nзакрытие находок по $($ReviewRounds.Count) отчётам: все закрыты" }
}
Step 'е2. Независимое ревью' $revOk $revText
# Реальный стенд (решение №34): прогон через настоящий MCP на тестовых базах и сверка с прямым чтением базы.
Step 'е3. Реальный стенд' ([bool]$RealStand.Trim()) $(if ($RealStand.Trim()) { $RealStand } else { 'не отмечено (-RealStand "<стенд>; <базы и версии>; <что вызвано>; <сверка с базой>") - не готово' })

# Порча строк (№9 реестра, шаг 4 порядка): таблица есть, снята на этом состоянии (метка @<8 знаков хеша>), в ней есть
# строки порчи и нет выживших. Число и выбор строк скрипт не проверяет - это ревью после стенда.
$mtText = 'не отмечено (-MutationTable <файл таблицы порчи>) - не готово'; $mtOk = $false
if ($MutationTable) {
    if (-not (Test-Path -LiteralPath $MutationTable)) { $mtText = "нет файла $MutationTable" }
    else {
        $mt = @(Get-Content -LiteralPath $MutationTable -Encoding UTF8)
        # Строка порчи: первая ячейка «путь.bsl:N». Выжившая: нет имени теста в последней ячейке («нет», «-», пусто) или слова «выжил», «не упал», «прошёл».
        $rows = @($mt | Where-Object { $_ -match '^\s*\|\s*[^|\s]+\.bsl:\d+\s*\|' })
        $alive = @($rows | Where-Object { $c = @(($_.Trim().Trim('|')) -split '\|'); $last = $c[$c.Count - 1].Trim()
            $c.Count -lt 3 -or $last -match '^(|нет|-|—|–)$' -or $_ -match '(?i)выжил|прош[её]л|survived|alive|passed|не\s*(упал|упад|пада|рон|лов|сраб|замет)' })
        # Порча, названная безвредной (эквивалентной), в экспортной функции доказывается по всем местам вызова (№182):
        # в строке таблицы «вызовов: N», где N - число мест вызова функции в рабочем коде (скрипт считает сам).
        $harmBad = New-Object Collections.ArrayList
        foreach ($r in @($rows | Where-Object { $_ -match '(?i)безвредн|эквивалентн|не меняет поведени' })) {
            if ($r -notmatch '^\s*\|\s*([^|\s]+\.bsl):(\d+)') { continue }
            $rf = $Matches[1]; $rl = [int]$Matches[2]; $full = Join-Path $Worktree $rf
            if (-not (Test-Path -LiteralPath $full)) { continue }
            $mLines = [IO.File]::ReadAllLines($full); $k = [Math]::Min($rl, $mLines.Count) - 1
            while ($k -ge 0 -and $mLines[$k] -notmatch '^\s*(Асинх\s+)?(Функция|Процедура)\s+([\wА-Яа-яЁё]+)\s*\(') { $k-- }
            if ($k -lt 0 -or $mLines[$k] -notmatch '\)\s*Экспорт') { continue }
            [void]($mLines[$k] -match '(Функция|Процедура)\s+([\wА-Яа-яЁё]+)'); $fnName = $Matches[2]
            $calls = @(& git -c core.quotepath=off -C $Worktree grep -n -w -F -e $fnName -- 'src/' ':!src/extensions/Buh42_CRM_Tests/' ':!src/extensions/YAXUNIT/' 2>$null |
                Where-Object { $_ -notmatch ':\d+:\s*//' -and $_ -notmatch "(Функция|Процедура)\s+$([regex]::Escape($fnName))\s*\(" })
            if ($r -notmatch "(?i)вызов(ов|а)?:\s*$($calls.Count)(?!\d)") { [void]$harmBad.Add("  - ${rf}:$rl безвредная порча в ${fnName}: мест вызова $($calls.Count), в строке нужно «вызовов: $($calls.Count)» и разбор каждого") }
        }
        $hashOk = ($mt -join "`n") -match ('@' + $StateHash.Substring(0, 8))
        # Признаки сложных условий (№186, мера А3): у нового условия из k признаков - k строк порчи на его строках, сверх предела 7.
        $condBad = if ($azConds.Count) { Test-AzConditionRows $azConds $rows } else { New-Object Collections.ArrayList }
        # <повтор-отправки-начало>
        # №205 (!237): повторная отправка - ветка уже есть на origin (пуш только вместе с запросом, №144). Клетки условий и строки
        # порчи не на задетых строках блокируют и у ветки до №186: условия всего диффа запроса от базы, а не последней правки.
        & git -C $Worktree rev-parse --verify --quiet "refs/remotes/origin/$branch" 2>$null | Out-Null
        $resend = [bool]$branch -and $branch -ne 'HEAD' -and $LASTEXITCODE -eq 0
        $condBlock = -not $OldBranch186 -or $resend
        # <повтор-отправки-конец>
        # <порча-сдвиг-начало>
        # №200 (повтор !223, !233, !237, !238: таблица от прежнего состояния кода): строка порчи указывает на строку кода (не пустую,
        # не комментарий) в методе, который запрос задел сейчас; иначе таблица снята с другого кода - метка хеша без новой серии не спасает.
        $staleRows = New-Object Collections.ArrayList
        foreach ($r0 in $rows) {
            if ($r0 -notmatch '^\s*\|\s*([^|\s]+\.bsl):(\d+)\s*\|') { continue }
            $rf0 = $Matches[1]; $rl0 = [int]$Matches[2]; $ls0 = Read-D6Lines $rf0; $ok0 = $false
            if ($addedByFile.ContainsKey($rf0) -and $rl0 -ge 1 -and $rl0 -le $ls0.Count -and $ls0[$rl0 - 1] -notmatch '^\s*($|//)') {
                # строка в методе, который запрос задел (порча незадетой строки задетого метода и строк многострочного условия законна)
                $q0 = $rl0 - 1; while ($q0 -gt 0 -and $ls0[$q0] -notmatch '^\s*(Асинх\s+)?(Процедура|Функция)\s') { $q0-- }
                $e0 = $rl0 - 1; while ($e0 + 1 -lt $ls0.Count -and $ls0[$e0] -notmatch '^\s*Конец(Процедуры|Функции)') { $e0++ }
                for ($k0 = $q0; $k0 -le $e0; $k0++) { if ($addedByFile[$rf0].Contains($k0)) { $ok0 = $true; break } }
            }
            if (-not $ok0) { [void]$staleRows.Add("  - ${rf0}:$rl0") }
        }
        # <порча-сдвиг-конец>
        $mtOk = $hashOk -and $rows.Count -gt 0 -and $alive.Count -eq 0 -and $harmBad.Count -eq 0 -and (-not $condBlock -or ($condBad.Count -eq 0 -and $staleRows.Count -eq 0))
        $mtText = "файл: $MutationTable; строк порчи: $($rows.Count); выжило: $($alive.Count); метка состояния @$($StateHash.Substring(0, 8)): $(if ($hashOk) { 'есть' } else { 'НЕТ (таблица снята на другом состоянии или без метки)' })" +
            $(if ($alive.Count) { "`n" + (($alive | Select-Object -First 20) -join "`n") } else { '' }) +
            $(if ($harmBad.Count) { "`nбезвредная порча без разбора всех мест вызова (№182):`n" + ($harmBad -join "`n") } else { '' }) +
            $(if ($staleRows.Count) { "`nстроки порчи не на задетых строках - таблица от другого состояния кода (№200)$(if (-not $condBlock) { ', ветка до проверки - не блокирует' }):`n" + (@($staleRows | Select-Object -First 20) -join "`n") } else { '' }) +
            $(if ($condBad.Count) { "`nусловия без порчи каждого признака (№186)$(if (-not $condBlock) { ', ветка до проверки - не блокирует' }):`n" + ($condBad -join "`n") } else { '' }) +
            $(if ($resend -and $OldBranch186) { "`nповторная отправка: условия всего запроса от базы блокируют и у ветки до №186 (№205); строки прошлой серии на неизменённых строках переносятся в таблицу" } else { '' })
    }
}
Step 'е4. Порча строк' $mtOk $mtText
# Покрытие (№19): coverage-check.ps1 отдельным процессом (он завершается через exit); непокрытая строка допустима,
# только если названа в -CoverageExceptions.
$cvText = 'не отмечено (-CoverageXml <genericCoverage XML>) - не готово'; $cvOk = $false
if ($CoverageXml) {
    # Скрипт покрытия лежит в proverka\coverage (рядом с папкой скриптов); старое место - для копий, где он рядом.
    $cvScript = Join-Path (Split-Path $Tools) 'coverage\coverage-check.ps1'
    if (-not (Test-Path $cvScript)) { $cvScript = Join-Path $Tools 'coverage\coverage-check.ps1' }
    if (-not (Test-Path -LiteralPath $cvScript)) { $cvText = "нет скрипта $cvScript" }
    else {
        $cvOut = @(& (Get-Process -Id $PID).Path -NoProfile -ExecutionPolicy Bypass -File $cvScript -Base $Base -Worktree $Worktree -Coverage $CoverageXml 2>&1 | ForEach-Object { "$_" })
        $cvCode = $LASTEXITCODE
        $i = [Array]::IndexOf($cvOut, 'НЕПОКРЫТО:')
        $miss = if ($i -ge 0 -and $i -lt $cvOut.Count - 1) { @($cvOut[($i + 1)..($cvOut.Count - 1)] | Where-Object { $_ }) } else { @() }
        $exc = @($CoverageExceptions -split ';' | ForEach-Object { ($_.Trim() -split '\s')[0] } | Where-Object { $_ })
        $notExcused = @($miss | Where-Object { $exc -notcontains $_ })
        # <покрытие-недостижимое-начало>
        # №205 (!237): недостижимый код удаляется, в исключения покрытия не принимается.
        # Закрывающая строка блока (Конец…) после безусловного Возврат - разрешённый вид (шаг 4-5), её причина может звать её недостижимой.
        $cvUnreach = @($CoverageExceptions -split ';' | Where-Object { $_ -match '(?i)недостиж|не\s+достиж|unreachable|никогда\s+не\s+(выполн|исполн)|не\s+выполняется' } | ForEach-Object { $_.Trim() } | Where-Object {
            $ue = ($_ -split '\s')[0]; $um = [regex]::Match($ue, '^(.+):(\d+)$'); $uf = if ($um.Success) { Join-Path $Worktree $um.Groups[1].Value } else { '' }
            $uok = $false
            if ($uf -and (Test-Path -LiteralPath $uf)) {
                $ul = [IO.File]::ReadAllLines($uf); $ui = [int]$um.Groups[2].Value - 1
                if ($ui -ge 1 -and $ui -lt $ul.Count -and $ul[$ui] -match '^\s*(Конец[А-Яа-я]*|End[A-Za-z]*)\b') {
                    $up = $ui - 1; while ($up -ge 0 -and $ul[$up] -match '^\s*($|//)') { $up-- }
                    $uok = $up -ge 0 -and $ul[$up] -match '^\s*(Возврат|Return)\b' } }
            -not $uok })
        # <покрытие-недостижимое-конец>
        $cvOk = ($cvCode -eq 0 -or ($cvCode -eq 1 -and $miss.Count -gt 0 -and $notExcused.Count -eq 0)) -and $cvUnreach.Count -eq 0
        $cvText = "код coverage-check: $cvCode; непокрыто: $($miss.Count), без исключения: $($notExcused.Count)`n" + (($cvOut | Select-Object -First 3) -join "`n") +
            $(if ($notExcused.Count) { "`nбез исключения:`n" + (($notExcused | Select-Object -First 30 | ForEach-Object { "  - $_" }) -join "`n") } else { '' }) +
            $(if ($miss.Count -and $CoverageExceptions) { "`nисключения: $CoverageExceptions" } else { '' }) +
            $(if ($cvUnreach.Count) { "`nнедостижимый код в исключениях - удалить его, а не исключать (№205):`n" + (($cvUnreach | ForEach-Object { "  - $_" }) -join "`n") } else { '' })
    }
}
Step 'е5. Покрытие' $cvOk $cvText

# --- отчет
if ($ScriptErrors.Count) { Step 'з. Ошибки выполнения скрипта' $false ("ошибок: $($ScriptErrors.Count) - шаги рядом с ними могли показать «пройден» без проверки`n" + (@($ScriptErrors | Select-Object -First 15 | ForEach-Object { "  - $_" }) -join "`n")) }
$ready = -not ($Steps.Keys | Where-Object { Test-StepBlocks $Steps[$_] $_ })
# Статические шаги (№185): всё, кроме загрузки, базы, тестов и отметок е/ж - их проходят до ревью кода (шаг 3а).
$staticNames = @($Steps.Keys | Where-Object { $_ -notmatch '^(в\.|г\.|е|ж\.|Загрузка)' })
$staticOk = -not ($staticNames | Where-Object { Test-StepBlocks $Steps[$_] $_ })
$date = Get-Date -Format 'yyyy-MM-dd_HHmm'
$file = Join-Path $Reports "$safeBranch-$date.md"
$md = @("# Проверка до коммита: $branch", '', "- Рабочая копия: $Worktree", "- База: $Base", "- Дата: $(Get-Date -Format 'yyyy-MM-dd HH:mm')",
    "- Хеш состояния: $StateHash", "- BSL LS: $(Split-Path $BslJar -Leaf), правила - $(Split-Path $BslRules -Leaf) рядом со скриптом (пределы параметров метода 7 и 3 со значениями по умолчанию), остальное по умолчанию",
    "- Итог: **$(if ($ready) { 'готово к коммиту' } else { 'не готово' })**", "- Статические шаги (до ревью кода, №185): **$(if ($staticOk) { 'пройдены' } else { 'НЕ пройдены' })**$(if ($StaticOnly) { ' - запуск -StaticOnly, база и тесты не запускались' } else { '' })",
    '', '| Шаг | Результат |', '|---|---|')
foreach ($k in $Steps.Keys) { $md += "| $k | $(Get-StepMark $Steps[$k] $k) |" }
$md += ''
foreach ($k in $Steps.Keys) { $md += "## $k"; $md += ''; $md += $Steps[$k].Text; $md += '' }
[IO.File]::WriteAllLines($file, $md, $Utf8)
# Шаги в JSON - для -ReuseReport (тот же хеш - шаги а-д не повторяются).
$stepsJson = @($Steps.Keys | ForEach-Object { @{ Name = $_; Ok = $Steps[$_].Ok; NotRun = $Steps[$_].NotRun; Text = $Steps[$_].Text } })
[IO.File]::WriteAllText(($file -replace '[.]md$', '.json'), (@{ Hash = $StateHash; Base = $Base; Commit = ((& git -C $Worktree rev-parse HEAD 2>$null) -join ''); Report = (Split-Path $file -Leaf); Steps = $stepsJson
    Failures = @($script:AllFailures); FailureKeys = @($script:FailureKeys) } | ConvertTo-Json -Depth 5), $Utf8)
if ($KeepWork) { "work=$Work" } else { Remove-Item -Recurse -Force -LiteralPath $Work -ErrorAction SilentlyContinue }
& git -C $Worktree worktree prune 2>$null | Out-Null   # №185: временная копия базы для анализатора не остаётся и при сбое шага «б»
"report=$file"
"hash=$StateHash"
"ready=$ready"
"static=$(if ($staticOk) { 'ok' } else { 'FAIL' })"
foreach ($k in $Steps.Keys) { "$k=$(if ($Steps[$k].Ok) { 'ok' } elseif (-not (Test-StepBlocks $Steps[$k] $k)) { 'notrun' } else { 'FAIL' })" }
