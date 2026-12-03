param([string]$CrmUser = '')
function P($o, $n) { ,[System.__ComObject].InvokeMember($n, [Reflection.BindingFlags]::GetProperty, $null, $o, $null) }
function M($o, $n, $a = @()) { ,[System.__ComObject].InvokeMember($n, [Reflection.BindingFlags]::InvokeMethod, $null, $o, $a) }
$c = New-Object -ComObject 'V85.COMConnector'
$t = $c.Connect('File="C:\Бух42\mcp-local\crm";Usr="' + $CrmUser + '";')
foreach ($k in 'HTTP_Sauri','HTTP_Core','HTTP_MS','HTTP_Corp') { try { "$k = " + (M (P (P $t 'Константы') $k) 'Получить') } catch { "$k : нет" } }