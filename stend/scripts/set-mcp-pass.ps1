param([string]$CrmUser = '', [string]$McpLogin = '')
# Новый случайный пароль служебный пользователь MCP: во всех копиях баз стенда (bp, ut, unf, zup, ka; в ka пользователь создается) и в константе
# bca_MCPУчетныеДанные копии CRM. Пароль не сохраняется и не выводится.
function P($o, $n) { ,[System.__ComObject].InvokeMember($n, [Reflection.BindingFlags]::GetProperty, $null, $o, $null) }
function M($o, $n, $a = @()) { ,[System.__ComObject].InvokeMember($n, [Reflection.BindingFlags]::InvokeMethod, $null, $o, $a) }
function S($o, $n, $v) { [void][System.__ComObject].InvokeMember($n, [Reflection.BindingFlags]::SetProperty, $null, $o, @($v)) }
$users = @{ bp = 'Администратор'; ut = 'Администратор'; unf = 'Администратор'; zup = 'Савинская З.Ю. (Системный программист)'; ka = 'Администратор' }
$buf = New-Object byte[] 24; [Security.Cryptography.RandomNumberGenerator]::Create().GetBytes($buf)
$pass = [Convert]::ToBase64String($buf) -replace '[+/=]', 'x'
$c = New-Object -ComObject 'V85.COMConnector'
$ok = 0
$present = @('ka', 'bp', 'ut', 'unf', 'zup' | ? { Test-Path "C:\Бух42\mcp-local\$_\1Cv8.1CD" })   # на рабочем компьютере БП может не быть
foreach ($b in $present) {
  try {
    $d = $c.Connect("File=""C:\Бух42\mcp-local\$b"";Usr=""$($users[$b])"";")
    $ib = P $d 'ПользователиИнформационнойБазы'
    $u = M $ib 'НайтиПоИмени' @('' + $McpLogin + ''); $new = $null -eq $u
    if ($new) {
      $u = M $ib 'СоздатьПользователя'; S $u 'Имя' '' + $McpLogin + ''; S $u 'ПолноеИмя' '' + $McpLogin + ''
      S $u 'АутентификацияСтандартная' $true; S $u 'ПоказыватьВСпискеВыбора' $false
      $meta = P (P $d 'Метаданные') 'Роли'; $ur = P $u 'Роли'
      foreach ($r in 'ПолныеПрава', 'mcp_ОсновнаяРоль') { $role = M $meta 'Найти' @($r); if ($null -ne $role) { [void](M $ur 'Добавить' @($role)) } else { "  ${b}: роль $r не найдена" } }
    }
    S $u 'Пароль' $pass; [void](M $u 'Записать'); $ok++; "${b}: $($McpLogin) " + $(if ($new) { 'создан, пароль задан' } else { 'пароль задан' })
  } catch { "${b}: ошибка " + (($_.Exception.InnerException, $_.Exception | ? { $_ } | Select -First 1).Message -replace '\s+', ' ') }
  $d = $null; [GC]::Collect()
}
if ($ok -eq $present.Count -and $ok -gt 0) {
  $t = $c.Connect('File="C:\Бух42\mcp-local\crm";Usr="' + $CrmUser + '";')
  $st = $t.NewObject('Structure'); [void](M $st 'Вставить' @('Логин', '' + $McpLogin + '')); [void](M $st 'Вставить' @('Пароль', $pass))
  $vm = M (P (P $t 'Константы') 'bca_MCPУчетныеДанные') 'СоздатьМенеджерЗначения'
  S $vm 'Значение' ($t.NewObject('ValueStorage', $st)); S (P $vm 'ОбменДанными') 'Загрузка' $true; [void](M $vm 'Записать')
  'crm: учетная запись MCP записана'
} else { 'crm: НЕ обновлена (не во всех базах задан пароль)' }
$pass = $null; [GC]::Collect()
