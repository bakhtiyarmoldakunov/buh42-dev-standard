# Прогон всех тестов proverka/tests в той версии PowerShell, которой запущен (№191). Код 0 - все прошли.
# Запуск: powershell -File proverka/scripts/run-tests.ps1  или  pwsh -File proverka/scripts/run-tests.ps1
$root = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
if ($env:CI -and -not (& git config user.email)) { & git config --global user.email ci@example.invalid; & git config --global user.name ci }
try { [Console]::OutputEncoding = [Text.Encoding]::UTF8 } catch { }
$ps = (Get-Process -Id $PID).Path
Write-Output "PowerShell $($PSVersionTable.PSVersion) ($ps)"
$fail = @()
foreach ($t in @(Get-ChildItem (Join-Path $root 'proverka/tests') -Filter *.ps1 | Sort-Object Name)) {
    Write-Output "== $($t.Name)"
    & $ps -NoProfile -ExecutionPolicy Bypass -File $t.FullName
    if ($LASTEXITCODE -ne 0) { $fail += $t.Name }
}
if ($fail.Count) { Write-Output ("не прошли: " + ($fail -join ', ')); exit 1 }
Write-Output 'все тесты прошли'
