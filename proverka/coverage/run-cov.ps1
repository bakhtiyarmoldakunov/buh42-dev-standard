param([string]$Ib, [string]$W, [string]$Out, [switch]$NoCoverage, [int]$Port = 0)
# Прогон юнит-тестов YAxUnit (Тест_Юнит_*) в копии базы стенда; с покрытием - через dbgs + Coverage41C.
# Код 0 - тесты выполнялись, 2 - отчета YAxUnit нет или в нем ноль тестов (покрытие по такому прогону считать нельзя).
# Рядом с файлом покрытия пишется отметка <Out>.tests.txt (tests=N failed=M): ее требует coverage-check.ps1.
[Console]::OutputEncoding = New-Object Text.UTF8Encoding $false
$Bin = 'C:\Program Files (x86)\1cv8\8.5.4.1306\bin'
$Cov = 'C:\Tools\1c-ai\coverage41c\Coverage41C-2.8.0\bin\Coverage41C.bat'
$env:JAVA_HOME = 'C:\Program Files\1C\1CE\components\axiom-jdk-full-25.0.4+5-x86_64'   # плагины EDT 2026.2 собраны под Java 25
$env:EDT_LOCATION = 'C:\Program Files\1C\1CE\components\1c-edt-2026.2.2+21-x86_64\plugins'
# Порт отладки - свой у каждой задачи (№176): -Port, иначе из пути рабочей копии (1551-1649, у одной копии всегда один).
# Занятый порт - отказ: второй замер не встаёт поверх чужого, а stop по своему адресу не трогает чужой. DefAlias не менять (покрытие 0).
if (-not $Port) { $h = 0; foreach ($ch in ([IO.Path]::GetFullPath($W).ToLowerInvariant()).ToCharArray()) { $h = ($h * 31 + [int]$ch) % 99991 }; $Port = 1551 + ($h % 99) }
if (-not $NoCoverage -and @(Get-NetTCPConnection -LocalPort $Port -State Listen -ErrorAction SilentlyContinue).Count) {
    "ОШИБКА: порт $Port занят (идёт другой замер или чужой dbgs) - укажите свободный -Port"; exit 3 }
"порт отладки: $Port"
$Url = "http://127.0.0.1:$Port"
$Work = Join-Path (Split-Path $Ib) ('run-' + (Get-Date -Format 'HHmmss')); New-Item -ItemType Directory -Force $Work | Out-Null
if ($Out) { $od = Split-Path -Parent $Out; if ($od) { New-Item -ItemType Directory -Force $od | Out-Null } }   # без папки инструмент покрытия зависает
if ($Out) { Remove-Item -LiteralPath $Out, "$Out.tests.txt" -Force -ErrorAction SilentlyContinue }   # старый замер не должен сойти за новый
$mods = @(Get-ChildItem "$W\src\extensions\Buh42_CRM_Tests\CommonModules" -Filter 'Тест_Юнит_*.xml' | ForEach-Object BaseName)
$cfg = @{ filter = @{ modules = $mods }; reportFormat = 'jUnit'; reportPath = "$Work\r.xml"; closeAfterTests = $true; showReport = $false
    exitCode = "$Work\e.txt"; logging = @{ enable = (-not $env:BUH42_YAX_NOLOG); file = "$Work\y.txt" } } | ConvertTo-Json -Depth 5
[IO.File]::WriteAllText("$Work\y.json", $cfg, (New-Object Text.UTF8Encoding $false))
$a = @('ENTERPRISE', '/F', "`"$Ib`"", '/N"Andrey_D_Beta"', '/DisableStartupDialogs', '/DisableStartupMessages', '/AllowExecuteScheduledJobs', '-Off',
    '/Out', "`"$Work\out.log`"", "/C`"RunUnitTests=$Work\y.json`"")
$dbgs = $null; $cp = $null
try {
    if (-not $NoCoverage) {
        $dbgs = Start-Process "$Bin\dbgs.exe" -ArgumentList @('--addr=127.0.0.1', "--port=$Port") -PassThru -WindowStyle Hidden
        Start-Sleep 3
        $ext = foreach ($e in 'Buh42_CRM_Agent', 'Buh42_CRM_Bank', 'ApiMCP', 'Buh42_CRM_Tests') { "--extension=$e=extensions\$e" }
        $cp = Start-Process cmd.exe -ArgumentList (@('/c', "`"`"$Cov`" start -i DefAlias -u $Url -P `"$W\src`" -s configuration $ext -o `"$Out`" > `"$Work\cov.log`" 2>&1`"")) -PassThru -WindowStyle Hidden
        for ($i = 0; $i -lt 60 -and -not ((Get-Content "$Work\cov.log" -Raw -ErrorAction SilentlyContinue) -match '(?i)watching|started|ready|connected'); $i++) { Start-Sleep 2 }
        "coverage41c: " + ((Get-Content "$Work\cov.log" -ErrorAction SilentlyContinue | Select-Object -Last 3) -join ' | ')
        $a += @('/DEBUG', '-http', '-attach', '/DEBUGGERURL', $Url)
    }
    $t0 = Get-Date
    $p = Start-Process "$Bin\1cv8.exe" -ArgumentList $a -PassThru -WindowStyle Hidden
    if (-not $p.WaitForExit(2400000)) { 'TIMEOUT'; Stop-Process -Id $p.Id -Force }
    "тесты: $([int]((Get-Date) - $t0).TotalSeconds) с, код $(Get-Content "$Work\e.txt" -ErrorAction SilentlyContinue)"
    if (-not $NoCoverage) {
        & cmd.exe /c "`"$Cov`" dump -i DefAlias -u $Url 2>&1"
        Start-Sleep 5
        & cmd.exe /c "`"$Cov`" stop -i DefAlias -u $Url 2>&1"
        Start-Sleep 5
        "покрытие: $(if (Test-Path $Out) { (Get-Item $Out).Length } else { 'нет файла' })"
        Get-Content "$Work\cov.log" -ErrorAction SilentlyContinue | Select-Object -Last 8
    }
} finally {
    if ($cp -and -not $cp.HasExited) { Get-CimInstance Win32_Process -Filter "ParentProcessId=$($cp.Id)" | ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }; Stop-Process -Id $cp.Id -Force -ErrorAction SilentlyContinue }
    if ($dbgs -and -not $dbgs.HasExited) { Stop-Process -Id $dbgs.Id -Force }
}
$tests = 0; $failed = 0
if (Test-Path "$Work\r.xml") {
    [xml]$x = Get-Content "$Work\r.xml" -Raw -Encoding UTF8
    $tc = $x.SelectNodes("//*[local-name()='testcase']"); $bad = $x.SelectNodes("//*[local-name()='failure' or local-name()='error']")
    $tests = $tc.Count; $failed = $bad.Count
    "тестов: $tests, упало: $failed"
    $bad | Select-Object -First 15 | ForEach-Object { '  FAIL ' + $_.ParentNode.name }
} else { 'отчета нет'; Get-Content "$Work\y.txt", "$Work\out.log" -Encoding UTF8 -ErrorAction SilentlyContinue | Select-Object -Last 15 }
if ($Out) { [IO.File]::WriteAllText("$Out.tests.txt", "tests=$tests failed=$failed", (New-Object Text.UTF8Encoding $false)) }
"work=$Work"
if ($tests -eq 0) { 'ОШИБКА: тесты не выполнялись (отчета YAxUnit нет или в нем ноль тестов); покрытие по этому прогону считать нельзя'; exit 2 }
exit 0
