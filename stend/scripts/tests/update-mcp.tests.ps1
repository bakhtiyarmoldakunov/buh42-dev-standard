# Проверка update-mcp.ps1 без 1С: подставной Конфигуратор пишет аргументы в calls.txt и выходит с кодом
# FAKE_UPD для /UpdateDBCfg и FAKE_CODE для остального (/LoadCfg).
$ErrorActionPreference = 'Stop'
$t = Join-Path $env:TEMP 'update-mcp-test'
if (Test-Path $t) { [IO.Directory]::Delete($t, $true) }
New-Item -ItemType Directory -Force "$t\root\ut", "$t\root\ka", "$t\root\zup", "$t\empty", "$t\bin", "$t\bak" | Out-Null
$script = Join-Path $PSScriptRoot '..\update-mcp.ps1'
[IO.File]::WriteAllBytes("$t\root\ut\1Cv8.1CD", [byte[]](1..100))
[IO.File]::WriteAllBytes("$t\root\ka\1Cv8.1CD", [byte[]](1..50))
[IO.File]::WriteAllBytes("$t\root\zup\1Cv8.1CD", [byte[]](1..30))
$cfe = "$t\Clouds42StandardConfigsMCP_1.0.0.89.cfe"; [IO.File]::WriteAllBytes($cfe, [byte[]](7, 7, 7))
$sha = (Get-FileHash $cfe -Algorithm SHA256).Hash
Set-Content "$t\bin\1cv8.cmd" @"
@echo off
echo %*>>"$t\calls.txt"
echo %*>"$t\last.txt"
findstr /c:"/UpdateDBCfg" "$t\last.txt" >nul && exit /b %FAKE_UPD%
exit /b %FAKE_CODE%
"@ -Encoding Ascii
$exe = "$t\bin\1cv8.cmd"
function Run([string[]]$Bases, [string]$Sha = $sha, [string]$Root = "$t\root", [string]$Version = '1.0.0.89') {
  $ErrorActionPreference = 'Continue'   # throw скрипта приходит в stderr: это ожидаемый исход, а не падение теста
  if (Test-Path "$t\calls.txt") { Remove-Item "$t\calls.txt" }
  $out = & powershell -NoProfile -ExecutionPolicy Bypass -File $script -Version $Version -Root $Root -Bases ($Bases -join ',') -Cfe $cfe -Sha256 $Sha -BackupDir "$t\bak" -Exe $exe 2>&1
  [pscustomobject]@{ Code = $LASTEXITCODE; Out = ($out -join "`n"); Calls = @(if (Test-Path "$t\calls.txt") { [IO.File]::ReadAllLines("$t\calls.txt", [Text.Encoding]::GetEncoding([Globalization.CultureInfo]::CurrentCulture.TextInfo.OEMCodePage)) }) }   # cmd пишет в кодировке OEM
}
$ok = $true
function Check([string]$name, [bool]$cond) { "$(if ($cond) { 'ok  ' } else { 'FAIL' }) $name"; if (-not $cond) { $script:ok = $false } }
function Bak([string]$b) { Get-ChildItem "$t\bak" -Filter "$b-1Cv8.1CD.before-1.0.0.89-*.bak" }

# 1. Успех: копия до обновления, загрузка и обновление базы с нужными ключами и пользователем, база без папки пропущена.
$env:FAKE_CODE = '0'; $env:FAKE_UPD = '0'
$r = Run @('ut', 'unf')
Check 'успех: код 0' ($r.Code -eq 0)
Check 'успех: копия базы ut того же размера' ((Bak 'ut') -and (Bak 'ut').Length -eq 100)
Check 'успех: два вызова Конфигуратора' ($r.Calls.Count -eq 2)
Check 'успех: /LoadCfg с файлом версии и -Extension' ($r.Calls[0] -match '/LoadCfg ".*_1\.0\.0\.89\.cfe" -Extension Clouds42StandardConfigsMCP')
Check 'успех: /UpdateDBCfg -Extension' ($r.Calls[1] -match '/UpdateDBCfg -Extension Clouds42StandardConfigsMCP')
Check 'успех: пользователь Администратор' ($r.Calls[0] -match '/N "Администратор"')
Check 'успех: unf без базы пропущена' ($r.Out -match 'unf: базы нет, пропуск')
Check 'успех: итог обновлено 1' ($r.Out -match 'обновлено баз: 1, не обновлено: 0')

# 2. ЗУП - под своим пользователем.
$r = Run @('zup')
Check 'zup: пользователь Савинская' ($r.Code -eq 0 -and $r.Calls[0] -match '/N "Савинская З\.Ю\. \(Системный программист\)"')

# 3. Сбой /UpdateDBCfg после удачной загрузки: код 1.
$env:FAKE_UPD = '1'
$r = Run @('ka')
Check 'сбой обновления базы: код 1' ($r.Code -eq 1)
Check 'сбой обновления базы: оба вызова были' ($r.Calls.Count -eq 2)
$bakKa = (Bak 'ka').LastWriteTime

# 4. Повтор в тот же день после сбоя, база успела измениться: копия не перезаписывается, обновление идёт.
$env:FAKE_UPD = '0'
[IO.File]::WriteAllBytes("$t\root\ka\1Cv8.1CD", [byte[]](1..60))
$r = Run @('ka')
Check 'повтор: код 0' ($r.Code -eq 0)
Check 'повтор: копия прежняя (50 байт)' ((Bak 'ka').Length -eq 50 -and (Bak 'ka').LastWriteTime -eq $bakKa)

# 5. Ошибка загрузки: /UpdateDBCfg не вызывается, код 1.
$env:FAKE_CODE = '1'
$r = Run @('ka')
Check 'сбой загрузки: код 1' ($r.Code -eq 1)
Check 'сбой загрузки: только /LoadCfg' ($r.Calls.Count -eq 1 -and $r.Calls[0] -match '/LoadCfg')
$env:FAKE_CODE = '0'

# 6. Открытая база: Конфигуратор не вызывается, код 1.
$h = [IO.File]::Open("$t\root\ka\1Cv8.1CD", 'Open', 'Read', 'Read')
try { $r = Run @('ka') } finally { $h.Close() }
Check 'открытая база: код 1' ($r.Code -eq 1)
Check 'открытая база: Конфигуратор не вызван' ($r.Calls.Count -eq 0)

# 7. Чужая контрольная сумма: ничего не загружается.
$r = Run @('ut') ('0' * 64)
Check 'чужая SHA256: код не 0, Конфигуратор не вызван' ($r.Code -ne 0 -and $r.Calls.Count -eq 0)

# 8. Ни одной базы (пустая папка) и несуществующая папка: код не 0.
$r = Run @('ut') $sha "$t\empty"
Check 'ни одной базы: код 1' ($r.Code -eq 1 -and $r.Out -match 'обновлено баз: 0')
$r = Run @('ut') $sha "$t\nope"
Check 'нет папки баз: код не 0' ($r.Code -ne 0 -and $r.Out -match 'нет папки баз')

# 9. Версия не совпадает с именем файла: отказ.
$r = Run @('ut') '' "$t\root" '1.0.0.8'
Check 'версия 1.0.0.8 к файлу 1.0.0.89: отказ' ($r.Code -ne 0 -and $r.Calls.Count -eq 0)

[IO.Directory]::Delete($t, $true)
if ($ok) { 'ВСЕ ПРОВЕРКИ ПРОШЛИ' } else { 'ЕСТЬ ПАДЕНИЯ'; exit 1 }
