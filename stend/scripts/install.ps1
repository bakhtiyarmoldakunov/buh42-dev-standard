param([string]$Cfe)
# Копии демо-баз в C:\Бух42\mcp-local и установка расширения Clouds42StandardConfigsMCP в КОПИИ (оригиналы не трогаются).
$exe = "C:\Program Files (x86)\1cv8\8.5.4.1306\bin\1cv8.exe"
$root = "C:\Бух42\mcp-local"
$bases = @(
  @{ Name = 'ut'; Src = 'DemoTrd'; User = 'Администратор' },
  @{ Name = 'unf'; Src = 'SmallBusinessDemo'; User = 'Администратор' },
  @{ Name = 'zup'; Src = 'DemoHRM'; User = 'Савинская З.Ю. (Системный программист)' }
)
foreach ($b in $bases) {
  $dst = "$root\$($b.Name)"
  New-Item -ItemType Directory -Force $dst | Out-Null
  if (-not (Test-Path "$dst\1Cv8.1CD")) { Copy-Item "C:\Users\user\Documents\1C\$($b.Src)\1Cv8.1CD" "$dst\1Cv8.1CD" }
  $conn = @('DESIGNER', '/F', "`"$dst`"", '/N', "`"$($b.User)`"", '/P', '""', '/DisableStartupDialogs', '/DisableStartupMessages')
  $p = Start-Process $exe -ArgumentList ($conn + @('/LoadCfg', "`"$Cfe`"", '-Extension', 'Clouds42StandardConfigsMCP', '/Out', "`"$dst-load.log`"")) -PassThru -Wait -WindowStyle Hidden
  "$($b.Name) load exit $($p.ExitCode): " + ((Get-Content "$dst-load.log" -Encoding Default -ErrorAction SilentlyContinue) -join ' ')
  $p = Start-Process $exe -ArgumentList ($conn + @('/UpdateDBCfg', '-Extension', 'Clouds42StandardConfigsMCP', '/Out', "`"$dst-upd.log`"")) -PassThru -Wait -WindowStyle Hidden
  "$($b.Name) update exit $($p.ExitCode): " + ((Get-Content "$dst-upd.log" -Encoding Default -ErrorAction SilentlyContinue) -join ' ')
}
