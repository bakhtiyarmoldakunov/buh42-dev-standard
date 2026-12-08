param([ValidateSet('on','off','show')][string]$Mode = 'show')
# Включает/выключает «Активно» у расширения ИнструментыРазработчикаTormozit в локальной файловой базе через COM (32-бит).
$name = 'ИнструментыРазработчикаTormozit'
function P($o, $n) { ,[System.__ComObject].InvokeMember($n, [Reflection.BindingFlags]::GetProperty, $null, $o, $null) }
function S($o, $n, $v) { [void][System.__ComObject].InvokeMember($n, [Reflection.BindingFlags]::SetProperty, $null, $o, @($v)) }
function M($o, $n, $a = @()) { ,[System.__ComObject].InvokeMember($n, [Reflection.BindingFlags]::InvokeMethod, $null, $o, $a) }
$c = New-Object -ComObject 'V85.COMConnector'
$db = $c.Connect('File="' + $(if ($env:BUH42_CRM_IB) { $env:BUH42_CRM_IB } else { 'C:\Users\user\Documents\tardis' }) + '";Usr="' + $(if ($env:BUH42_CRM_USER) { $env:BUH42_CRM_USER } else { 'Andrey_D_Beta' }) + '";')
$list = M (P $db 'ConfigurationExtensions') 'Get'
$n = M $list 'Count'
for ($i = 0; $i -lt $n; $i++) {
    $e = M $list 'Get' @($i)
    if ((P $e 'Name') -eq $name -and $Mode -ne 'show') { S $e 'Active' ($Mode -eq 'on'); M $e 'Write' | Out-Null }
}
$list = M (P $db 'ConfigurationExtensions') 'Get'
for ($i = 0; $i -lt (M $list 'Count'); $i++) { $e = M $list 'Get' @($i); '{0}: Active={1}' -f (P $e 'Name'), (P $e 'Active') }
