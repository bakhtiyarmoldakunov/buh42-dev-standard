# get_objects_by_filters Справочник.Организации на локальных публикациях - только число записей и наличие ИНН.
. (Join-Path $PSScriptRoot 'mcp-path.ps1')   # $McpPath - путь службы MCP в публикации (№137)
$bases = @{ 'ut' = 'Администратор'; 'unf' = 'Администратор'; 'zup' = 'Савинская З.Ю. (Системный программист)' }
$req = '{"jsonrpc":"2.0","id":2,"method":"tools/call","params":{"name":"get_objects_by_filters","arguments":{"metadata":"Справочник.Организации","filters":[],"select":["Ссылка","ИНН"],"limit":50}}}'
$body = [Text.Encoding]::UTF8.GetBytes($req)
foreach ($b in 'ut', 'unf', 'zup') {
  $auth = [Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes($bases[$b] + ':'))
  try {
    $r = Invoke-WebRequest "http://127.0.0.1:8042/$b-int/$McpPath/rpc" -Method Post -Body $body -ContentType 'application/json; charset=utf-8' `
      -Headers @{ Authorization = "Basic $auth" } -UseBasicParsing -TimeoutSec 300
    $text = [Text.Encoding]::UTF8.GetString($r.RawContentStream.ToArray())
    $j = $text | ConvertFrom-Json
    $res = $j.result
    $err = $res.isError
    $items = $res.structuredContent.items
    if (-not $items -and $res.content) { try { $items = ($res.content[0].text | ConvertFrom-Json).items } catch {} }
    "$b HTTP $($r.StatusCode) isError=$err организаций: $(@($items).Count), с ИНН: $(@($items | Where-Object { $_.ИНН }).Count)"
    if ($err) { '  ' + ($res.content[0].text -replace '\s+', ' ').Substring(0, [Math]::Min(300, $res.content[0].text.Length)) }
  } catch { $resp = $_.Exception.Response; "$b error: " + $(if ($resp) { [int]$resp.StatusCode } else { '' }) + ' ' + $_.Exception.Message }
}
