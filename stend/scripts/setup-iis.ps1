# Локальный стенд Clouds42 MCP: IIS + публикация КОПИЙ баз (БП, УТ, УНФ, ЗУП, КА) с расширением Clouds42StandardConfigsMCP.
# Запускать от имени администратора. Только localhost: HTTP 127.0.0.1:8042, HTTPS 127.0.0.1:8443 и 127.0.0.1:443
# (транспорт MCP в CRM ходит на порт 443 сервера из размещения базы).
# Правила брандмауэра не добавляются. Повторный запуск безопасен. Откат - rollback-iis.ps1 в этой же папке.
. (Join-Path $PSScriptRoot 'mcp-path.ps1')   # $McpPath - путь службы MCP в публикации (№137)
$ErrorActionPreference = 'Stop'
$root = 'C:\Бух42\mcp-local'
$bin = 'C:\Program Files (x86)\1cv8\8.5.4.1306\bin'
$appcmd = "$env:windir\System32\inetsrv\appcmd.exe"
$port = 8042
$sslPort = 8443
$certName = 'Buh42 local MCP 127.0.0.1'
$bases = 'bp', 'ut', 'unf', 'zup', 'ka'

# 1. IIS с ISAPI (без перезагрузки; уже включенные компоненты пропускаются).
Enable-WindowsOptionalFeature -Online -All -NoRestart -FeatureName IIS-WebServerRole, IIS-WebServer, IIS-CommonHttpFeatures,
  IIS-DefaultDocument, IIS-StaticContent, IIS-HttpErrors, IIS-RequestFiltering, IIS-ISAPIExtensions, IIS-ISAPIFilter,
  IIS-ManagementConsole | Out-Null
'1. IIS включен'

# 2. Сайт только на 127.0.0.1 (HTTP 8042 + HTTPS 8443), пул в 32-битном режиме (платформа 1С 32-битная).
# Привязки добавляются к имеющимся, а не заменяют их: на компьютере могут быть свои публикации (например, на *:80).
$have = (& $appcmd list site "Default Web Site" /text:bindings) -join ','
foreach ($bind in @(@('http', "127.0.0.1:${port}:"), @('https', "127.0.0.1:${sslPort}:"), @('https', '127.0.0.1:443:'))) {
  if ($have -notlike "*$($bind[0])/$($bind[1])*") {
    & $appcmd set site /site.name:"Default Web Site" "/+bindings.[protocol='$($bind[0])',bindingInformation='$($bind[1])']" | Out-Null
  }
}
& $appcmd set apppool /apppool.name:DefaultAppPool /enable32BitAppOnWin64:true | Out-Null
'2. Сайт на 127.0.0.1:8042 (HTTP), 127.0.0.1:8443 и 127.0.0.1:443 (HTTPS), пул 32-битный'

# 3. Самоподписанный сертификат на 127.0.0.1 / localhost, доверенный на этом компьютере (для проверки TLS транспортом CRM).
$cert = Get-ChildItem Cert:\LocalMachine\My | Where-Object { $_.FriendlyName -eq $certName -and $_.NotAfter -gt (Get-Date) } |
  Select-Object -First 1
if (-not $cert) {
  $cert = New-SelfSignedCertificate -CertStoreLocation Cert:\LocalMachine\My -FriendlyName $certName -Subject 'CN=127.0.0.1' `
    -TextExtension @('2.5.29.17={text}IPAddress=127.0.0.1&DNS=localhost') -KeyExportPolicy NonExportable `
    -NotAfter (Get-Date).AddYears(3)
}
if (-not (Get-ChildItem Cert:\LocalMachine\Root | Where-Object { $_.Thumbprint -eq $cert.Thumbprint })) {
  $tmp = Join-Path $env:TEMP 'buh42-local-mcp.cer'
  Export-Certificate -Cert $cert -FilePath $tmp | Out-Null
  Import-Certificate -FilePath $tmp -CertStoreLocation Cert:\LocalMachine\Root | Out-Null
  Remove-Item $tmp -Force
}
foreach ($p in $sslPort, 443) {
  & netsh http delete sslcert ipport=127.0.0.1:$p 2>$null | Out-Null
  & netsh http add sslcert ipport=127.0.0.1:$p certhash=$($cert.Thumbprint) appid='{4dc3e181-e14b-4a21-b022-59fc669b0914}' | Out-Null
}
"3. Сертификат $certName доверен, привязан к 127.0.0.1:$sslPort и 127.0.0.1:443"

# 4. Права пула на файлы баз (файловые базы пишут журнал и блокировки).
& icacls $root /grant 'IIS_IUSRS:(OI)(CI)M' /T /Q | Out-Null
& icacls $root /grant 'IUSR:(OI)(CI)M' /T /Q | Out-Null
'4. Права на C:\Бух42\mcp-local выданы'

# 5. Публикация: <база>-int, как в облаке (/<база>-int/hs/mcp42/rpc, путь - mcp-path.ps1). HTTP-сервисы расширений включены.
foreach ($b in $bases) {
  if (-not (Test-Path "$root\$b\1Cv8.1CD")) { "5. Пропущено: нет копии базы $b"; continue }
  $dir = "C:\inetpub\wwwroot\$b-int"
  New-Item -ItemType Directory -Force $dir | Out-Null
  & "$bin\webinst.exe" -publish -iis -wsdir "$b-int" -dir $dir -connstr "File=""$root\$b"";" | Out-Null
  $vrd = Join-Path $dir 'default.vrd'
  [xml]$x = Get-Content $vrd -Encoding UTF8
  $ns = $x.DocumentElement.NamespaceURI
  $hs = $x.DocumentElement.SelectSingleNode("*[local-name()='httpServices']")
  if (-not $hs) { $hs = $x.CreateElement('httpServices', $ns); [void]$x.DocumentElement.AppendChild($hs) }
  $hs.SetAttribute('publishByDefault', 'true'); $hs.SetAttribute('publishExtensionsByDefault', 'true')
  $x.Save($vrd)
  "5. Опубликовано: $b-int"
}
iisreset /restart | Out-Null

# 6. Проверка /health по HTTP и HTTPS (без учетных данных - ожидается 200 или 401).
foreach ($b in $bases) {
  foreach ($u in "http://127.0.0.1:$port", "https://127.0.0.1:$sslPort", "https://127.0.0.1") {
    try { $r = Invoke-WebRequest "$u/$b-int/$McpPath/health" -UseBasicParsing -TimeoutSec 180; "6. $u $b health: $($r.StatusCode)" }
    catch { $resp = $_.Exception.Response; "6. $u $b health: " + $(if ($resp) { [int]$resp.StatusCode } else { $_.Exception.Message }) }
  }
}
"Готово. Адреса: http://127.0.0.1:8042/<bp|ut|unf|zup|ka>-int/$McpPath/rpc и https://127.0.0.1:8443/..."
