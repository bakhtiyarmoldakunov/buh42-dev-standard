param([string]$McpLogin = '')
# Копии баз стенда: новый случайный пароль служебный пользователь MCP (прежний ушел наружу 25.11 - считается раскрытым). Пароль нигде не сохраняется и не выводится.
function P($o, $n) { ,[System.__ComObject].InvokeMember($n, [Reflection.BindingFlags]::GetProperty, $null, $o, $null) }
function M($o, $n, $a = @()) { ,[System.__ComObject].InvokeMember($n, [Reflection.BindingFlags]::InvokeMethod, $null, $o, $a) }
function S($o, $n, $v) { [void][System.__ComObject].InvokeMember($n, [Reflection.BindingFlags]::SetProperty, $null, $o, @($v)) }
$users = @{ bp = 'Администратор'; ut = 'Администратор'; unf = 'Администратор'; zup = 'Савинская З.Ю. (Системный программист)' }
$rng = [Security.Cryptography.RandomNumberGenerator]::Create(); $buf = New-Object byte[] 24; $rng.GetBytes($buf)
$pass = [Convert]::ToBase64String($buf) -replace '[+/=]', 'x'
$c = New-Object -ComObject 'V85.COMConnector'
foreach ($b in 'bp', 'ut', 'unf', 'zup') {
  try {
    $d = $c.Connect("File=""C:\Бух42\mcp-local\$b"";Usr=""$($users[$b])"";")
    $u = M (P $d 'ПользователиИнформационнойБазы') 'НайтиПоИмени' @('' + $McpLogin + '')
    if ($null -eq $u) { "${b}: пользователь $($McpLogin) не найден"; continue }
    S $u 'Пароль' $pass; [void](M $u 'Записать'); "${b}: пароль $($McpLogin) заменен"
  } catch { "${b}: ошибка " + (($_.Exception.InnerException, $_.Exception | Where-Object { $_ } | Select-Object -First 1).Message -replace '\s+', ' ') }
  $d = $null; [GC]::Collect()
}
$pass = $null; [GC]::Collect()
