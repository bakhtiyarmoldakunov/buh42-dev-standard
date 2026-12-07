param([string]$Cfe = 'C:\Бух42\mcp-local\releases\Clouds42StandardConfigsMCP_1.0.0.86.cfe', [string]$Only = '')
# Обновление расширения Clouds42StandardConfigsMCP в КОПИЯХ баз C:\Бух42\mcp-local (оригиналы не трогаются).
# Перед загрузкой - копия 1Cv8.1CD рядом: <база>-1Cv8.1CD.before-86-<дата>.bak
$exe = 'C:\Program Files (x86)\1cv8\8.5.4.1306\bin\1cv8.exe'
$root = 'C:\Бух42\mcp-local'; $stamp = Get-Date -Format 'yyyyMMdd'
$bases = @(
  @{ Name = 'bp'; User = 'Администратор' },
  @{ Name = 'ut'; User = 'Администратор' },
  @{ Name = 'unf'; User = 'Администратор' },
  @{ Name = 'zup'; User = 'Савинская З.Ю. (Системный программист)' },
  @{ Name = 'ka'; User = 'Администратор' }
)
foreach ($b in $bases) {
  if ($Only -and $b.Name -ne $Only) { continue }
  $dst = "$root\$($b.Name)"
  if (-not (Test-Path "$dst\1Cv8.1CD")) { "$($b.Name): базы нет, пропуск"; continue }
  $bak = "$root\$($b.Name)-1Cv8.1CD.before-86-$stamp.bak"
  if (-not (Test-Path $bak)) { Copy-Item "$dst\1Cv8.1CD" $bak }
  if ((Get-Item $bak).Length -ne (Get-Item "$dst\1Cv8.1CD").Length) { "$($b.Name): копия не совпадает по размеру, пропуск"; continue }
  $conn = @('DESIGNER', '/F', "`"$dst`"", '/N', "`"$($b.User)`"", '/P', '""', '/DisableStartupDialogs', '/DisableStartupMessages')
  $p = Start-Process $exe -ArgumentList ($conn + @('/LoadCfg', "`"$Cfe`"", '-Extension', 'Clouds42StandardConfigsMCP', '/Out', "`"$dst-load86.log`"")) -PassThru -Wait -WindowStyle Hidden
  "$($b.Name) load exit $($p.ExitCode): " + ((Get-Content "$dst-load86.log" -Encoding UTF8 -ErrorAction SilentlyContinue) -join ' ')
  if ($p.ExitCode -ne 0) { continue }
  $p = Start-Process $exe -ArgumentList ($conn + @('/UpdateDBCfg', '-Extension', 'Clouds42StandardConfigsMCP', '/Out', "`"$dst-upd86.log`"")) -PassThru -Wait -WindowStyle Hidden
  "$($b.Name) update exit $($p.ExitCode): " + ((Get-Content "$dst-upd86.log" -Encoding UTF8 -ErrorAction SilentlyContinue) -join ' ')
}
