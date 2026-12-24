param([Parameter(Mandatory)][string]$Ib, [Parameter(Mandatory)][string]$Root, [Parameter(Mandatory)][int]$Slot, [Parameter(Mandatory)][string]$Map,
  [string]$CrmUser = 'claude', [string]$Log = '', [string]$McpLogin = 'mcp_local')
. (Join-Path $PSScriptRoot 'mcp-path.ps1')   # $McpPath - путь службы MCP в публикации (№137)
# CRM стенда задачи. 1) Изоляция копии (isolate-crm.ps1); строка с ошибкой в её выводе - отказ. 2) Для каждой базы стенда
# своё размещение «Стенд s<N> <база> (127.0.0.1:<порт>)»: внешняя база, веб-сервер 127.0.0.1, порт Apache стенда,
# защищённое соединение (bca_MCPТранспорт шлёт учётку MCP только по TLS), и учётная запись MCP размещения в регистре
# bca_УчетныеЗаписиMCPРазмещений (для внешней базы транспорт берёт её оттуда, а не из константы). Учётка копируется из
# константы bca_MCPУчетныеДанные этой же копии: шаблоны CRM и демо-баз взяты из общего стенда, пароль у них общий;
# значения не выводятся. 3) Базы «Локальный стенд MCP <база>», которых нет в стенде, переводятся на размещение-заглушку
# (порт 1): CRM задачи не ходит в общий стенд и в БП без -WithBp.
# Запускать 32-битным PowerShell (COM V85.COMConnector). Map: ut=8511,unf=8512,...
$ErrorActionPreference = 'Stop'
function P($o, $n) { ,[System.__ComObject].InvokeMember($n, [Reflection.BindingFlags]::GetProperty, $null, $o, $null) }
function M($o, $n, $a = @()) { ,[System.__ComObject].InvokeMember($n, [Reflection.BindingFlags]::InvokeMethod, $null, $o, $a) }
function S($o, $n, $v) { [void][System.__ComObject].InvokeMember($n, [Reflection.BindingFlags]::SetProperty, $null, $o, @($v)) }
function Out-Log([string[]]$lines) { $lines; if ($Log) { [IO.File]::AppendAllLines($Log, $lines) } }
if ($Ib.TrimEnd('\') -ne (Join-Path $Root "s$Slot\crm")) { throw "отказ: $Ib - не CRM стенда s$Slot" }
$AllBases = @('ut', 'unf', 'zup', 'ka', 'bp')

$iso = @(& (Join-Path $PSScriptRoot 'isolate-crm.ps1') -CrmUser $CrmUser -Ib $Ib | ForEach-Object { "$_" })
if ($Log) { [IO.File]::AppendAllLines($Log, [string[]](@('=== isolate-crm') + $iso)) }
# Успешные строки isolate-crm: заголовки «===», «X -> ...», «заполнено N, изменено M», «очищено записей N». Иное - ошибка.
$bad = @($iso | Where-Object { $_ -match '^\s' -and $_ -notmatch ' -> |: заполнено \d+, изменено \d+|: очищено записей \d+' })
if ($bad) { $bad; throw "crm: изоляция с ошибками ($($bad.Count)), стенд не готов" }
Out-Log 'crm: изоляция выполнена'

$c = New-Object -ComObject 'V85.COMConnector'
$t = $c.Connect('File="' + $Ib + '";Usr="' + $CrmUser + '";')
$cat = P $t 'Справочники'
# Защита от опасных действий у пользователя копии и безопасный режим расширений снимаются (решение №27): иначе
# запись расширения спрашивает подтверждение, а транспорт MCP не создаёт HTTPСоединение. Защита читается при входе,
# поэтому после её снятия - новое соединение (старое освобождается сборкой мусора).
$u = M (P $t 'ПользователиИнформационнойБазы') 'НайтиПоИмени' @($CrmUser)
$prot = P $u 'ЗащитаОтОпасныхДействий'
if (P $prot 'ПредупреждатьОбОпасныхДействиях') {
  S $prot 'ПредупреждатьОбОпасныхДействиях' $false; S $u 'ЗащитаОтОпасныхДействий' $prot; [void](M $u 'Записать')
  Out-Log "crm: защита от опасных действий у $CrmUser снята"
  $u = $null; $prot = $null; $cat = $null; $t = $null; [GC]::Collect(); [GC]::WaitForPendingFinalizers(); $t = $c.Connect('File="' + $Ib + '";Usr="' + $CrmUser + '";'); $cat = P $t 'Справочники'
}
$exts = M (P $t 'РасширенияКонфигурации') 'Получить'
for ($i = 0; $i -lt (M $exts 'Количество'); $i++) {
  $e = M $exts 'Получить' @($i)
  if (P $e 'БезопасныйРежим') { S $e 'БезопасныйРежим' $false; [void](M $e 'Записать'); Out-Log "crm: расширение $(P $e 'Имя'): безопасный режим снят" }
}
function Save($o) { S (P $o 'ОбменДанными') 'Загрузка' $true; [void](M $o 'Записать') }
function GetOrNew($mgrName, $name) {
  $mgr = P $cat $mgrName; $ref = M $mgr 'НайтиПоНаименованию' @($name, $true)
  if (M $ref 'Пустая') { $o = M $mgr 'СоздатьЭлемент'; S $o 'Наименование' $name; ,$o } else { ,(M $ref 'ПолучитьОбъект') }
}
function Set-Place($name, $port) {
  $pl = GetOrNew 'РазмещенияБаз' $name
  S $pl 'ВнешняяБаза' $true; S $pl 'VPS' $false; S $pl 'ВебСервер' '127.0.0.1'; S $pl 'Порт' "$port"
  S $pl 'ИспользоватьЗащищенноеСоединение' $true; Save $pl
  ,(P $pl 'Ссылка')
}
function Set-Base($b, $place, $comment) {
  $conf = GetOrNew 'Конфигурации' "Локальный стенд MCP $b"; S $conf 'КодЯдра' $b; Save $conf
  $base = GetOrNew 'Базы' "Локальный стенд MCP $b"
  S $base 'ИмяБазы' $b; S $base 'ОбластьДанных' '1'; S $base 'Конфигурация' (P $conf 'Ссылка'); S $base 'Размещение' $place
  S $base 'Комментарий' $comment; Save $base
}

# Учётка MCP из константы копии -> регистр размещений. И константа, и регистр - в расширении Buh42_CRM_Agent: без него
# размещения и базы стенда настраиваются, учётка - после загрузки ветки (-Action Crm).
$md = P $t 'Метаданные'
$regMeta = M (P $md 'РегистрыСведений') 'Найти' @('bca_УчетныеЗаписиMCPРазмещений')
$constMeta = M (P $md 'Константы') 'Найти' @('bca_MCPУчетныеДанные')
$st = $null
if ($null -eq $regMeta -or $null -eq $constMeta) {
  $regMeta = $null
  Out-Log 'crm: нет константы или регистра учётки MCP (нет расширения Buh42_CRM_Agent) - после загрузки ветки повторить task-stand.ps1 -Action Crm'
} else {
$cred = M (M (P (P $t 'Константы') 'bca_MCPУчетныеДанные') 'Получить') 'Получить'
if ($null -eq $cred -or -not ([string](P $cred 'Пароль'))) { throw 'crm: в шаблоне CRM не задан пароль MCP (константа bca_MCPУчетныеДанные)' }
# Логин в константе общего стенда бывает пустым (set-mcp-pass.ps1 без -McpLogin) - тогда служебный логин демо-баз.
$login = [string](P $cred 'Логин'); if (-not $login) { $login = $McpLogin; Out-Log "crm: логин MCP в шаблоне пуст, взят $McpLogin" }
$st = $t.NewObject('Structure'); [void](M $st 'Вставить' @('Логин', $login)); [void](M $st 'Вставить' @('Пароль', [string](P $cred 'Пароль')))
}

$inStand = @{}
foreach ($pair in $Map -split ',') {
  $b, $port = $pair -split '='
  $inStand[$b] = $true
  $place = Set-Place "Стенд s$Slot $b (127.0.0.1:$port)" $port
  if ($null -ne $regMeta) {
    $rec = M (P (P $t 'РегистрыСведений') 'bca_УчетныеЗаписиMCPРазмещений') 'СоздатьМенеджерЗаписи'
    S $rec 'Размещение' ($t.String((M $place 'УникальныйИдентификатор')))   # Строка() глобального контекста через COM - только String
    S $rec 'УчетныеДанные' ($t.NewObject('ValueStorage', $st)); [void](M $rec 'Записать' @($true))
  }
  Set-Base $b $place "Стенд задачи s${Slot}: https://127.0.0.1:$port/$b/$McpPath/rpc"
  Out-Log "crm: база «Локальный стенд MCP $b» -> https://127.0.0.1:$port/$b"
}
$dead = $null
foreach ($b in $AllBases | Where-Object { -not $inStand[$_] }) {
  $ref = M (P $cat 'Базы') 'НайтиПоНаименованию' @("Локальный стенд MCP $b", $true)
  if (M $ref 'Пустая') { continue }
  if ($null -eq $dead) { $dead = Set-Place "Стенд s${Slot}: базы нет в стенде (127.0.0.1:1)" 1 }
  Set-Base $b $dead "Стенд задачи s${Slot}: базы $b в стенде нет"
  Out-Log "crm: база «Локальный стенд MCP $b» -> заглушка (в стенде её нет)"
}
$cred = $null; $st = $null; $t = $null; [GC]::Collect()
