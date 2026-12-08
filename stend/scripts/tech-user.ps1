param([string]$CrmUser = '', [string]$McpLogin = '')
# Технический пользователь MCP локального стенда: случайный пароль генерируется в памяти, задается пользователю
# служебный пользователь MCP во всех копиях (C:\Бух42\mcp-local\bp|ut|unf|zup) и в константе bca_MCPУчетныеДанные ЛОКАЛЬНОЙ CRM.
# Пароль не выводится и не пишется в файлы. В копии БП (без пользователей) дополнительно - «Администратор» с пустым
# паролем, как в остальных копиях, для прямого чтения при сверке.
function P($o, $n) { ,[System.__ComObject].InvokeMember($n, [Reflection.BindingFlags]::GetProperty, $null, $o, $null) }
function M($o, $n, $a = @()) { ,[System.__ComObject].InvokeMember($n, [Reflection.BindingFlags]::InvokeMethod, $null, $o, $a) }
function S($o, $n, $v) { [void][System.__ComObject].InvokeMember($n, [Reflection.BindingFlags]::SetProperty, $null, $o, @($v)) }

$chars = 'ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnopqrstuvwxyz23456789'.ToCharArray()
$bytes = New-Object byte[] 24; [Security.Cryptography.RandomNumberGenerator]::Create().GetBytes($bytes)
$pwd = -join ($bytes | ForEach-Object { $chars[$_ % $chars.Length] })
$login = '' + $McpLogin + ''
$users = @{ bp = 'Администратор'; ut = 'Администратор'; unf = 'Администратор'; zup = 'Савинская З.Ю. (Системный программист)' }
$c = New-Object -ComObject 'V85.COMConnector'

function Set-IbUser($db, $name, $password, $roles) {
  $ibUsers = P $db 'ПользователиИнформационнойБазы'
  $u = M $ibUsers 'НайтиПоИмени' @($name)
  $new = $u -eq $null
  if ($new) { $u = M $ibUsers 'СоздатьПользователя' }
  S $u 'Имя' $name; S $u 'ПолноеИмя' $name; S $u 'АутентификацияСтандартная' $true; S $u 'ПоказыватьВСпискеВыбора' $false
  S $u 'Пароль' $password
  $meta = P (P $db 'Метаданные') 'Роли'; $ur = P $u 'Роли'
  foreach ($r in $roles) { $role = M $meta 'Найти' @($r); if ($role -ne $null -and -not (M $ur 'Содержит' @($role))) { [void](M $ur 'Добавить' @($role)) } elseif ($role -eq $null) { "  роль $r не найдена" } }
  M $u 'Записать' | Out-Null
  "  ${name}: " + $(if ($new) { 'создан' } else { 'обновлен' })
}

foreach ($b in 'bp', 'ut', 'unf', 'zup') {
  "== $b"
  $conn = "File=""C:\Бух42\mcp-local\$b"";" + $(if ($users[$b]) { "Usr=""$($users[$b])"";" } else { '' })
  try {
    $db = $c.Connect($conn)
    if ($b -eq 'bp') { Set-IbUser $db 'Администратор' '' @('ПолныеПрава', 'АдминистраторСистемы') }
    Set-IbUser $db $login $pwd @('ПолныеПрава', 'mcp_ОсновнаяРоль')
    $db = $null; [GC]::Collect()
  } catch { "  ошибка: " + ($_.Exception.InnerException, $_.Exception | Where-Object { $_ } | Select-Object -First 1).Message }
}

"== локальная CRM"
try {
  $t = $c.Connect('File="' + $(if ($env:BUH42_CRM_IB) { $env:BUH42_CRM_IB } else { 'C:\Users\user\Documents\tardis' }) + '";Usr="' + $CrmUser + '";')
  $st = $t.NewObject('Structure'); [void](M $st 'Вставить' @('Логин', $login)); [void](M $st 'Вставить' @('Пароль', $pwd))
  '  шаг: структура'
  $store = $t.NewObject('ValueStorage', $st)
  '  шаг: хранилище'
  $const = P (P $t 'Константы') 'bca_MCPУчетныеДанные'
  '  шаг: менеджер константы'
  [void](M $const 'Установить' @($store))
  '  шаг: записано'
  $chk = M (M $const 'Получить') 'Получить'
  "  константа bca_MCPУчетныеДанные: логин задан=$($t.String((P $chk 'Логин')) -eq $login), пароль задан=$([bool]$t.String((P $chk 'Пароль')))"
} catch { "  ошибка: " + ($_.Exception.InnerException, $_.Exception | Where-Object { $_ } | Select-Object -First 1).Message }
$pwd = $null
