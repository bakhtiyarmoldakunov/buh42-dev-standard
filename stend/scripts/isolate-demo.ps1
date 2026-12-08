param([Parameter(Mandatory)][string]$Base, [string]$User = 'Администратор')
# Изоляция копии типовой базы стенда (нужна для bp: в ней настоящие данные клиента): выключает все регламентные
# задания и ставит блокировку работы с внешними ресурсами БСП. Только локальная копия C:\Бух42\mcp-local\<Base>.
# Запускать 32-битным PowerShell; COM должен быть той же версии платформы, что держит базу (см. rabochiy-pk-42bish.md).
function P($o, $n) { ,[System.__ComObject].InvokeMember($n, [Reflection.BindingFlags]::GetProperty, $null, $o, $null) }
function M($o, $n, $a = @()) { ,[System.__ComObject].InvokeMember($n, [Reflection.BindingFlags]::InvokeMethod, $null, $o, $a) }
function S($o, $n, $v) { [void][System.__ComObject].InvokeMember($n, [Reflection.BindingFlags]::SetProperty, $null, $o, @($v)) }
$c = New-Object -ComObject 'V85.COMConnector'
$d = $c.Connect("File=""C:\Бух42\mcp-local\$Base"";Usr=""$User"";")
$jobs = M (P $d 'РегламентныеЗадания') 'ПолучитьРегламентныеЗадания'
$n = M $jobs 'Количество'; $off = 0
for ($i = 0; $i -lt $n; $i++) {
  $j = M $jobs 'Получить' @($i)
  if (P $j 'Использование') { S $j 'Использование' $false; [void](M $j 'Записать'); $off++ }
}
"${Base}: регламентных заданий $n, выключено сейчас $off"
try { [void](M (P $d 'БлокировкаРаботыСВнешнимиРесурсами') 'ЗапретитьРаботуСВнешнимиРесурсами'); "${Base}: блокировка внешних ресурсов БСП установлена" }
catch { "${Base}: блокировку БСП поставить не удалось (" + (($_.Exception.InnerException, $_.Exception | ? { $_ } | Select -First 1).Message -replace '\s+', ' ') + '); регламентные задания выключены' }
$left = 0; $jobs = M (P $d 'РегламентныеЗадания') 'ПолучитьРегламентныеЗадания'
for ($i = 0; $i -lt (M $jobs 'Количество'); $i++) { if (P (M $jobs 'Получить' @($i)) 'Использование') { $left++ } }
"${Base}: включённых заданий осталось $left"; $d = $null; [GC]::Collect(); if ($left) { exit 1 }
