param([string]$Cfe, [string]$Work)
# Разбор расширения во временной пустой файловой базе: загрузить .cfe и выгрузить его в файлы. Демо-базы не трогает.
$exe = "C:\Program Files (x86)\1cv8\8.5.4.1306\bin\1cv8.exe"
$ib = "$Work\ib"; $out = "$Work\src"
Remove-Item $ib, $out -Recurse -Force -ErrorAction SilentlyContinue
New-Item -ItemType Directory -Force $out | Out-Null
$p = Start-Process $exe -ArgumentList @('CREATEINFOBASE', "File=`"$ib`"", '/Out', "`"$Work\create.log`"") -PassThru -Wait -WindowStyle Hidden
"create exit $($p.ExitCode)"
$p = Start-Process $exe -ArgumentList @('DESIGNER', '/F', "`"$ib`"", '/DisableStartupDialogs', '/LoadCfg', "`"$Cfe`"", '-Extension', 'MCP', '/Out', "`"$Work\load.log`"") -PassThru -Wait -WindowStyle Hidden
"load exit $($p.ExitCode): " + ((Get-Content "$Work\load.log" -Encoding Default -ErrorAction SilentlyContinue) -join ' ')
$p = Start-Process $exe -ArgumentList @('DESIGNER', '/F', "`"$ib`"", '/DisableStartupDialogs', '/DumpConfigToFiles', "`"$out`"", '-Extension', 'MCP', '/Out', "`"$Work\dump.log`"") -PassThru -Wait -WindowStyle Hidden
"dump exit $($p.ExitCode): " + ((Get-Content "$Work\dump.log" -Encoding Default -ErrorAction SilentlyContinue) -join ' ')
(Get-ChildItem $out -Recurse -File | Measure-Object).Count
