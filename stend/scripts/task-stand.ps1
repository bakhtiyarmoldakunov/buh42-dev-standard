param(
  [ValidateSet('Template', 'Cert', 'New', 'Crm', 'Start', 'Stop', 'Remove', 'List')][string]$Action = 'List',
  [string]$Task = '',                       # имя задачи (подпись стенда), например 00106; для Crm/Stop/Remove - чей стенд
  [int]$Slot = 0,                           # номер стенда 1..MaxSlots; в New 0 - первый свободный
  [string[]]$Bases = @('ut', 'unf', 'zup', 'ka'),
  [switch]$WithBp,                          # БП (настоящие данные клиента): в шаблон и в стенд только по этому ключу
  [switch]$Force,                           # Template: пересобрать шаблон, даже если он уже есть; Cert: новый сертификат
  [switch]$AnyTask,                         # Crm/Start/Stop/Remove без сверки -Task со стендом (когда задача стенда закончилась)
  [switch]$NoStart, [switch]$NoCrm,         # для проверки скрипта без Apache и без COM
  [switch]$Trust,                           # Cert: доверить сертификат (окно Windows - только когда человек у компьютера)
  [int]$MaxSlots = 3,
  [string]$Root = 'C:\buh42-stends',        # только латиница без пробелов: Apache не открывает пути с кириллицей
  [string]$Source = 'C:\Бух42\mcp-local',   # откуда шаблон берёт базы (общий стенд MCP)
  [string]$Apache = 'C:\Tools\apache24-x86\Apache24',
  [string]$V8Web = 'C:\Program Files (x86)\1cv8\8.5.4.1306\bin'   # wsap24.dll и webinst.exe: той же версии, что публиковала базы
)
# Отдельный стенд на задачу (тред): своя копия CRM и демо-баз, публикация MCP своим Apache (32 бита) на своих портах
# 127.0.0.1:85<стенд><номер базы>, HTTPS, по процессу на базу. Без прав администратора: Apache - обычный процесс, при
# удалении стенда он закрывается и файлы баз освобождаются. Описание - stend/stendy-zadach.md.
$ErrorActionPreference = 'Stop'
$AllBases = @('ut', 'unf', 'zup', 'ka', 'bp')   # порядок задаёт номер базы в порту
$Ps32 = "$env:windir\SysWOW64\WindowsPowerShell\v1.0\powershell.exe"
if ($Root -notmatch '^[A-Za-z]:\\[A-Za-z0-9_.\\-]+$') { throw "Root только латиницей без пробелов: $Root" }

