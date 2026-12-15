# Проверка task-stand.ps1 без Apache и без COM: шаблон, выбор стенда, порты, conf Apache и публикация webinst, отказы,
# чужой стенд, остановка без pid-файла, удаление. Базы подставные (маленькие файлы). Нужен webinst.exe платформы.
$ErrorActionPreference = 'Stop'
$script = Join-Path $PSScriptRoot '..\task-stand.ps1'
$crm = Join-Path $PSScriptRoot '..\task-stand-crm.ps1'
$v8 = 'C:\Program Files (x86)\1cv8\8.5.4.1306\bin'
if (-not (Test-Path "$v8\webinst.exe")) { "ПРОПУСК: нет $v8\webinst.exe - проверки публикации не выполнить"; exit 2 }
$t = Join-Path $env:TEMP 'task-stand-test'
if (Test-Path $t) { [IO.Directory]::Delete($t, $true) }
$src = "$t\src"; $root = "$t\stends"
foreach ($b in 'crm', 'ut', 'unf', 'zup', 'ka', 'bp') { New-Item -ItemType Directory -Force "$src\$b" | Out-Null; [IO.File]::WriteAllText("$src\$b\1Cv8.1CD", "base $b") }
$fail = 0
function Check($name, $ok) { if ($ok) { "ok: $name" } else { "ОШИБКА: $name"; $script:fail++ } }
function Run { & $script -Root $root -Source $src -V8Web $v8 -NoStart -NoCrm @args }
function Fails($name, [scriptblock]$sb, $pattern) { try { & $sb | Out-Null; Check $name $false } catch { Check $name ($_.Exception.Message -match $pattern) } }

# Порты всех баз и стендов - как в таблице stendy-zadach.md.
. ([scriptblock]::Create('$AllBases = @(''ut'', ''unf'', ''zup'', ''ka'', ''bp''); ' + ((Get-Content $script -Raw -Encoding UTF8) -split "`n" | Where-Object { $_ -match '^function Get-StandPort' })))
Check 'порты 85<стенд><база>' ((Get-StandPort 1 'ut') -eq 8511 -and (Get-StandPort 2 'zup') -eq 8523 -and (Get-StandPort 3 'bp') -eq 8535 -and (Get-StandPort 3 'ka') -eq 8534)

Fails 'кириллица в Root отвергнута' { & $script -Root "$t\стенды" -Action List } 'латиницей'

# Шаблон: занятая база пропускается, свободные копируются, БП только с -WithBp, .part не остаётся.
$lock = [IO.File]::Open("$src\ka\1Cv8.1CD", 'Open', 'Read', 'None')
$out = Run -Action Template
$lock.Close()
Check 'занятая ka не скопирована' (($out -match '^ka: занята').Count -eq 1 -and -not (Test-Path "$root\_template\ka\1Cv8.1CD"))
Check 'свободные скопированы' ((Test-Path "$root\_template\ut\1Cv8.1CD") -and (Test-Path "$root\_template\crm\1Cv8.1CD"))
Check 'БП без -WithBp в шаблон не попала' (-not (Test-Path "$root\_template\bp"))
Check '.part не осталось' (-not (Get-ChildItem "$root\_template" -Recurse -Filter *.part))
Run -Action Template -WithBp | Out-Null
[IO.File]::WriteAllText("$src\ut\1Cv8.1CD", 'base ut v2'); Run -Action Template -Force | Out-Null
Check 'Template -Force заменил готовый шаблон' ([IO.File]::ReadAllText("$root\_template\ut\1Cv8.1CD") -eq 'base ut v2')
[IO.File]::WriteAllText("$src\ut\1Cv8.1CD", 'base ut'); Run -Action Template -Force | Out-Null
Check 'повтор докопировал ka, с -WithBp - bp' ((Test-Path "$root\_template\ka\1Cv8.1CD") -and (Test-Path "$root\_template\bp\1Cv8.1CD"))

Fails 'bp без -WithBp в стенд не берётся' { Run -Action New -Task x -Bases ut, bp } 'WithBp'

