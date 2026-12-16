param(
    [Parameter(Mandatory = $true)][string]$Worktree,   # рабочая копия ветки
    [string]$RevertFrom = 'HEAD',                     # откуда старый код: HEAD или путь к рабочей копии ветки-родителя
    [Parameter(Mandatory = $true)][string]$Modules,   # тестовые модули через запятую
    [Parameter(Mandatory = $true)][string]$Tests,     # процедуры тестов ветки через запятую (должны упасть без правки)
    [string]$MainLoadScript = '',                     # загрузка основной конфигурации из рабочей копии (если ветка ее меняет)
    [string]$RestoreMainScript = ''                   # после проверки - вернуть основную конфигурацию локальной CRM
)
# Доказательство «тест падает на старом коде»: код ветки (все измененные файлы, кроме тестового расширения) временно
# заменяется старой версией, тесты ветки остаются; загрузка и прогон; затем файлы возвращаются байт в байт (в finally),
# загрузка и прогон повторяются - тесты должны пройти. Ничего не коммитится.
$ErrorActionPreference = 'Continue'
[Console]::OutputEncoding = New-Object Text.UTF8Encoding $false
$Tools = $PSScriptRoot
$V8 = Join-Path $(if ($env:BUH42_V8_BIN) { $env:BUH42_V8_BIN } else { 'C:\Program Files (x86)\1cv8\8.5.4.1306\bin' }) '1cv8.exe'
$Ps32 = 'C:\Windows\SysWOW64\WindowsPowerShell\v1.0\powershell.exe'
$Ib = $(if ($env:BUH42_CRM_IB) { $env:BUH42_CRM_IB } else { 'C:\Users\user\Documents\tardis' }); $IbUser = $(if ($env:BUH42_CRM_USER) { $env:BUH42_CRM_USER } else { 'Andrey_D_Beta' })
$Conn = @('DESIGNER', '/F', "`"$Ib`"", "/N`"$IbUser`"", '/DisableStartupDialogs')
$Work = Join-Path $env:TEMP ('prove-failing-' + [guid]::NewGuid().ToString('N').Substring(0, 8))
New-Item -ItemType Directory -Force $Work | Out-Null
$Utf8 = New-Object Text.UTF8Encoding $false

function Changed-Files {
    $a = @(& git -c core.quotepath=off -C $Worktree diff --name-only) + @(& git -c core.quotepath=off -C $Worktree ls-files --others --exclude-standard)
    $a | Where-Object { $_ -and $_ -notlike 'src/extensions/Buh42_CRM_Tests/*' }
}
function Load-All([string]$tag) {
    foreach ($e in 'Buh42_CRM_Agent', 'Buh42_CRM_Tests') {
        $p = Start-Process -FilePath $V8 -ArgumentList ($Conn + @('/Out', "`"$Work\load-$tag-$e.log`"", '/LoadConfigFromFiles', "`"$Worktree\src\extensions\$e`"", '-Extension', $e)) -Wait -PassThru -WindowStyle Hidden
        $q = Start-Process -FilePath $V8 -ArgumentList ($Conn + @('/Out', "`"$Work\upd-$tag-$e.log`"", '/UpdateDBCfg', '-Extension', $e)) -Wait -PassThru -WindowStyle Hidden
        "  $tag $e загрузка $($p.ExitCode), обновление $($q.ExitCode)"
    }
    if ($MainLoadScript) { $o = & $MainLoadScript 2>&1 | Out-String; "  $tag основная: " + $(if ($o -match 'load exit=0' -and $o -match 'updatedb exit=0') { 'загружена' } else { 'ОШИБКА загрузки' }) }
}
function Run-Tests([string]$tag) {
    $rep = "$Work\yax-$tag.xml"
    $cfg = @{ filter = @{ modules = @($Modules -split ',') }; reportFormat = 'jUnit'; reportPath = $rep; closeAfterTests = $true; showReport = $false
        exitCode = "$Work\yax-$tag-exit.txt"; logging = @{ enable = (-not $env:BUH42_YAX_NOLOG); file = "$Work\yax-$tag-log.txt" } } | ConvertTo-Json -Depth 5
    [IO.File]::WriteAllText("$Work\yax-$tag.json", $cfg, $Utf8)
    & $Ps32 -NoProfile -ExecutionPolicy Bypass -File (Join-Path $Tools 'tormozit.ps1') -Mode off | Out-Null
    try {
        $p = Start-Process -FilePath $V8 -ArgumentList @('ENTERPRISE', '/F', "`"$Ib`"", "/N`"$IbUser`"", '/DisableStartupDialogs', '/DisableStartupMessages', '/AllowExecuteScheduledJobs', '-Off',
            "/C`"RunUnitTests=$Work\yax-$tag.json`"") -PassThru -WindowStyle Hidden
        if (-not $p.WaitForExit(1800000)) { Stop-Process -Id $p.Id -Force }
    } finally { & $Ps32 -NoProfile -ExecutionPolicy Bypass -File (Join-Path $Tools 'tormozit.ps1') -Mode on | Out-Null }
    if (-not (Test-Path $rep)) { Write-Host "  $tag`: отчета YaXUnit нет"; return @{} }
    [xml]$x = Get-Content $rep -Raw -Encoding UTF8
    $res = @{}
    foreach ($tc in $x.SelectNodes("//*[local-name()='testcase']")) {
        $bad = $tc.SelectNodes("*[local-name()='failure' or local-name()='error']").Count -gt 0
        $res[[string]$tc.GetAttribute('classname') + ' ' + [string]$tc.name] = -not $bad   # ключ - «Модуль.Метод описание»: -Tests принимает и имя процедуры теста, и часть описания
        if ($bad -and $tag -eq 'старый-код') {   # текст падения нужен для сверки с ожиданием tester-1c (шаг 4 порядка)
            $f = $tc.SelectSingleNode("*[local-name()='failure' or local-name()='error']")
            $m = (([string]$f.GetAttribute('message') + ' ' + [string]$f.InnerText) -replace '\s+', ' ').Trim()
            if ($m.Length -gt 400) { $m = $m.Substring(0, 400) }
            Write-Host "    падение на старом коде: $($tc.name): $m"
        }
    }
    Write-Host "  $tag`: тестов $($res.Count), упало $(@($res.Values | Where-Object { -not $_ }).Count)"
    return $res
}

$files = @(Changed-Files)
$backup = @{}
"Ветка: $Worktree; старый код: $RevertFrom; файлов кода: $($files.Count)"
try {
    foreach ($f in $files) {
        $full = Join-Path $Worktree $f
        $backup[$f] = if (Test-Path -LiteralPath $full) { [IO.File]::ReadAllBytes($full) } else { $null }
        if ($RevertFrom -eq 'HEAD') {
            $tmp = "$Work\old.bin"
            & cmd /c "git -c core.quotepath=off -C `"$Worktree`" show `"HEAD:$f`" > `"$tmp`" 2>nul"
            if ($LASTEXITCODE -eq 0) { [IO.File]::WriteAllBytes($full, [IO.File]::ReadAllBytes($tmp)) } else { Remove-Item -LiteralPath $full -Force }
        } else {
            $src = Join-Path $RevertFrom $f
            # Нового в ветке файла (объекта) у родителя нет: на время проверки файл убирается - Configuration.xml родителя
            # на него не ссылается.
            if (Test-Path -LiteralPath $src) { [IO.File]::WriteAllBytes($full, [IO.File]::ReadAllBytes($src)) } else { Remove-Item -LiteralPath $full -Force }
        }
    }
    Load-All 'старый-код'
    $old = Run-Tests 'старый-код'
} finally {
    foreach ($f in $backup.Keys) {
        $full = Join-Path $Worktree $f
        if ($null -eq $backup[$f]) { continue }
        New-Item -ItemType Directory -Force (Split-Path $full) | Out-Null
        [IO.File]::WriteAllBytes($full, $backup[$f])
    }
    "Файлы ветки возвращены: $($backup.Count)"
}
Load-All 'правка'
$new = Run-Tests 'правка'
if ($RestoreMainScript) { [void](& $RestoreMainScript 2>&1); '  основная конфигурация локальной CRM возвращена' }
"Итог по тестам ветки (старый код -> правка):"
$proved = $true
foreach ($t in ($Tests -split ',')) {
    $keyOld = @($old.Keys | Where-Object { $_ -like "*$t*" }); $keyNew = @($new.Keys | Where-Object { $_ -like "*$t*" })
    $o = if ($keyOld.Count) { if (@($keyOld | Where-Object { -not $old[$_] }).Count) { 'падает' } else { 'проходит' } } else { 'не найден' }
    $n = if ($keyNew.Count) { if (@($keyNew | Where-Object { -not $new[$_] }).Count) { 'падает' } else { 'проходит' } } else { 'не найден' }
    "  $t`: $o -> $n"
    $proved = $proved -and $o -eq 'падает' -and $n -eq 'проходит'
}
"proved=$proved"
Remove-Item -Recurse -Force -LiteralPath $Work -ErrorAction SilentlyContinue
