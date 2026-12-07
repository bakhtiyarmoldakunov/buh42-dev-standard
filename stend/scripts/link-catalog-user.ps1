param([string]$McpLogin = '')
# Копии баз стенда: элемент справочника Пользователи для пользователя ИБ служебный пользователь MCP (БСП требует связи для отчетов).
function P($o, $n) { ,[System.__ComObject].InvokeMember($n, [Reflection.BindingFlags]::GetProperty, $null, $o, $null) }
function M($o, $n, $a = @()) { ,[System.__ComObject].InvokeMember($n, [Reflection.BindingFlags]::InvokeMethod, $null, $o, $a) }
function S($o, $n, $v) { [void][System.__ComObject].InvokeMember($n, [Reflection.BindingFlags]::SetProperty, $null, $o, @($v)) }
$users = @{ bp = 'Администратор'; ut = 'Администратор'; unf = 'Администратор'; zup = 'Савинская З.Ю. (Системный программист)' }
$c = New-Object -ComObject 'V85.COMConnector'
foreach ($b in 'bp', 'ut', 'unf', 'zup') {
  try {
    $d = $c.Connect("File=""C:\Бух42\mcp-local\$b"";Usr=""$($users[$b])"";")
    $ibu = M (P $d 'ПользователиИнформационнойБазы') 'НайтиПоИмени' @('' + $McpLogin + '')
    $id = P $ibu 'УникальныйИдентификатор'
    $q = $d.NewObject('Query')
    S $q 'Текст' 'ВЫБРАТЬ П.Ссылка КАК Ссылка ИЗ Справочник.Пользователи КАК П ГДЕ П.ИдентификаторПользователяИБ = &И'
    [void](M $q 'УстановитьПараметр' @('И', $id)); $sel = M (M $q 'Выполнить') 'Выбрать'
    if (M $sel 'Следующий') { "${b}: связь уже есть"; continue }
    $mgr = P (P $d 'Справочники') 'Пользователи'
    $o = M $mgr 'СоздатьЭлемент'; S $o 'Наименование' '' + $McpLogin + ''; S $o 'ИдентификаторПользователяИБ' $id
    try { S $o 'Служебный' $true } catch {}
    S (P $o 'ОбменДанными') 'Загрузка' $true; [void](M $o 'Записать')
    "${b}: элемент справочника Пользователи создан и связан"
  } catch { "${b}: ошибка " + (($_.Exception.InnerException, $_.Exception | Where-Object { $_ } | Select-Object -First 1).Message -replace '\s+', ' ') }
  $d = $null; [GC]::Collect()
}
