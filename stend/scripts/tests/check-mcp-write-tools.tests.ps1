# Проверка check-mcp-write-tools.ps1 без MCP: подставные снимки tools/list и модуль транспорта во временной папке.
$ErrorActionPreference = 'Stop'
$t = Join-Path $env:TEMP 'check-mcp-write-tools-test'
if (Test-Path $t) { [IO.Directory]::Delete($t, $true) }
$mod = "$t\wt\src\extensions\Buh42_CRM_Agent\CommonModules\bca_MCPТранспорт\Ext"
New-Item -ItemType Directory -Force $mod | Out-Null
$script = Join-Path $PSScriptRoot '..\check-mcp-write-tools.ps1'
$bsl = "Функция ИнструментыЗаписиMCP()`r`n`tВозврат СтрРазделить(`"create_1c_object,update_1c_object,`"`r`n`t`t+ `"upload_attached_file`", `",`");`r`nКонецФункции`r`n"
[IO.File]::WriteAllText("$mod\Module.bsl", $bsl, (New-Object Text.UTF8Encoding $true))
function Snap([string]$name, [object[]]$tools) { $f = "$t\$name.json"; [IO.File]::WriteAllText($f, (@{ jsonrpc = '2.0'; id = 1; result = @{ tools = $tools } } | ConvertTo-Json -Depth 6), (New-Object Text.UTF8Encoding $false)); $f }
function Tool([string]$n, $ro) { if ($null -eq $ro) { @{ name = $n } } else { @{ name = $n; annotations = @{ readOnlyHint = $ro } } } }
function Run([string]$files) { $ErrorActionPreference = 'Continue'; $out = & powershell -NoProfile -ExecutionPolicy Bypass -File $script -ToolsJson $files -Worktree "$t\wt" 2>&1; [pscustomobject]@{ Code = $LASTEXITCODE; Out = ($out -join "`n") } }
$ok = $true
function Check([string]$name, [bool]$cond) { "$(if ($cond) { 'ok  ' } else { 'FAIL' }) $name"; if (-not $cond) { $script:ok = $false } }

$base = @((Tool 'create_1c_object' $false), (Tool 'update_1c_object' $false), (Tool 'get_infobase_info' $true), (Tool 'batch_process' $false))
$a = Snap 'a' $base; $b = Snap 'b' @((Tool 'upload_attached_file' $null))
$r = Run "$a,$b"; Check 'совпадение по двум снимкам - код 0' ($r.Code -eq 0 -and $r.Out -match 'совпало')
$c = Snap 'c' ($base + (Tool 'create_new_thing' $false))
$r = Run "$c,$b"; Check 'новый инструмент записи - код 1 и его имя' ($r.Code -eq 1 -and $r.Out -match 'create_new_thing' -and $r.Out -match 'НЕ СОВПАЛО')
$d = Snap 'd' ($base + (Tool 'find_thing' $null))
$r = Run "$d,$b"; Check 'без annotations - запись, код 1' ($r.Code -eq 1 -and $r.Out -match 'find_thing')
$r = Run "$a"; Check 'лишнее в коде - предупреждение, код 0' ($r.Code -eq 0 -and $r.Out -match 'upload_attached_file')
[IO.File]::WriteAllText("$mod\Module.bsl", "Функция Другое()`r`nКонецФункции`r`n", (New-Object Text.UTF8Encoding $true))
$r = Run "$a"; Check 'нет функции в модуле - код 2' ($r.Code -eq 2)
if ($ok) { 'все проверки пройдены' } else { 'есть FAIL'; exit 1 }