param([string]$Ext = 'Buh42_CRM_Agent,Buh42_CRM_Tests', [switch]$Checks, [string]$CrmUser = '')
# Локальная CRM (Documents\tardis): загрузка расширений из worktree feature/mcp-ut-configs, проверки, YaXUnit (Tormozit выкл/вкл).
$sp = 'C:\Users\user\AppData\Local\Temp\claude\1c2394b16b587ece\1d08e846-7109-414f-95c2-6755c5f16c20\scratchpad'
$v8 = 'C:\Program Files (x86)\1cv8\8.5.4.1306\bin\1cv8.exe'
$L = 'C:\projects\buh42-crm-mcp-ut\src'; $ps32 = 'C:\Windows\SysWOW64\WindowsPowerShell\v1.0\powershell.exe'
$conn = @('DESIGNER', '/F', '"C:\Users\user\Documents\tardis"', '/N"' + $CrmUser + '"', '/DisableStartupDialogs')
foreach ($e in ($Ext -split ',' | Where-Object { $_ })) {
  $p = Start-Process -FilePath $v8 -ArgumentList ($conn + @('/Out', "`"$sp\ut-ext-$e.log`"", '/LoadConfigFromFiles', "`"$L\extensions\$e`"", '-Extension', $e)) -Wait -PassThru -WindowStyle Hidden; "$e load exit=$($p.ExitCode)"
  if ($p.ExitCode -ne 0) { Get-Content "$sp\ut-ext-$e.log" -Encoding UTF8; return }
  $p = Start-Process -FilePath $v8 -ArgumentList ($conn + @('/Out', "`"$sp\ut-extupd-$e.log`"", '/UpdateDBCfg', '-Extension', $e)) -Wait -PassThru -WindowStyle Hidden; "$e upd exit=$($p.ExitCode)"
  if ($p.ExitCode -ne 0) { Get-Content "$sp\ut-extupd-$e.log" -Encoding UTF8; return }
}
if ($Checks) {
  foreach ($e in 'Buh42_CRM_Agent', 'Buh42_CRM_Tests') {
    $p = Start-Process -FilePath $v8 -ArgumentList ($conn + @('/Out', "`"$sp\ut-chk-$e.log`"", '/CheckModules', '-ThinClient', '-Server', '-ExternalConnection', '-Extension', $e)) -Wait -PassThru -WindowStyle Hidden
    "checkmodules $e exit=$($p.ExitCode) " + (Get-Content "$sp\ut-chk-$e.log" -Encoding UTF8 | Select-Object -First 8 | Out-String)
  }
  $p = Start-Process -FilePath $v8 -ArgumentList ($conn + @('/Out', "`"$sp\ut-checkconfig.log`"", '/CheckConfig', '-ConfigLogIntegrity', '-IncorrectReferences', '-ThinClient', '-Server', '-ExternalConnection', '-ExtendedModulesCheck', '-CheckUseModality', '-CheckUseSynchronousCalls', '-UnreferenceProcedures', '-HandlersExistence', '-EmptyHandlers', '-AllExtensions')) -Wait -PassThru -WindowStyle Hidden
  "checkconfig exit=$($p.ExitCode)"; Get-Content "$sp\ut-checkconfig.log" -Encoding UTF8 | Select-String -Pattern 'bca_|Buh42_CRM_Agent|Тест_Юнит_MCP' | ForEach-Object { $_.Line } | Group-Object | ForEach-Object { "$($_.Count) x $($_.Name)" }
}
& $ps32 -NoProfile -ExecutionPolicy Bypass -File "$sp\ext-active.ps1" -Mode off | Out-Null
Remove-Item "$sp\yax-report.xml", "$sp\yax-exit.txt", "$sp\yax-log.txt" -ErrorAction SilentlyContinue
$p = Start-Process -FilePath $v8 -ArgumentList @('ENTERPRISE', '/F', '"C:\Users\user\Documents\tardis"', '/N"' + $CrmUser + '"', '/DisableStartupDialogs', '/DisableStartupMessages', '/AllowExecuteScheduledJobs', '-Off', '/Out', "`"$sp\yax-out.log`"", "/C`"RunUnitTests=$sp\yax.json`"") -PassThru -WindowStyle Minimized
if (-not $p.WaitForExit(600000)) { 'TIMEOUT'; Stop-Process -Id $p.Id -Force }
& $ps32 -NoProfile -ExecutionPolicy Bypass -File "$sp\ext-active.ps1" -Mode on | Out-Null
if (Test-Path "$sp\yax-report.xml") { [xml]$x = Get-Content "$sp\yax-report.xml" -Raw -Encoding UTF8; $x.SelectNodes("//*[local-name()='testsuite']") | ForEach-Object { "$($_.name): tests=$($_.tests) failures=$($_.failures) errors=$($_.errors) skipped=$($_.skipped)" }; $x.SelectNodes("//*[local-name()='failure' or local-name()='error']") | ForEach-Object { $_.ParentNode.name + ' :: ' + (($_.message) -replace '\s+', ' ').Substring(0, [Math]::Min(300, $_.message.Length)) } } else { 'no report'; Get-Content "$sp\yax-out.log" -Encoding UTF8 -ErrorAction SilentlyContinue; Get-Content "$sp\yax-log.txt" -Encoding UTF8 -ErrorAction SilentlyContinue | Select-Object -Last 20 }
& $ps32 -NoProfile -ExecutionPolicy Bypass -File "$sp\ext-active.ps1" -Mode show | Select-String Tormozit
