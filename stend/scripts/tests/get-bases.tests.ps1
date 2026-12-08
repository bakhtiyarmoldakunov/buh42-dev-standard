# Проверка склейки кусков в get-bases.ps1 без сети: подставной glab отдаёт куски локального файла.
$ErrorActionPreference = 'Stop'
$t = Join-Path $env:TEMP 'get-bases-test'
if (Test-Path $t) { [IO.Directory]::Delete($t, $true) }
New-Item -ItemType Directory -Force "$t\repo\stend\scripts", "$t\src", "$t\bin" | Out-Null
$bytes = New-Object byte[] 3000000; (New-Object Random 42).NextBytes($bytes)
[IO.File]::WriteAllBytes("$t\src\whole.bin", $bytes)
[IO.File]::WriteAllBytes("$t\src\x.1CD.001", $bytes[0..1999999])
[IO.File]::WriteAllBytes("$t\src\x.1CD.002", $bytes[2000000..2999999])
$sha = (Get-FileHash "$t\src\whole.bin" -Algorithm SHA256).Hash
# Подставной glab: glab api <путь> -> байты файла с именем последнего сегмента пути
Set-Content "$t\bin\glab.cmd" "@echo off`r`ntype `"$t\src\%~nx2`"" -Encoding Ascii
Copy-Item (Join-Path $PSScriptRoot '..\get-bases.ps1') "$t\repo\stend\scripts\"
$m = @{ schemaVersion = 1; registryProject = 'x/y'; cache = "$t\cache"; bases = @(
    @{ id = 'multi'; package = 'p'; version = '1'; file = 'x.1CD'; parts = @('x.1CD.001', 'x.1CD.002'); sha256 = $sha; target = "$t\out\multi"; platform = '-'; user = '-'; after = '-' },
    @{ id = 'single'; package = 'p'; version = '1'; file = 'whole.bin'; sha256 = $sha; target = "$t\out\single"; platform = '-'; user = '-'; after = '-' },
    @{ id = 'bad'; package = 'p'; version = '1'; file = 'y.1CD'; parts = @('x.1CD.002', 'x.1CD.001'); sha256 = $sha; target = "$t\out\bad"; platform = '-'; user = '-'; after = '-' }) }
[IO.File]::WriteAllText("$t\repo\stend\bases.json", ($m | ConvertTo-Json -Depth 5), (New-Object Text.UTF8Encoding $false))
$env:PATH = "$t\bin;$env:PATH"
& "$t\repo\stend\scripts\get-bases.ps1" -Only multi, single
"multi ok: " + ((Get-FileHash "$t\out\multi\1Cv8.1CD" -Algorithm SHA256).Hash -eq $sha)
"single ok: " + ((Get-FileHash "$t\out\single\1Cv8.1CD" -Algorithm SHA256).Hash -eq $sha)
"кусков в кэше не осталось: " + (-not (Get-ChildItem "$t\cache" -Filter *.piece))
try { & "$t\repo\stend\scripts\get-bases.ps1" -Only bad; 'bad: ОШИБКА - не отвергнут' } catch { "bad отвергнут: $($_.Exception.Message)" }
"bad не развёрнут: " + (-not (Test-Path "$t\out\bad\1Cv8.1CD"))