# Первый свободный стенд, порты и публикация.
Run -Action New -Task 00106 -Bases ut, unf | Out-Null
$i = [IO.File]::ReadAllText("$root\s1\stand.json") | ConvertFrom-Json
Check 'стенд s1 занят задачей 00106' ($i.task -eq '00106' -and ($i.bases -join ',') -eq 'ut,unf')
Check 'порты ut=8511 unf=8512' ($i.ports.ut -eq 8511 -and $i.ports.unf -eq 8512)
Check 'копии баз в стенде' (([IO.File]::ReadAllText("$root\s1\ut\1Cv8.1CD")) -eq 'base ut' -and (Test-Path "$root\s1\crm\1Cv8.1CD"))
$conf = Get-Content "$root\s1\apache\httpd-ut.conf" -Raw
Check 'Apache слушает только 127.0.0.1:8511' ($conf -match 'Listen 127\.0\.0\.1:8511' -and $conf -notmatch '(?m)^Listen \d+\s')
Check 'webinst дописал модуль 1С и публикацию /ut' ($conf -match 'wsap24\.dll' -and $conf -match '(?i)alias\s+"?/ut"?')
Check 'HTTPS с сертификатом стендов' ($conf -match 'SSLEngine on' -and $conf -match [regex]::Escape(("$root\_cert/server.crt" -replace '\\', '/')))
$vrd = Get-Content "$root\s1\www\ut\default.vrd" -Raw
Check 'vrd: HTTP-сервисы расширений включены' ($vrd -match 'publishExtensionsByDefault="true"' -and $vrd -match [regex]::Escape("$root\s1\ut"))

Run -Action New -Task 00097 -WithBp | Out-Null
$i2 = [IO.File]::ReadAllText("$root\s2\stand.json") | ConvertFrom-Json
Check 'второй стенд s2 c БП, порт bp=8525' ($i2.slot -eq 2 -and $i2.ports.bp -eq 8525 -and (@($i2.bases) -contains 'bp'))
Fails 'второй стенд той же задачи отвергнут' { Run -Action New -Task 00106 } 'уже есть стенд s1'
Fails 'занятый s1 отвергнут' { Run -Action New -Task x2 -Slot 1 } 's1 занят задачей 00106'
Fails 'номер вне 1..3 отвергнут' { Run -Action New -Task z -Slot 4 } '1\.\.3'
Run -Action New -Task c -Bases zup | Out-Null
Check 'стенд с одной базой читается' (((Run -Action List) -join "`n") -match 's3: задача c, базы zup,')
Fails 'четвёртый стенд отвергнут' { Run -Action New -Task d -Bases zup } 'заняты'

# Чужой стенд: Stop и Remove без своей задачи отказывают.
Fails 'Remove чужого стенда отвергнут' { Run -Action Remove -Slot 1 -Task 00097 } 'чужой'
Fails 'Stop чужого стенда отвергнут' { Run -Action Stop -Slot 1 -Task 00097 } 'чужой'
Fails 'Start чужого стенда отвергнут' { Run -Action Start -Slot 1 -Task 00097 } 'чужой'
Fails 'Crm чужого стенда отвергнут' { Run -Action Crm -Slot 1 -Task 00097 } 'чужой'
Fails 'Remove без номера отвергнут' { Run -Action Remove -Task 00106 } '-Slot'
Check 'стенд s1 цел после отказов' (Test-Path "$root\s1\stand.json")

# Остановка не трогает процесс из старого pid-файла (номер мог достаться чужому процессу).
$victim = Start-Process powershell -ArgumentList '-NoProfile', '-Command', 'Start-Sleep 120' -WindowStyle Hidden -PassThru
[IO.File]::WriteAllText("$root\s1\logs\httpd-ut.pid", "$($victim.Id)")
Run -Action Stop -Slot 1 -Task 00106 | Out-Null
Check 'чужой процесс из pid-файла жив' (-not $victim.HasExited)
Stop-Process -Id $victim.Id -Force

# Удаление: открытая база не даёт удалить, стенд остаётся целым; закрытая - стенд удалён, номер снова свободен.
$lock = [IO.File]::Open("$root\s1\unf\1Cv8.1CD", 'Open', 'Read', 'None')
Fails 'открытая база держит стенд' { Run -Action Remove -Slot 1 -Task 00106 } 'unf'
$lock.Close()
Check 'после отказа стенд s1 цел' ((Test-Path "$root\s1\stand.json") -and (Test-Path "$root\s1\unf\1Cv8.1CD"))
Run -Action Remove -Slot 1 -Task 00106 | Out-Null
Check 'стенд s1 удалён, следов нет' (-not (Test-Path "$root\s1") -and -not (Get-ChildItem $root -Filter 's1.del-*'))
$list = (Run -Action List) -join "`n"
Check 'список: s1 свободен, s2 занят' ($list -match 's1: свободен' -and $list -match 's2: задача 00097')
Check 'шаблон не тронут удалением' (Test-Path "$root\_template\unf\1Cv8.1CD")

