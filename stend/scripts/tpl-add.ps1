param([string]$CrmUser = '')
# Копия CRM стенда: шаблоны, которых нет в локальных данных (на проде есть). Код алгоритма пустой - через MCP он не используется.
function P($o, $n) { ,[System.__ComObject].InvokeMember($n, [Reflection.BindingFlags]::GetProperty, $null, $o, $null) }
function M($o, $n, $a = @()) { ,[System.__ComObject].InvokeMember($n, [Reflection.BindingFlags]::InvokeMethod, $null, $o, $a) }
function S($o, $n, $v) { [void][System.__ComObject].InvokeMember($n, [Reflection.BindingFlags]::SetProperty, $null, $o, @($v)) }
$c = New-Object -ComObject 'V85.COMConnector'
$t = $c.Connect('File="C:\Бух42\mcp-local\crm";Usr="' + $CrmUser + '";')
$tpl = P (P $t 'Справочники') 'Шаблоны'
$tax = M $tpl 'НайтиПоНаименованию' @('ДанныеНалоговойНагрузки', $true)
foreach ($name in 'ПолучитьОрганизацииБазДляРегистра', 'ДанныеНалоговойНагрузкиПоДням') {
  if (-not (M (M $tpl 'НайтиПоНаименованию' @($name, $true)) 'Пустая')) { "${name}: уже есть"; continue }
  $o = M $tpl 'СоздатьЭлемент'; S $o 'Наименование' $name
  if ($name -eq 'ДанныеНалоговойНагрузкиПоДням') {
    S $o 'ВидОперации' (P (P (P $t 'Перечисления') 'ВидыСервисныхОпераций') 'ДанныеНалоговойНагрузкиПоДням'); S $o 'Агент' (P $tax 'Агент')
  }
  S (P $o 'ОбменДанными') 'Загрузка' $true; [void](M $o 'Записать'); "${name}: создан"
}
