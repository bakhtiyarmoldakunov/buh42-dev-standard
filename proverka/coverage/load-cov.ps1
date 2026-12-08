param([string]$Ib, [string]$W, [switch]$SnyatBezopasnyRezhim)
# -Ib - каталог КОПИИ базы стенда (не файл .1CD). Убирает Tormozit и ТардисТесты, грузит основную конфигурацию и расширения рабочей копии.
# -SnyatBezopasnyRezhim - снять безопасный режим у YAXUNIT и Buh42_CRM_Tests через COM. На тестовых базах и копиях
#   разрешено без вопроса (решение 27 от 08.12.2026); на рабочих и клиентских базах - только по словам пользователя. Без ключа шаг пропускается.
[Console]::OutputEncoding = New-Object Text.UTF8Encoding $false
$V8 = 'C:\Program Files (x86)\1cv8\8.5.4.1306\bin\1cv8.exe'
$Conn = @('DESIGNER', '/F', "`"$Ib`"", '/N"Andrey_D_Beta"', '/DisableStartupDialogs')
$L = Join-Path (Split-Path $Ib) 'load-logs'; New-Item -ItemType Directory -Force $L | Out-Null
function Step([string]$Name, [string[]]$A) {
    $f = "$L\$Name.log"; $t0 = Get-Date
    $p = Start-Process $V8 -ArgumentList ($Conn + @('/Out', "`"$f`"") + $A) -Wait -PassThru -WindowStyle Hidden
    $t = ((Get-Content $f -Encoding UTF8 -ErrorAction SilentlyContinue) -join ' | ')
    "$Name exit=$($p.ExitCode) $([int]((Get-Date) - $t0).TotalSeconds)s :: $($t.Substring(0, [Math]::Min(400, $t.Length)))"
}
foreach ($e in 'ИнструментыРазработчикаTormozit', 'ТардисТесты') { Step "del-$e" @('/DeleteCfg', '-Extension', $e) }
Step 'load-main' @('/LoadConfigFromFiles', "`"$W\src\configuration`"")
Step 'upd-main' @('/UpdateDBCfg')
foreach ($e in 'Buh42_CRM_Agent', 'Buh42_CRM_Bank', 'ApiMCP', 'YAXUNIT', 'Buh42_CRM_Tests') {
    Step "load-$e" @('/LoadConfigFromFiles', "`"$W\src\extensions\$e`"", '-Extension', $e)
    Step "upd-$e" @('/UpdateDBCfg', '-Extension', $e)
}
if (-not $SnyatBezopasnyRezhim) {
    'Безопасный режим расширений не снимался (нет ключа -SnyatBezopasnyRezhim). Если YaXUnit не читает параметры - на тестовой копии запустить с ключом.'
    'done'; return
}
# Ключ /ManageCfgExtensions в конфигураторе 8.5 не работает - снимаем через 32-битный COM-коннектор 8.5.
$com = @'
$ProgressPreference = 'SilentlyContinue'
$c =(New-Object -ComObject V85.COMConnector).Connect('File="__IB__";Usr="Andrey_D_Beta";')
function P($o, $n) { [System.__ComObject].InvokeMember($n, [Reflection.BindingFlags]::GetProperty, $null, $o, $null) }
foreach ($x in @([System.__ComObject].InvokeMember('Get', [Reflection.BindingFlags]::InvokeMethod, $null, (P $c 'ConfigurationExtensions'), $null))) {
    if (@('YAXUNIT', 'Buh42_CRM_Tests') -notcontains (P $x 'Name')) { continue }
    [void][System.__ComObject].InvokeMember('SafeMode', [Reflection.BindingFlags]::SetProperty, $null, $x, @($false))
    [void][System.__ComObject].InvokeMember('Write', [Reflection.BindingFlags]::InvokeMethod, $null, $x, $null)
    "safe-mode $(P $x 'Name') = $(P $x 'SafeMode')"
}
'@
& "$env:WINDIR\SysWOW64\WindowsPowerShell\v1.0\powershell.exe" -NoProfile -EncodedCommand ([Convert]::ToBase64String([Text.Encoding]::Unicode.GetBytes($com.Replace('__IB__', $Ib))))
'done'
