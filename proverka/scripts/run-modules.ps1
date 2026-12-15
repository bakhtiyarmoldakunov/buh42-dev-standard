param([Parameter(Mandatory = $true)][string]$Worktree, [Parameter(Mandatory = $true)][string]$Modules, [string]$Filter = '', [string]$Only = '')
# Загрузка расширений рабочей копии в локальную CRM и прогон указанных тестовых модулей; вывод упавших тестов с текстом.
# -Only "Модуль.Тест,Модуль.Тест" - прогнать только эти тесты (filter.tests YAxUnit), а не модули целиком.
[Console]::OutputEncoding = New-Object Text.UTF8Encoding $false
$Tools = $PSScriptRoot
$V8 = Join-Path $(if ($env:BUH42_V8_BIN) { $env:BUH42_V8_BIN } else { 'C:\Program Files (x86)\1cv8\8.5.4.1306\bin' }) '1cv8.exe'
$Ps32 = 'C:\Windows\SysWOW64\WindowsPowerShell\v1.0\powershell.exe'
$Ib = $(if ($env:BUH42_CRM_IB) { $env:BUH42_CRM_IB } else { 'C:\Users\user\Documents\tardis' }); $IbUser = $(if ($env:BUH42_CRM_USER) { $env:BUH42_CRM_USER } else { 'Andrey_D_Beta' })
$Conn = @('DESIGNER', '/F', "`"$Ib`"", "/N`"$IbUser`"", '/DisableStartupDialogs')
$Work = Join-Path $env:TEMP ('run-modules-' + [guid]::NewGuid().ToString('N').Substring(0, 8)); New-Item -ItemType Directory -Force $Work | Out-Null
foreach ($e in 'Buh42_CRM_Agent', 'Buh42_CRM_Tests') {
    $p = Start-Process $V8 -ArgumentList ($Conn + @('/Out', "`"$Work\l-$e.log`"", '/LoadConfigFromFiles', "`"$Worktree\src\extensions\$e`"", '-Extension', $e)) -Wait -PassThru -WindowStyle Hidden
    $q = Start-Process $V8 -ArgumentList ($Conn + @('/Out', "`"$Work\u-$e.log`"", '/UpdateDBCfg', '-Extension', $e)) -Wait -PassThru -WindowStyle Hidden
    "$e загрузка $($p.ExitCode), обновление $($q.ExitCode)"
}
$rep = "$Work\r.xml"
$flt = @{ modules = @($Modules -split ',') }; if ($Only) { $flt.tests = @($Only -split ',' | ForEach-Object { $_.Trim() }) }
$cfg = @{ filter = $flt; reportFormat = 'jUnit'; reportPath = $rep; closeAfterTests = $true; showReport = $false
    exitCode = "$Work\e.txt"; logging = @{ enable = (-not $env:BUH42_YAX_NOLOG); file = "$Work\y.txt" } } | ConvertTo-Json -Depth 5
[IO.File]::WriteAllText("$Work\y.json", $cfg, (New-Object Text.UTF8Encoding $false))
& $Ps32 -NoProfile -ExecutionPolicy Bypass -File (Join-Path $Tools 'tormozit.ps1') -Mode off | Out-Null
try {
    $p = Start-Process $V8 -ArgumentList @('ENTERPRISE', '/F', "`"$Ib`"", "/N`"$IbUser`"", '/DisableStartupDialogs', '/DisableStartupMessages', '/AllowExecuteScheduledJobs', '-Off', "/C`"RunUnitTests=$Work\y.json`"") -PassThru -WindowStyle Hidden
    if (-not $p.WaitForExit(1800000)) { Stop-Process -Id $p.Id -Force }
} finally { & $Ps32 -NoProfile -ExecutionPolicy Bypass -File (Join-Path $Tools 'tormozit.ps1') -Mode on | Out-Null }
if (-not (Test-Path $rep)) { 'отчета нет'; Get-Content "$Work\y.txt" -Encoding UTF8 -ErrorAction SilentlyContinue | Select-Object -Last 15; return }
[xml]$x = Get-Content $rep -Raw -Encoding UTF8
foreach ($tc in $x.SelectNodes("//*[local-name()='testcase']")) {
    $bad = $tc.SelectNodes("*[local-name()='failure' or local-name()='error']")
    if ($bad.Count -and ($Filter -eq '' -or $tc.name -like "*$Filter*")) {
        $m = ($bad[0].GetAttribute('message') + ' ' + $bad[0].InnerText) -replace '\s+', ' '
        "FAIL $($tc.name)`n     $($m.Substring(0, [Math]::Min(1500, $m.Length)))"
    }
}
foreach ($s in $x.SelectNodes("//*[local-name()='testsuite']")) { "модуль $($s.name): $($s.SelectNodes("*[local-name()='testcase']").Count)" }
"тестов: $($x.SelectNodes("//*[local-name()='testcase']").Count)"
Remove-Item -Recurse -Force -LiteralPath $Work -ErrorAction SilentlyContinue
