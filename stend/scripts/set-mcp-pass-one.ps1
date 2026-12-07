param([string]$Base, [string]$CrmUser = '', [string]$McpLogin = '')
# Пароль служебный пользователь MCP одной базы стенда (или константа копии CRM при Base=crm). Пароль - из переменной окружения процесса
# MCP_STAND_PASS (задает родительский процесс), не выводится и не пишется в файлы. Одна база на процесс: 32-битный COM.
function P($o, $n) { ,[System.__ComObject].InvokeMember($n, [Reflection.BindingFlags]::GetProperty, $null, $o, $null) }
function M($o, $n, $a = @()) { ,[System.__ComObject].InvokeMember($n, [Reflection.BindingFlags]::InvokeMethod, $null, $o, $a) }
function S($o, $n, $v) { [void][System.__ComObject].InvokeMember($n, [Reflection.BindingFlags]::SetProperty, $null, $o, @($v)) }
$pass = $env:MCP_STAND_PASS
if (-not $pass) { "${Base}: нет пароля"; exit 2 }
$users = @{ bp = 'Администратор'; ut = 'Администратор'; unf = 'Администратор'; zup = 'Савинская З.Ю. (Системный программист)'; ka = 'Администратор' }
$c = New-Object -ComObject 'V85.COMConnector'
try {
  if ($Base -eq 'crm') {
    $t = $c.Connect('File="C:\Бух42\mcp-local\crm";Usr="' + $CrmUser + '";')
    $st = $t.NewObject('Structure'); [void](M $st 'Вставить' @('Логин', '' + $McpLogin + '')); [void](M $st 'Вставить' @('Пароль', $pass))
    $vm = M (P (P $t 'Константы') 'bca_MCPУчетныеДанные') 'СоздатьМенеджерЗначения'
    S $vm 'Значение' ($t.NewObject('ValueStorage', $st)); S (P $vm 'ОбменДанными') 'Загрузка' $true; [void](M $vm 'Записать')
    'crm: учетная запись MCP записана'; exit 0
  }
  $d = $c.Connect("File=""C:\Бух42\mcp-local\$Base"";Usr=""$($users[$Base])"";")
  $ib = P $d 'ПользователиИнформационнойБазы'
  $u = M $ib 'НайтиПоИмени' @('' + $McpLogin + ''); $new = $null -eq $u
  if ($new) {
    $u = M $ib 'СоздатьПользователя'; S $u 'Имя' '' + $McpLogin + ''; S $u 'ПолноеИмя' '' + $McpLogin + ''
    S $u 'АутентификацияСтандартная' $true; S $u 'ПоказыватьВСпискеВыбора' $false
    $meta = P (P $d 'Метаданные') 'Роли'; $ur = P $u 'Роли'
    foreach ($r in 'ПолныеПрава', 'mcp_ОсновнаяРоль') { $role = M $meta 'Найти' @($r); if ($null -ne $role) { [void](M $ur 'Добавить' @($role)) } else { "  ${Base}: роль $r не найдена" } }
  }
  S $u 'Пароль' $pass; [void](M $u 'Записать'); "${Base}: $($McpLogin) " + $(if ($new) { 'создан, пароль задан' } else { 'пароль задан' }); exit 0
} catch { "${Base}: ошибка " + (($_.Exception.InnerException, $_.Exception | ? { $_ } | Select -First 1).Message -replace '\s+', ' '); exit 1 }