# Недоделанный стенд (папка без stand.json) не занимается повторно и удаляется только с -AnyTask.
New-Item -ItemType Directory "$root\s1" | Out-Null
Fails 'папка без stand.json не занимается' { Run -Action New -Task e -Slot 1 } 'папка осталась'
Fails 'недоделанный стенд без -AnyTask не удаляется' { Run -Action Remove -Slot 1 -Task e } 'AnyTask'
Run -Action Remove -Slot 1 -AnyTask | Out-Null
Check 'недоделанный стенд удалён с -AnyTask' (-not (Test-Path "$root\s1"))

# CRM-скрипт не работает с базой не из стенда (проверка до COM).
Fails 'task-stand-crm отказывает общей CRM' { & $crm -Ib 'C:\Бух42\mcp-local\crm' -Root $root -Slot 1 -Map 'ut=8511' } 'не CRM стенда'
Fails 'task-stand-crm отказывает CRM чужого стенда' { & $crm -Ib "$root\s2\crm" -Root $root -Slot 1 -Map 'ut=8511' } 'не CRM стенда'

# Скрипты сборки эталона работают только с копиями стенда (проверка до COM).
Fails 'etalon-orgs отказывает общей CRM' { & (Join-Path $PSScriptRoot '..\etalon-orgs.ps1') -Ib 'C:\Бух42\mcp-local\crm' } 'не копия CRM стенда'
Fails 'etalon-demo отказывает общему стенду' { & (Join-Path $PSScriptRoot '..\etalon-demo.ps1') -Dir 'C:\Бух42\mcp-local' } 'не стенд'
Fails 'etalon-orgs отказывает CRM эталона' { & (Join-Path $PSScriptRoot '..\etalon-orgs.ps1') -Ib 'C:\buh42-stends\_etalon\crm' } 'не копия CRM стенда'
Fails 'etalon-demo отказывает шаблонам' { & (Join-Path $PSScriptRoot '..\etalon-demo.ps1') -Dir 'C:\buh42-stends\_template' } 'не стенд'
Fails 'etalon-orgs не берёт БП в -Links' { & (Join-Path $PSScriptRoot '..\etalon-orgs.ps1') -Ib 'C:\buh42-stends\s1\crm' -Links 'bp|1|2' } 'не для БП'

