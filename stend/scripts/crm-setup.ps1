param([string]$CrmUser = '')
# Локальная CRM (C:\Users\user\Documents\tardis): размещение 127.0.0.1, конфигурации с кодами ядра и базы стенда
# bp/ut/unf/zup. Только локальная база; повторный запуск находит созданное по наименованию.
function P($o, $n) { ,[System.__ComObject].InvokeMember($n, [Reflection.BindingFlags]::GetProperty, $null, $o, $null) }
function M($o, $n, $a = @()) { ,[System.__ComObject].InvokeMember($n, [Reflection.BindingFlags]::InvokeMethod, $null, $o, $a) }
function S($o, $n, $v) { [void][System.__ComObject].InvokeMember($n, [Reflection.BindingFlags]::SetProperty, $null, $o, @($v)) }
$c = New-Object -ComObject 'V85.COMConnector'
$t = $c.Connect('File="' + $(if ($env:BUH42_CRM_IB) { $env:BUH42_CRM_IB } else { 'C:\Users\user\Documents\tardis' }) + '";Usr="' + $CrmUser + '";')
$cat = P $t 'Справочники'

function Get-OrCreate($mgrName, $name, $setter) {
  $mgr = P $cat $mgrName
  $ref = M $mgr 'НайтиПоНаименованию' @($name, $true)
  $empty = M $ref 'Пустая'
  $obj = if ($empty) { M $mgr 'СоздатьЭлемент' } else { M $ref 'ПолучитьОбъект' }
  S $obj 'Наименование' $name
  & $setter $obj
  M $obj 'Записать' | Out-Null
  "$mgrName '$name': " + $(if ($empty) { 'создан' } else { 'обновлен' })
  return (P $obj 'Ссылка')
}

$place = $null
$out = Get-OrCreate 'РазмещенияБаз' 'Локальный стенд MCP (127.0.0.1)' { param($o) S $o 'ВебСервер' '127.0.0.1'; S $o 'VPS' $false; S $o 'ВнешняяБаза' $false }
$out[0]; $place = $out[-1]
foreach ($code in 'bp', 'ut', 'unf', 'zup') {
  $r = Get-OrCreate 'Конфигурации' "Локальный стенд MCP $code" { param($o) S $o 'КодЯдра' $code }
  $r[0]; $conf = $r[-1]
  $b = Get-OrCreate 'Базы' "Локальный стенд MCP $code" { param($o) S $o 'ИмяБазы' $code; S $o 'ОбластьДанных' '1'; S $o 'Конфигурация' $conf; S $o 'Размещение' $place; S $o 'Комментарий' 'Локальный стенд MCP: копия C:\Бух42\mcp-local, IIS 127.0.0.1' }
  $b[0]
}
