# Откат локального стенда MCP: снять публикации и HTTPS, удалить сертификат, вернуть права, отключить IIS.
# Запускать от имени администратора. Копии баз (C:\Бух42\mcp-local\bp|ut|unf|zup) не удаляются - их можно удалить
# вручную; оригиналы баз не затрагивались.
$ErrorActionPreference = 'Continue'
$root = 'C:\Бух42\mcp-local'
$bin = 'C:\Program Files (x86)\1cv8\8.5.4.1306\bin'
$certName = 'Buh42 local MCP 127.0.0.1'
foreach ($b in 'bp', 'ut', 'unf', 'zup') {
  & "$bin\webinst.exe" -delete -iis -wsdir "$b-int" -dir "C:\inetpub\wwwroot\$b-int" | Out-Null
  Remove-Item "C:\inetpub\wwwroot\$b-int" -Recurse -Force -ErrorAction SilentlyContinue
}
& netsh http delete sslcert ipport=127.0.0.1:8443 2>$null | Out-Null
& netsh http delete sslcert ipport=127.0.0.1:443 2>$null | Out-Null
foreach ($store in 'Cert:\LocalMachine\My', 'Cert:\LocalMachine\Root') {
  Get-ChildItem $store | Where-Object { $_.FriendlyName -eq $certName -or $_.Subject -eq 'CN=127.0.0.1' } |
    ForEach-Object { Remove-Item $_.PSPath -Force }
}
& icacls $root /remove 'IIS_IUSRS' /T /Q | Out-Null
& icacls $root /remove 'IUSR' /T /Q | Out-Null
Disable-WindowsOptionalFeature -Online -NoRestart -FeatureName IIS-WebServerRole | Out-Null
'Публикации, HTTPS и сертификат удалены, IIS отключен. Возможно, Windows попросит перезагрузку - сделайте ее, когда удобно.'