function Get-StandPort([int]$s, [string]$b) { 8500 + 10 * $s + ([array]::IndexOf($AllBases, $b) + 1) }
function Get-StandDir([int]$s) { Join-Path $Root "s$s" }
function Get-StandInfo([int]$s) {
  $f = Join-Path (Get-StandDir $s) 'stand.json'
  if (Test-Path $f) { [IO.File]::ReadAllText($f) | ConvertFrom-Json } else { $null }
}
function Get-StandBases() {
  $list = @($Bases | ForEach-Object { $_ -split ',' } | ForEach-Object { $_.Trim().ToLower() } | Where-Object { $_ })
  if ($WithBp -and $list -notcontains 'bp') { $list += 'bp' }
  if (-not $WithBp -and $list -contains 'bp') { throw 'БП (настоящие данные клиента) добавляется только ключом -WithBp' }
  foreach ($b in $list) { if ($AllBases -notcontains $b) { throw "неизвестная база $b (есть: $($AllBases -join ', '))" } }
  if (-not $list.Count) { throw 'пустой список баз' }
  , $list
}
# Стенд для Crm/Stop/Remove/Start: номер в диапазоне и (кроме -AnyTask) задача совпадает с записанной в стенде.
function Assert-Own([int]$s) {
  if ($s -lt 1 -or $s -gt $MaxSlots) { throw "нужен -Slot 1..$MaxSlots" }
  $i = Get-StandInfo $s
  if ($i -and -not $AnyTask -and $i.task -ne $Task) { throw "s$s - стенд задачи «$($i.task)», а не «$Task» (чужой стенд не трогаем; -AnyTask - осознанно)" }
  if (-not $i -and (Test-Path (Get-StandDir $s)) -and -not $AnyTask) { throw "s$s - недоделанный стенд без stand.json (возможно, его сейчас создаёт другая задача): только с -AnyTask" }
  $i
}
# Остатки удалённых стендов (s<N>.del-*), если удаление прервалось (файл держал антивирус и т.п.).
function Remove-Leftovers() {
  foreach ($d in Get-ChildItem $Root -Directory -Filter 's*.del-*' -ErrorAction SilentlyContinue) {
    try { [IO.Directory]::Delete($d.FullName, $true) } catch { "остаток $($d.Name) пока не удалить: $($_.Exception.Message)" }
  }
}
# Нарушение совместного доступа (файл открыт другим процессом) - в отличие от прочих ошибок ввода-вывода (нет места и т.п.).
function Test-SharingViolation($err) {
  $e = $err.Exception; while ($e -and -not ($e -is [IO.IOException])) { $e = $e.InnerException }
  $e -and (($e.HResult -band 0xFFFF) -in 32, 33)
}
# Свободное место там, куда на самом деле ведёт путь (C:\buh42-stends - ссылка-переход на D:).
function Get-FreeBytes([string]$path) {
  if (-not ('Buh42.Disk' -as [type])) {
    Add-Type -Namespace Buh42 -Name Disk -MemberDefinition '[DllImport("kernel32.dll", CharSet = CharSet.Unicode, SetLastError = true)]
public static extern bool GetDiskFreeSpaceEx(string d, out ulong avail, out ulong total, out ulong free);'
  }
  $a = [uint64]0; $t = [uint64]0; $f = [uint64]0
  if (-not [Buh42.Disk]::GetDiskFreeSpaceEx($path, [ref]$a, [ref]$t, [ref]$f)) { throw "не узнать свободное место: $path" }
  [double]$a
}
# Внешняя программа: вывод (и stderr, который при Stop в PowerShell 5.1 стал бы исключением) в журнал, результат - код.
function Invoke-Native([string]$exe, [string[]]$a, [string]$log = $null) {
  $old = $ErrorActionPreference; $ErrorActionPreference = 'Continue'
  try { $out = @(& $exe @a 2>&1 | ForEach-Object { "$_" }) } finally { $ErrorActionPreference = $old }
  if ($log -and $out.Count) { [IO.File]::AppendAllLines($log, [string[]]$out) }
  $LASTEXITCODE
}
function Get-LogTail([string]$log) { if (Test-Path $log) { (Get-Content $log -Tail 5) -join ' | ' } else { '' } }
function Test-FileFree([string]$p) {
  try { $fs = [IO.File]::Open($p, 'Open', 'Read', 'None'); $fs.Close(); $true } catch { $false }
}
# Замок шаблонов: Template - писатель (никто не читает), New - читатель (Template в это время не идёт).
function Open-TemplateLock([bool]$write) {
  $f = Join-Path $Root '_template\.lock'
  New-Item -ItemType Directory -Force (Split-Path $f) | Out-Null
  for ($i = 0; $i -lt 60; $i++) {
    try {
      if ($write) { return [IO.File]::Open($f, 'OpenOrCreate', 'ReadWrite', 'None') }
      return [IO.File]::Open($f, 'OpenOrCreate', 'Read', 'Read')
    } catch [IO.IOException] { Start-Sleep -Seconds 10 }
  }
  throw 'шаблоны заняты больше 10 минут (идёт Template или New)'
}
# Копия файла базы. Источник открыт без права записи для других: пока копируется, базу никто не изменит.
function Copy-Base([string]$from, [string]$to, [string]$share) {
  New-Item -ItemType Directory -Force (Split-Path $to) | Out-Null
  $tmp = "$to.part"
  try {
    $src = [IO.File]::Open($from, 'Open', 'Read', $share)
    try { $dst = [IO.File]::Create($tmp); try { $src.CopyTo($dst, 8MB) } finally { $dst.Close() } } finally { $src.Close() }
    Move-Item -Force $tmp $to
  } finally { if (Test-Path $tmp) { Remove-Item -Force $tmp } }
}
# Процессы Apache стенда (родитель и дочерний) - по своему conf в командной строке, а не по pid-файлу: номер из
# старого pid-файла после перезагрузки может принадлежать чужому процессу.
function Get-StandHttpd([int]$s, [string]$b = '') {
  $mark = (Join-Path (Get-StandDir $s) 'apache\') + $(if ($b) { "httpd-$b.conf" } else { '' })
  Get-CimInstance Win32_Process -Filter "Name='httpd.exe'" | Where-Object { $_.CommandLine -and $_.CommandLine.IndexOf($mark, [StringComparison]::OrdinalIgnoreCase) -ge 0 }
}
function Test-Port([int]$port) {
  $c = New-Object Net.Sockets.TcpClient
  try { $c.ConnectAsync('127.0.0.1', $port).Wait(500) -and $c.Connected } catch { $false } finally { $c.Close() }
}

function New-HttpdConf([int]$s, [string]$b, [string]$dir) {
  $port = Get-StandPort $s $b
  $fw = { param($p) $p -replace '\\', '/' }
  $cert = & $fw (Join-Path $Root '_cert')
@"
# Стенд s$s, база $b. Создано task-stand.ps1, править не нужно: пересоздаётся при New.
Define SRVROOT "$(& $fw $Apache)"
ServerRoot "`${SRVROOT}"
Listen 127.0.0.1:$port
ServerName 127.0.0.1:$port
LoadModule authz_core_module modules/mod_authz_core.so
LoadModule alias_module modules/mod_alias.so
LoadModule dir_module modules/mod_dir.so
LoadModule mime_module modules/mod_mime.so
LoadModule log_config_module modules/mod_log_config.so
LoadModule socache_shmcb_module modules/mod_socache_shmcb.so
LoadModule ssl_module modules/mod_ssl.so
PidFile "$(& $fw "$dir\logs\httpd-$b.pid")"
ErrorLog "$(& $fw "$dir\logs\error-$b.log")"
LogFormat "%h %t \"%r\" %>s %b %D" short
CustomLog "$(& $fw "$dir\logs\access-$b.log")" short
DocumentRoot "$(& $fw "$dir\www\$b")"
<Directory />
    Require all denied
</Directory>
ThreadsPerChild 16
SSLEngine on
SSLCertificateFile "$cert/server.crt"
SSLCertificateKeyFile "$cert/server.key"
SSLProtocol -all +TLSv1.2 +TLSv1.3
SSLSessionCache "shmcb:$(& $fw "$dir\logs\ssl-$b")(512000)"
"@
}

function Publish-Base([int]$s, [string]$b, [string]$dir) {
  $www = Join-Path $dir "www\$b"
  New-Item -ItemType Directory -Force $www, (Join-Path $dir 'logs'), (Join-Path $dir 'apache') | Out-Null
  $conf = Join-Path $dir "apache\httpd-$b.conf"
  [IO.File]::WriteAllText($conf, (New-HttpdConf $s $b $dir), (New-Object Text.UTF8Encoding $false))
  # webinst дописывает в conf LoadModule wsap24 и Alias /<база> с SetHandler 1c-application.
  $log = Join-Path $dir "logs\webinst-$b.log"
  $rc = Invoke-Native "$V8Web\webinst.exe" @('-publish', '-apache24', '-wsdir', $b, '-dir', $www, '-connstr', "File=""$(Join-Path $dir $b)"";", '-confpath', $conf) $log
  if ($rc) { throw "webinst ${b}: код $rc; $(Get-LogTail $log)" }
  $vrd = Join-Path $www 'default.vrd'
  [xml]$x = Get-Content $vrd -Encoding UTF8
  $ns = $x.DocumentElement.NamespaceURI
  $hs = $x.DocumentElement.SelectSingleNode("*[local-name()='httpServices']")
  if (-not $hs) { $hs = $x.CreateElement('httpServices', $ns); [void]$x.DocumentElement.AppendChild($hs) }
  $hs.SetAttribute('publishByDefault', 'true'); $hs.SetAttribute('publishExtensionsByDefault', 'true')
  $x.Save($vrd)
}

function Start-Stand([int]$s) {
  $info = Get-StandInfo $s; if (-not $info) { throw "стенда s$s нет" }
  $dir = Get-StandDir $s
  foreach ($b in @($info.bases)) {
    $port = Get-StandPort $s $b; $log = Join-Path $dir "logs\error-$b.log"
    if (@(Get-StandHttpd $s $b).Count) { "s${s} ${b}: уже запущен"; continue }
    if (Test-Port $port) { throw "s$s ${b}: порт $port занят другим процессом" }
    $conf = Join-Path $dir "apache\httpd-$b.conf"
    if (Invoke-Native "$Apache\bin\httpd.exe" @('-t', '-f', $conf) $log) { throw "s$s ${b}: httpd -t не принял conf; $(Get-LogTail $log)" }
    Start-Process "$Apache\bin\httpd.exe" -ArgumentList '-f', "`"$conf`"" -WindowStyle Hidden | Out-Null
    $up = $false
    for ($i = 0; $i -lt 30 -and -not $up; $i++) { Start-Sleep -Milliseconds 500; $up = Test-Port $port }
    if (-not $up) { throw "s$s ${b}: Apache не открыл порт $port за 15 с; $(Get-LogTail $log)" }
    "s${s} ${b}: https://127.0.0.1:$port/$b/hs/mcp/rpc"
  }
}

function Stop-Stand([int]$s) {
  foreach ($p in Get-StandHttpd $s) { [void](Invoke-Native taskkill.exe @('/PID', "$($p.ProcessId)", '/T', '/F')) }
  for ($i = 0; $i -lt 20 -and @(Get-StandHttpd $s).Count; $i++) { Start-Sleep -Milliseconds 500 }
  if (@(Get-StandHttpd $s).Count) { throw "s${s}: Apache не остановился" }
  Get-ChildItem (Join-Path (Get-StandDir $s) 'logs') -Filter 'httpd-*.pid' -ErrorAction SilentlyContinue | Remove-Item -Force
  "s${s}: Apache остановлен"
}

function Invoke-Crm([int]$s, $info) {
  $map = (@($info.bases) | ForEach-Object { "$_=$(Get-StandPort $s $_)" }) -join ','
  $log = Join-Path (Get-StandDir $s) 'logs\crm.log'
  New-Item -ItemType Directory -Force (Split-Path $log) | Out-Null
  & $Ps32 -NoProfile -ExecutionPolicy Bypass -File (Join-Path $PSScriptRoot 'task-stand-crm.ps1') -Ib $info.crm -Root $Root -Slot $s -Map $map -Log $log
  if ($LASTEXITCODE) { throw "s${s}: CRM не настроена (task-stand-crm.ps1, код $LASTEXITCODE, журнал $log)" }
}

switch ($Action) {
  'List' {
    for ($s = 1; $s -le $MaxSlots; $s++) {
      $i = Get-StandInfo $s
      if (-not $i) { "s${s}: " + $(if (Test-Path (Get-StandDir $s)) { 'папка без stand.json (недоделанный стенд: -Action Remove -AnyTask)' } else { 'свободен' }); continue }
      $up = @(@($i.bases) | Where-Object { @(Get-StandHttpd $s $_).Count })
      "s${s}: задача $($i.task), базы $(@($i.bases) -join ', '), создан $($i.created), Apache запущен: $($up -join ', ')"
    }
    Get-ChildItem $Root -Directory -Filter 's*.del-*' -ErrorAction SilentlyContinue | ForEach-Object { "$($_.Name): остаток удалённого стенда (уберёт следующий New или Remove)" }
  }

  'Template' {
    # Шаблон: копии баз общего стенда MCP (там уже расширение MCP, пользователь mcp_local и изоляция) и CRM с константой
    # учётной записи MCP. Занятую базу (её держит IIS или клиент 1С) пропускаем, не ждём. БП - только с -WithBp.
    $tpl = Join-Path $Root '_template'
    $lock = Open-TemplateLock $true
    try {
      foreach ($b in @('crm') + @($AllBases | Where-Object { $_ -ne 'bp' -or $WithBp })) {
        $from = Join-Path $Source "$b\1Cv8.1CD"; $to = Join-Path $tpl "$b\1Cv8.1CD"
        if (-not (Test-Path $from)) { "${b}: нет в $Source"; continue }
        if ((Test-Path $to) -and -not $Force) { "${b}: шаблон уже есть"; continue }
        try { Copy-Base $from $to 'None'; "${b}: шаблон обновлён" }
        catch { if (Test-SharingViolation $_) { "${b}: занята (IIS или клиент 1С), шаблон не обновлён - повторить позже" } else { throw } }
      }
    } finally { $lock.Close() }
  }

  'Cert' {
    # Самоподписанный сертификат 127.0.0.1 для всех стендов, только для сервера (CA:FALSE: им нельзя подписать другой
    # сертификат, даже если ключ прочитают). Доверие (-Trust) - в хранилище текущего пользователя, без админа, но
    # Windows показывает окно подтверждения: запускать, только когда человек у компьютера, иначе вызов повиснет.
    # Без доверия Apache и MCP работают, но CRM не передаст учётку MCP (проверка сертификата по корневым ОС).
    $cd = Join-Path $Root '_cert'; New-Item -ItemType Directory -Force $cd | Out-Null
    if ($Force -or -not (Test-Path "$cd\server.crt")) {
      $sid = [Security.Principal.WindowsIdentity]::GetCurrent().User.Value
      if (Invoke-Native icacls.exe @($cd, '/inheritance:r', '/grant:r', "*${sid}:(OI)(CI)F")) { throw "icacls ${cd}: права не выставлены" }
      $cnf = Join-Path $cd 'server.cnf'
      [IO.File]::WriteAllText($cnf, @"
[req]
distinguished_name = dn
x509_extensions = ext
prompt = no
[dn]
CN = 127.0.0.1
[ext]
basicConstraints = critical, CA:FALSE
keyUsage = critical, digitalSignature, keyEncipherment
extendedKeyUsage = serverAuth
subjectAltName = IP:127.0.0.1, DNS:localhost
"@, (New-Object Text.UTF8Encoding $false))
      $log = Join-Path $cd 'openssl.log'
      $rc = Invoke-Native "$Apache\bin\openssl.exe" @('req', '-x509', '-newkey', 'rsa:2048', '-nodes', '-days', '1095', '-config', $cnf,
        '-keyout', "$cd\server.key", '-out', "$cd\server.crt") $log
      if ($rc) { throw "openssl: код $rc; $(Get-LogTail $log)" }
      'сертификат создан; работающие стенды: -Action Stop и Start, чтобы Apache взял новый'
    }
    $c = New-Object Security.Cryptography.X509Certificates.X509Certificate2 "$cd\server.crt"
    if (Get-ChildItem Cert:\CurrentUser\Root | Where-Object { $_.Thumbprint -eq $c.Thumbprint }) { "сертификат доверен: $($c.Thumbprint)" }
    elseif ($Trust) { Import-Certificate -FilePath "$cd\server.crt" -CertStoreLocation Cert:\CurrentUser\Root | Out-Null; "сертификат доверен: $($c.Thumbprint)" }
    else { "сертификат ещё НЕ доверен: $($c.Thumbprint). Человек у компьютера запускает -Action Cert -Trust и подтверждает окно Windows" }
  }

  'New' {
    if (-not $Task) { throw 'нужно имя задачи: -Task <номер или название>' }
    $list = Get-StandBases
    foreach ($n in 1..$MaxSlots) { if (($i = Get-StandInfo $n) -and $i.task -eq $Task) { throw "у задачи $Task уже есть стенд s${n}: -Action Crm/Start или Remove" } }
    if ($Slot -and ($Slot -lt 1 -or $Slot -gt $MaxSlots)) { throw "стенд ${Slot}: допустимо 1..$MaxSlots" }
    $tpl = Join-Path $Root '_template'
    foreach ($b in @('crm') + $list) { if (-not (Test-Path "$tpl\$b\1Cv8.1CD")) { throw "нет шаблона ${b}: -Action Template$(if ($b -eq 'bp') { ' -WithBp' })" } }
    if (-not $NoStart) {
      if (-not (Test-Path "$Apache\bin\httpd.exe")) { throw "нет Apache: $Apache" }
      if (-not (Test-Path "$Root\_cert\server.crt")) { throw 'нет сертификата стендов: -Action Cert' }
    }
    $need = (@('crm') + $list | ForEach-Object { (Get-Item "$tpl\$_\1Cv8.1CD").Length } | Measure-Object -Sum).Sum
    New-Item -ItemType Directory -Force $Root | Out-Null
    $free = Get-FreeBytes $Root
    if ($free -lt $need + 5GB) { throw ("мало места: нужно {0:N1} ГБ + 5 ГБ запаса, свободно {1:N1} ГБ" -f ($need / 1GB), ($free / 1GB)) }
    Remove-Leftovers
    # Замок шаблонов берётся до занятия номера: долгое ожидание не держит номер. Номер занимается созданием папки и файла
    # stand.json в режиме CreateNew (создать существующий файл нельзя): два New одновременно не возьмут один стенд.
    $lock = Open-TemplateLock $false
    $cand = if ($Slot) { @($Slot) } else { 1..$MaxSlots }
    $Slot = 0; $claim = $null
    foreach ($n in $cand) {
      $d = Get-StandDir $n
      if (Test-Path $d) { continue }
      try { [void][IO.Directory]::CreateDirectory($d); $claim = [IO.File]::Open((Join-Path $d 'stand.json'), 'CreateNew', 'Write', 'None'); $Slot = $n; break }
      catch { if (-not (Test-SharingViolation $_) -and -not ($_.Exception.InnerException -is [IO.IOException])) { $lock.Close(); throw } }
    }
    if (-not $Slot) {
      $lock.Close()
      if ($cand.Count -eq 1) { throw "стенд s$($cand[0]) занят$(if ($i = Get-StandInfo $cand[0]) { " задачей $($i.task)" } else { ' (папка осталась: -Action Remove -AnyTask)' })" }
      throw "все $MaxSlots стенда заняты: -Action List, лишний удалить -Action Remove"
    }
    $dir = Get-StandDir $Slot
    $info = [ordered]@{ slot = $Slot; task = $Task; bases = $list; created = (Get-Date -Format 'yyyy-MM-dd HH:mm');
      ports = [ordered]@{}; crm = (Join-Path $dir 'crm') }
    foreach ($b in $list) { $info.ports[$b] = Get-StandPort $Slot $b }
    $bytes = (New-Object Text.UTF8Encoding $false).GetBytes(($info | ConvertTo-Json -Depth 4)); $claim.Write($bytes, 0, $bytes.Length); $claim.Close()
    try {
      try { foreach ($b in @('crm') + $list) { Copy-Base "$tpl\$b\1Cv8.1CD" (Join-Path $dir "$b\1Cv8.1CD") 'Read'; "s${Slot} ${b}: база скопирована" } }
      finally { $lock.Close() }
      foreach ($b in $list) { Publish-Base $Slot $b $dir }
      if (-not $NoCrm) { Invoke-Crm $Slot (Get-StandInfo $Slot) }
      if (-not $NoStart) { Start-Stand $Slot }
    } catch {
      throw "s$Slot для задачи $Task создан не до конца: $($_.Exception.Message). После исправления -Action Crm/Start -Slot $Slot -Task $Task или -Action Remove -Slot $Slot -Task $Task"
    }
    "Стенд s$Slot для задачи $Task готов. CRM: $($info.crm) (BUH42_CRM_IB), пользователь claude."
  }

  'Crm' { $i = Assert-Own $Slot; if (-not $i) { throw "стенда s$Slot нет" }; Invoke-Crm $Slot $i }
  'Start' { [void](Assert-Own $Slot); Start-Stand $Slot }
  'Stop' { [void](Assert-Own $Slot); Stop-Stand $Slot }

  'Remove' {
    [void](Assert-Own $Slot)
    Remove-Leftovers
    $dir = Get-StandDir $Slot
    if (-not (Test-Path $dir)) { "s${Slot}: уже удалён"; break }
    Stop-Stand $Slot
    # Сначала переименование: если что-то в стенде открыто, Windows не даст переименовать и стенд останется целым.
    $gone = "$dir.del-$(Get-Date -Format 'yyyyMMddHHmmss')"
    try { Rename-Item $dir (Split-Path $gone -Leaf) }
    catch {
      $busy = @(Get-ChildItem $dir -Recurse -Filter '1Cv8.1CD' | Where-Object { -not (Test-FileFree $_.FullName) } | ForEach-Object { $_.Directory.Name })
      throw "s${Slot}: в стенде открыты файлы$(if ($busy) { ', базы: ' + ($busy -join ', ') }) - закройте 1С и повторите"
    }
    [IO.Directory]::Delete($gone, $true)
    "s${Slot}: стенд удалён"
  }
}
