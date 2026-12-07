param([int]$Minutes = 10, [string]$CrmUser = '')
# Последние события журнала регистрации локальной CRM (уровень, событие, первые 250 символов комментария).
function P($o, $n) { ,[System.__ComObject].InvokeMember($n, [Reflection.BindingFlags]::GetProperty, $null, $o, $null) }
function M($o, $n, $a = @()) { ,[System.__ComObject].InvokeMember($n, [Reflection.BindingFlags]::InvokeMethod, $null, $o, $a) }
$c = New-Object -ComObject 'V85.COMConnector'
$t = $c.Connect('File="C:\Бух42\mcp-local\crm";Usr="' + $CrmUser + '";')
$tz = $t.NewObject('ValueTable'); $f = $t.NewObject('Structure')
[void](M $f 'Вставить' @('ДатаНачала', (Get-Date).AddMinutes(-$Minutes)))
[void](M $t 'ВыгрузитьЖурналРегистрации' @($tz, $f))
$n = M $tz 'Количество'; "событий: $n"
for ($i = [Math]::Max(0, $n - 40); $i -lt $n; $i++) { $r = M $tz 'Получить' @($i)
  $cm = ([string](P $r 'Комментарий')) -replace '\s+', ' '
  "[$(P $r 'Уровень')] $(P $r 'Событие') | " + $cm.Substring(0, [Math]::Min(250, $cm.Length)) }
