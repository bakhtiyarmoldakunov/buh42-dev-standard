param(
  [Parameter(Mandatory = $true)][ValidatePattern('^\d+\.\d+\.\d+\.\d+$')][string]$Version,   # например 1.0.0.89
  [string]$Root = 'C:\Бух42\mcp-local',           # папка с базами <Root>\<база>\1Cv8.1CD: общий стенд, _etalon или s<N>
  [string[]]$Bases = @('bp', 'ut', 'unf', 'zup', 'ka'),   # базы, которых в Root нет, пропускаются
  [string]$Cfe = '',                              # пусто - C:\Бух42\mcp-local\releases\Clouds42StandardConfigsMCP_<Version>.cfe
  [string]$Sha256 = '',                           # SHA256 .cfe со страницы релизов; не совпал - ничего не загружается
  [string]$BackupDir = '',                        # пусто - рядом с базами в Root
  [string]$Exe = 'C:\Program Files (x86)\1cv8\8.5.4.1306\bin\1cv8.exe'
)
# Обновление расширения Clouds42StandardConfigsMCP в тестовых базах (общий стенд, эталон, стенды задач; не прод).
# Перед загрузкой - копия 1Cv8.1CD: <BackupDir>\<база>-1Cv8.1CD.before-<Version>-<дата>.bak; затем Конфигуратор
# /LoadCfg -Extension и /UpdateDBCfg -Extension. Базы должны быть закрыты (Apache стенда остановлен, 1С закрыта).
# Итог: строка на базу и код выхода 0 - обновлена хоть одна и нет сбоев, 1 - сбой или не обновлено ни одной. Описание - stend/README.md.
$ErrorActionPreference = 'Stop'
$Ext = 'Clouds42StandardConfigsMCP'
$Bases = @($Bases | ForEach-Object { $_ -split ',' } | Where-Object { $_ })   # powershell -File передаёт список одной строкой
$Users = @{ zup = 'Савинская З.Ю. (Системный программист)' }   # остальные базы - Администратор, пароль пустой
if (-not $Cfe) { $Cfe = "C:\Бух42\mcp-local\releases\${Ext}_$Version.cfe" }
if (-not $BackupDir) { $BackupDir = $Root }
if (-not (Test-Path $Cfe)) { throw "нет файла расширения: $Cfe" }
if ((Split-Path $Cfe -Leaf) -ne "${Ext}_$Version.cfe") { throw "файл $Cfe - не ${Ext}_$Version.cfe" }
if (-not (Test-Path $Root)) { throw "нет папки баз: $Root" }
if ($Sha256 -and (Get-FileHash $Cfe -Algorithm SHA256).Hash -ne $Sha256.Trim().ToUpper()) { throw "SHA256 $Cfe не совпадает с $Sha256" }
if (-not (Test-Path $Exe)) { throw "нет Конфигуратора: $Exe" }
New-Item -ItemType Directory -Force $BackupDir | Out-Null
$stamp = Get-Date -Format 'yyyyMMdd'
$failed = 0; $done = 0

function Test-FileFree([string]$f) {
  try { $s = [IO.File]::Open($f, 'Open', 'ReadWrite', 'None'); $s.Close(); $true } catch { $false }
}
function Invoke-Designer([string]$dst, [string]$user, [string[]]$cmd, [string]$log) {
  $conn = @('DESIGNER', '/F', "`"$dst`"", '/N', "`"$user`"", '/P', '""', '/DisableStartupDialogs', '/DisableStartupMessages')
  if (Test-Path $log) { Remove-Item -Force $log }
  $p = Start-Process $Exe -ArgumentList ($conn + $cmd + @('/Out', "`"$log`"")) -PassThru -Wait -WindowStyle Hidden
  [pscustomobject]@{ Code = $p.ExitCode; Text = ((Get-Content $log -Encoding UTF8 -ErrorAction SilentlyContinue) -join ' ') }
}

foreach ($b in $Bases) {
  $dst = Join-Path $Root $b
  if (-not (Test-Path "$dst\1Cv8.1CD")) { "${b}: базы нет, пропуск"; continue }
  if (-not (Test-FileFree "$dst\1Cv8.1CD")) { "${b}: база открыта (Apache стенда или 1С) - не обновлена"; $failed++; continue }
  $bak = Join-Path $BackupDir "$b-1Cv8.1CD.before-$Version-$stamp.bak"
  # Копия снимается один раз в день: при повторе (сбой /UpdateDBCfg, вторая попытка) остаётся копия до первой загрузки.
  if (Test-Path $bak) { "${b}: копия до обновления уже есть - $bak" }
  else {
    Copy-Item "$dst\1Cv8.1CD" "$bak.part"; Move-Item "$bak.part" $bak
    if ((Get-Item $bak).Length -ne (Get-Item "$dst\1Cv8.1CD").Length) { "${b}: копия $bak не совпадает по размеру - не обновлена"; Remove-Item $bak; $failed++; continue }
  }
  $user = if ($Users.ContainsKey($b)) { $Users[$b] } else { 'Администратор' }
  $r = Invoke-Designer $dst $user @('/LoadCfg', "`"$Cfe`"", '-Extension', $Ext) "$dst-load-$Version.log"
  "$b загрузка $Version, код $($r.Code): $($r.Text)"
  if ($r.Code -ne 0) { $failed++; continue }
  $r = Invoke-Designer $dst $user @('/UpdateDBCfg', '-Extension', $Ext) "$dst-upd-$Version.log"
  "$b обновление базы, код $($r.Code): $($r.Text)"
  if ($r.Code -ne 0) { $failed++; continue }
  "${b}: расширение $Version загружено, копия до обновления - $bak"; $done++
}
"обновлено баз: $done, не обновлено: $failed"
'дальше: снять tools/list (tools.ps1) и сверить охрану пути чтения CRM - check-mcp-write-tools.ps1 (расхождение - код 1)'
if ($failed -or -not $done) { exit 1 }
