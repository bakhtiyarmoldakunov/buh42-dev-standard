param([string]$Out)
. (Join-Path $PSScriptRoot 'mcp-path.ps1')   # $McpPath - путь службы MCP в публикации (№137)
# tools/list на локальных публикациях MCP под пользователями демо-баз (пустой пароль). Учетные данные не печатаются.
$bases = @{ 'ut' = 'Администратор'; 'unf' = 'Администратор'; 'zup' = 'Савинская З.Ю. (Системный программист)' }
$body = [Text.Encoding]::UTF8.GetBytes('{"jsonrpc":"2.0","id":1,"method":"tools/list","params":{}}')
foreach ($b in 'ut', 'unf', 'zup') {
  $auth = [Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes($bases[$b] + ':'))
  try {
    $r = Invoke-WebRequest "http://127.0.0.1:8042/$b-int/$McpPath/rpc" -Method Post -Body $body -ContentType 'application/json; charset=utf-8' `
      -Headers @{ Authorization = "Basic $auth" } -UseBasicParsing -TimeoutSec 300
    $text = [Text.Encoding]::UTF8.GetString($r.RawContentStream.ToArray())
    [IO.File]::WriteAllText("$Out\tools-$b.json", $text, (New-Object Text.UTF8Encoding $false))
    "$b HTTP $($r.StatusCode), bytes $($text.Length)"
  } catch { $resp = $_.Exception.Response; "$b error: " + $(if ($resp) { [int]$resp.StatusCode } else { '' }) + ' ' + $_.Exception.Message }
}
