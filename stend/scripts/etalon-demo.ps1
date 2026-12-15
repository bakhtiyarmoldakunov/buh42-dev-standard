param([Parameter(Mandatory)][string]$Dir)
# Эталон стенда: правка демо-данных, чтобы организации баз совпадали по ИНН и КПП, как у реальных клиентов с несколькими
# базами. В демо-базах 1С (УТ, КА, ЗУП) так:
#  - «Торговый дом "Комплексный"» и его «Филиал "Торговый дом" (Тамбов)» в УТ и КА с одним ИНН и одним КПП 774501001:
#    CRM не может выбрать одну организацию по ИНН и КПП («несколько организаций»). Филиалу ставится свой КПП 682901001
#    (Тамбов), как у настоящего обособленного подразделения.
#  - ЗУП: «Крон-Ц» - своя организация с ИНН, которого нет в других базах, поэтому ЗУП ни с чем не связывается. Ей ставится
#    ИНН Торгового дома 9999115007 и КПП 774501001 в регистрации в налоговом органе: зарплата Торгового дома ведётся в ЗУП.
# Только демо-базы стенда (C:\buh42-stends\..., не БП); Apache стенда остановлен (базу держит веб-сервер другой версии).
# Запускать 32-битным PowerShell (COM V85.COMConnector). Повторный запуск ничего не меняет.
$ErrorActionPreference = 'Stop'
if ($Dir.TrimEnd('\\') -notmatch '^[A-Za-z]:\\buh42-stends\\s\d+$') { throw "отказ: $Dir - не стенд (C:\buh42-stends\s<N>; эталон и шаблоны меняются только через task-stand.ps1)" }
function P($o, $n) { ,[System.__ComObject].InvokeMember($n, [Reflection.BindingFlags]::GetProperty, $null, $o, $null) }
function M($o, $n, $a = @()) { ,[System.__ComObject].InvokeMember($n, [Reflection.BindingFlags]::InvokeMethod, $null, $o, $a) }
function S($o, $n, $v) { $a = New-Object object[] 1; $a[0] = $v; [void][System.__ComObject].InvokeMember($n, [Reflection.BindingFlags]::SetProperty, $null, $o, $a) }
function Save($o) { S (P $o 'ОбменДанными') 'Загрузка' $true; [void](M $o 'Записать') }
$Users = @{ ut = 'Администратор'; ka = 'Администратор'; zup = 'Савинская З.Ю. (Системный программист)' }
$c = New-Object -ComObject 'V85.COMConnector'
function Open-Base($b) { $c.Connect('File="' + (Join-Path $Dir $b) + '";Usr="' + $Users[$b] + '";') }
function Get-Org($d, $name) {
  $r = M (P (P $d 'Справочники') 'Организации') 'НайтиПоНаименованию' @($name, $true)
  if (M $r 'Пустая') { throw "нет организации «$name»" }
  ,(M $r 'ПолучитьОбъект')
}

foreach ($b in 'ut', 'ka') {
  $d = Open-Base $b
  $o = Get-Org $d 'Филиал "Торговый дом" (Тамбов)'
  if ((P $o 'КПП') -ne '682901001') { S $o 'КПП' '682901001'; Save $o; "${b}: Филиал (Тамбов) - КПП 682901001" } else { "${b}: Филиал (Тамбов) - КПП уже 682901001" }
  $o = $null; $d = $null; [GC]::Collect(); [GC]::WaitForPendingFinalizers()
}

$d = Open-Base 'zup'
$o = Get-Org $d 'Крон-Ц'
if ((P $o 'ИНН') -ne '9999115007') { S $o 'ИНН' '9999115007'; Save $o; 'zup: Крон-Ц - ИНН 9999115007' } else { 'zup: Крон-Ц - ИНН уже 9999115007' }
$reg = P $o 'РегистрацияВНалоговомОргане'
if (M $reg 'Пустая') { throw 'zup: у Крон-Ц нет регистрации в налоговом органе' }
$r = M $reg 'ПолучитьОбъект'
if ((P $r 'КПП') -ne '774501001') { S $r 'КПП' '774501001'; Save $r; 'zup: регистрация Крон-Ц - КПП 774501001' } else { 'zup: регистрация Крон-Ц - КПП уже 774501001' }
$r = $null; $reg = $null; $o = $null; $d = $null; [GC]::Collect()
