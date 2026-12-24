param([string]$Out = 'C:\Бух42\mcp-local\reports')
. (Join-Path $PSScriptRoot 'mcp-path.ps1')   # $McpPath - путь службы MCP в публикации (№137)
# Проверка ответа MCP на локальных публикациях стенда: tools/list, tools/call get_infobase_info (о верном пути судить по ним),
# health - с той же авторизацией (без неё MCP всегда отвечает 401, №141).
# Демо-пользователи копий баз с пустым паролем; учетные данные не печатаются.
$users = [ordered]@{ bp = 'Администратор'; ut = 'Администратор'; unf = 'Администратор'; zup = 'Савинская З.Ю. (Системный программист)'; ka = 'Администратор' }
function Rpc($b, $json) {
  $auth = [Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes($users[$b] + ':'))
  $r = Invoke-WebRequest "http://127.0.0.1:8042/$b-int/$McpPath/rpc" -Method Post -Body ([Text.Encoding]::UTF8.GetBytes($json)) `
    -ContentType 'application/json; charset=utf-8' -Headers @{ Authorization = "Basic $auth" } -UseBasicParsing -TimeoutSec 300
  [Text.Encoding]::UTF8.GetString($r.RawContentStream.ToArray())
}
foreach ($b in $users.Keys) {
  $auth = [Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes($users[$b] + ':'))
  try { $h = Invoke-WebRequest "http://127.0.0.1:8042/$b-int/$McpPath/health" -Headers @{ Authorization = "Basic $auth" } -UseBasicParsing -TimeoutSec 300; $hs = "health $($h.StatusCode)" }
  catch { $hs = 'health ' + $(if ($_.Exception.Response) { [int]$_.Exception.Response.StatusCode } else { $_.Exception.Message }) }
  try {
    $tl = Rpc $b '{"jsonrpc":"2.0","id":1,"method":"tools/list","params":{}}'
    $n = ([regex]::Matches($tl, '"name"\s*:')).Count
    $ii = Rpc $b '{"jsonrpc":"2.0","id":2,"method":"tools/call","params":{"name":"get_infobase_info","arguments":{}}}'
    # Версия MCP - result.structuredContent.extension.version (проверено на 1.0.0.89 и 1.0.0.94).
    $ver = try { "$((ConvertFrom-Json $ii).result.structuredContent.extension.version)" } catch { '' }
    $tag = if ($ver) { $ver } else { 'bez-versii' }
    [IO.File]::WriteAllText("$Out\tools-$b-$tag.json", $tl, (New-Object Text.UTF8Encoding $false))
    [IO.File]::WriteAllText("$Out\infobase-$b-$tag.json", $ii, (New-Object Text.UTF8Encoding $false))
    if (-not $ver) { $ver = 'НЕТ (в ответе нет result.structuredContent.extension.version)' }
    $err = [regex]::Match($ii, '"isError"\s*:\s*true').Success
    "${b}: $hs; tools/list ok (имён ~$n); get_infobase_info " + $(if ($err) { 'isError' } else { 'ok' }) + "; версия в ответе: $ver; байт $($ii.Length)"
  } catch { "${b}: $hs; ОШИБКА " + $(if ($_.Exception.Response) { [int]$_.Exception.Response.StatusCode } else { '' }) + ' ' + $_.Exception.Message }
}