# Остаток прерванного удаления виден в списке и убирается следующим Remove.
New-Item -ItemType Directory "$root\s9.del-1\x" -Force | Out-Null
Check 'остаток удаления виден в списке' (((Run -Action List) -join "
") -match 's9\.del-1')
Run -Action Remove -Slot 2 -Task 00097 | Out-Null
Check 'остаток удаления убран' (-not (Test-Path "$root\s9.del-1"))

# Эталон: из стенда сборки (CRM и его базы) в _etalon с etalon.json; New берёт базы из эталона, -From template - из
# шаблонов; базы, которой нет в эталоне, New не берёт; повторный Etalon заменяет прежний без остатков.
Run -Action New -Task build -Slot 1 -Bases ut, zup | Out-Null
[IO.File]::WriteAllText("$root\s1\ut\1Cv8.1CD", 'etalon ut'); [IO.File]::WriteAllText("$root\s1\crm\1Cv8.1CD", 'etalon crm')
[IO.File]::WriteAllText("$root\s1\etalon-src.json", '{"crm":{"branch":"test","commit":"abc"}}')
$lock = [IO.File]::Open("$root\s1\zup\1Cv8.1CD", 'Open', 'Read', 'None')
Fails 'Etalon при открытой базе отказывает' { Run -Action Etalon -Slot 1 -Task build } 'zup'
$lock.Close()
Check 'после отказа эталона нет' (-not (Test-Path "$root\_etalon"))
Fails 'Etalon чужого стенда отвергнут' { Run -Action Etalon -Slot 1 -Task other } 'чужой'
Run -Action Etalon -Slot 1 -Task build | Out-Null
$m = [IO.File]::ReadAllText("$root\_etalon\etalon.json") | ConvertFrom-Json
Check 'эталон: crm, ut, zup и etalon.json' ((Test-Path "$root\_etalon\crm\1Cv8.1CD") -and (Test-Path "$root\_etalon\zup\1Cv8.1CD") -and -not (Test-Path "$root\_etalon\unf"))
Check 'etalon.json: SHA256 и описание сборки' ($m.bases.ut.sha256 -eq (Get-FileHash "$root\_etalon\ut\1Cv8.1CD" -Algorithm SHA256).Hash -and $m.source.crm.commit -eq 'abc')
Check 'стенд сборки цел' (Test-Path "$root\s1\stand.json")
Check '_etalon.new не осталось' (-not (Test-Path "$root\_etalon.new"))
$out = (Run -Action New -Task fromet -Slot 2 -Bases ut) -join "`n"
Check 'New берёт базы из эталона' ($out -match '_etalon' -and [IO.File]::ReadAllText("$root\s2\ut\1Cv8.1CD") -eq 'etalon ut' -and [IO.File]::ReadAllText("$root\s2\crm\1Cv8.1CD") -eq 'etalon crm')
Run -Action Remove -Slot 2 -Task fromet | Out-Null
Run -Action New -Task fromtpl -Slot 2 -Bases ut -From template | Out-Null
Check 'New -From template берёт шаблон' ([IO.File]::ReadAllText("$root\s2\ut\1Cv8.1CD") -eq 'base ut')
Run -Action Remove -Slot 2 -Task fromtpl | Out-Null
Fails 'базы, которой нет в эталоне, New не берёт' { Run -Action New -Task nounf -Slot 2 -Bases unf } 'эталон собран без неё'
Check 'отказ не занял стенд' (-not (Test-Path "$root\s2"))
[IO.File]::WriteAllText("$root\s1\ut\1Cv8.1CD", 'etalon ut v2')
Run -Action Etalon -Slot 1 -Task build | Out-Null
Check 'повторный Etalon заменил эталон' ([IO.File]::ReadAllText("$root\_etalon\ut\1Cv8.1CD") -eq 'etalon ut v2')
Check 'прежнего эталона не осталось' (-not (Get-ChildItem $root -Directory -Filter '_etalon.old-*'))
# Новый эталон не встал на место (переименование _etalon.new отказало - подмена Rename-Item, видимая скрипту): прежний
# эталон возвращается на место; прерванная замена без эталона - ошибка New, а не тихий переход на шаблоны.
function Rename-Item { param($Path, $NewName) if ($NewName -eq '_etalon' -and "$Path" -like '*_etalon.new') { throw 'отказ переименования' }; Microsoft.PowerShell.Management\Rename-Item $Path $NewName }
[IO.File]::WriteAllText("$root\s1\ut\1Cv8.1CD", 'etalon ut v3')
Fails 'Etalon: новый эталон не встал - ошибка' { Run -Action Etalon -Slot 1 -Task build } 'не встал на место'
Remove-Item Function:\Rename-Item
Check 'прежний эталон цел' ([IO.File]::ReadAllText("$root\_etalon\ut\1Cv8.1CD") -eq 'etalon ut v2' -and (Test-Path "$root\_etalon\etalon.json"))
Remove-Item -Recurse -Force "$root\_etalon.new" -ErrorAction SilentlyContinue
Rename-Item "$root\_etalon" '_etalon.old-1'
Fails 'прерванная замена эталона - ошибка, а не шаблоны' { Run -Action New -Task half -Slot 2 -Bases ut } 'не встал на место'
Rename-Item "$root\_etalon.old-1" '_etalon'
Remove-Item -Recurse -Force "$root\_etalon"
Fails '-From etalon без эталона - ошибка' { Run -Action New -Task noet -Slot 2 -Bases ut -From etalon } 'эталона нет'
Run -Action Remove -Slot 1 -Task build | Out-Null

if ($env:KEEP_TEST) { exit [int][bool]$fail }
[IO.Directory]::Delete($t, $true)
if ($fail) { "упало проверок: $fail"; exit 1 } else { 'все проверки прошли' }
