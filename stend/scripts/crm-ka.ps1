param([string]$CrmUser = '')
# Копия CRM стенда: конфигурация с кодом ядра ka и база «Локальный стенд MCP ka» (как у bp/ut/unf/zup). Запись без обработчиков.
function P($o, $n) { ,[System.__ComObject].InvokeMember($n, [Reflection.BindingFlags]::GetProperty, $null, $o, $null) }
function M($o, $n, $a = @()) { ,[System.__ComObject].InvokeMember($n, [Reflection.BindingFlags]::InvokeMethod, $null, $o, $a) }
function S($o, $n, $v) { [void][System.__ComObject].InvokeMember($n, [Reflection.BindingFlags]::SetProperty, $null, $o, @($v)) }
$c = New-Object -ComObject 'V85.COMConnector'
$t = $c.Connect('File="C:\Бух42\mcp-local\crm";Usr="' + $CrmUser + '";')
$cat = P $t 'Справочники'
function Save($o) { S (P $o 'ОбменДанными') 'Загрузка' $true; [void](M $o 'Записать') }
function GetOrNew($mgrName, $name) { $mgr = P $cat $mgrName; $ref = M $mgr 'НайтиПоНаименованию' @($name, $true); if (M $ref 'Пустая') { $o = M $mgr 'СоздатьЭлемент'; S $o 'Наименование' $name; ,$o } else { ,(M $ref 'ПолучитьОбъект') } }
$place = M (P $cat 'РазмещенияБаз') 'НайтиПоНаименованию' @('Локальный стенд MCP (127.0.0.1)', $true)
"размещение: веб-сервер = " + (P $place 'ВебСервер')
$conf = GetOrNew 'Конфигурации' 'Локальный стенд MCP ka'; S $conf 'КодЯдра' 'ka'; Save $conf
$b = GetOrNew 'Базы' 'Локальный стенд MCP ka'
S $b 'ИмяБазы' 'ka'; S $b 'ОбластьДанных' '1'; S $b 'Конфигурация' (P $conf 'Ссылка'); S $b 'Размещение' $place
S $b 'Статус' (P (P (P $t 'Перечисления') 'СтатусБазы') 'Основная'); S $b 'Комментарий' 'Локальный стенд MCP: копия C:\Бух42\mcp-local\ka, IIS 127.0.0.1'
Save $b; 'база «Локальный стенд MCP ka» записана'