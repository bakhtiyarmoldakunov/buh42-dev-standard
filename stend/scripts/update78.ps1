param([string]$Cfe)
# Обновление расширения Clouds42StandardConfigsMCP в КОПИЯХ баз C:\Бух42\mcp-local (оригиналы не трогаются).
$exe = "C:\Program Files (x86)\1cv8\8.5.4.1306\bin\1cv8.exe"
$root = "C:\Бух42\mcp-local"
$bases = @(
  @{ Name = 'bp'; User = '' },
  @{ Name = 'ut'; User = 'Администратор' },
  @{ Name = 'unf'; User = 'Администратор' },
  @{ Name = 'zup'; User = 'Савинская З.Ю. (Системный программист)' }
)
foreach ($b in $bases) {
  $dst = "$root\$($b.Name)"
  if (-not (Test-Path "$dst\1Cv8.1CD")) { "$($b.Name): нет копии"; continue }
  $conn = @('DESIGNER', '/F', "`"$dst`"", '/DisableStartupDialogs', '/DisableStartupMessages')
  if ($b.User) { $conn += @('/N', "`"$($b.User)`"", '/P', '""') }
  $p = Start-Process $exe -ArgumentList ($conn + @('/LoadCfg', "`"$Cfe`"", '-Extension', 'Clouds42StandardConfigsMCP', '/Out', "`"$dst-load78.log`"")) -PassThru -Wait -WindowStyle Hidden
  "$($b.Name) load exit $($p.ExitCode): " + ((Get-Content "$dst-load78.log" -Encoding Default -ErrorAction SilentlyContinue) -join ' ')
  $p = Start-Process $exe -ArgumentList ($conn + @('/UpdateDBCfg', '-Extension', 'Clouds42StandardConfigsMCP', '/Out', "`"$dst-upd78.log`"")) -PassThru -Wait -WindowStyle Hidden
  "$($b.Name) update exit $($p.ExitCode): " + ((Get-Content "$dst-upd78.log" -Encoding Default -ErrorAction SilentlyContinue) -join ' ')
}
