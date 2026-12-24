param(
  [Parameter(Mandatory = $true)][string]$ToolsJson,     # снимки tools/list через запятую (tools.ps1): ответ JSON-RPC или {tools: [...]}
  [Parameter(Mandatory = $true)][string]$Worktree        # рабочая копия Бух42.CRM
)
# Сверка списка инструментов записи в коде CRM (bca_MCPТранспорт.ИнструментыЗаписиMCP - охрана пути чтения, 00059-0) с тем,
# что сам MCP помечает не только чтением (annotations.readOnlyHint не true), кроме batch_process (его шаги проверяет
# ПроверитьИнструментЧтения). Запускать после update-mcp.ps1 на каждой новой версии MCP: расхождение - код 1.
# Схема tools/list без данных баз; учетные данные не читаются.
$ErrorActionPreference = 'Stop'
$files = @($ToolsJson -split ',' | ForEach-Object { $_.Trim() } | Where-Object { $_ })
$module = Join-Path $Worktree 'src\extensions\Buh42_CRM_Agent\CommonModules\bca_MCPТранспорт\Ext\Module.bsl'
$text = [IO.File]::ReadAllText($module, [Text.Encoding]::UTF8)
$m = [regex]::Match($text, '(?s)Функция ИнструментыЗаписиMCP\(\)\s*Возврат СтрРазделить\((.*?)\);\s*КонецФункции')
# Функции ещё нет в рабочей копии (её вводит ветка «Счета и акты», 00059-0) - сверять нечего, это не ошибка (№141).
if ($text -notmatch 'Функция\s+ИнструментыЗаписиMCP\s*\(') { 'функции ИнструментыЗаписиMCP в bca_MCPТранспорт нет (в этой копии нет списка инструментов записи) - сверять нечего'; exit 0 }
if (-not $m.Success) { 'функция ИнструментыЗаписиMCP есть, но её вид не разобран (ожидается Возврат СтрРазделить(...)) - поправить скрипт'; exit 2 }
$joined = (([regex]::Matches($m.Groups[1].Value, '"([^"]*)"') | ForEach-Object { $_.Groups[1].Value }) | Select-Object -SkipLast 1) -join ''
$code = @($joined -split ',' | Where-Object { $_ -ne '' } | Sort-Object -Unique)
$mcp = @()
foreach ($f in $files) {
  $j = [IO.File]::ReadAllText($f, [Text.Encoding]::UTF8) | ConvertFrom-Json
  $tools = if ($j.result.tools) { $j.result.tools } else { $j.tools }
  if (-not $tools) { "в $f нет списка инструментов"; exit 2 }
  $mcp += $tools | Where-Object { $_.annotations.readOnlyHint -ne $true -and $_.name -ne 'batch_process' } | ForEach-Object { $_.name }
}
$mcp = @($mcp | Sort-Object -Unique)
$missing = @($mcp | Where-Object { $code -notcontains $_ })
$extra = @($code | Where-Object { $mcp -notcontains $_ })
"в коде: $($code.Count), у MCP не только чтение: $($mcp.Count) (снимков $($files.Count))"
if ($missing) { 'нет в коде (путь чтения их пропустит): ' + ($missing -join ', ') }
# Лишнее в коде - не отказ: снимок может быть не всех конфигураций (create_customer_order есть только в УТ).
if ($extra) { 'в коде, но в этих снимках не помечены записью (нет конфигурации в снимках или инструмент убран - проверить): ' + ($extra -join ', ') }
if ($missing) { 'НЕ СОВПАЛО'; exit 1 }
'совпало'
