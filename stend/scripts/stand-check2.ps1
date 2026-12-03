param([string]$CrmUser = '')
# Копия CRM стенда, пакетно по COM: 00071 для регистра (bp/ut/unf), налоговая нагрузка по дням (bp), отказы налоговой нагрузки (ut/unf).
function P($o, $n) { ,[System.__ComObject].InvokeMember($n, [Reflection.BindingFlags]::GetProperty, $null, $o, $null) }
function M($o, $n, $a = @()) { ,[System.__ComObject].InvokeMember($n, [Reflection.BindingFlags]::InvokeMethod, $null, $o, $a) }
function S($o, $n, $v) { [void][System.__ComObject].InvokeMember($n, [Reflection.BindingFlags]::SetProperty, $null, $o, @($v)) }
function Err($e) { (($e.Exception.InnerException, $e.Exception | Where-Object { $_ } | Select-Object -First 1).Message -replace '\s+', ' ') }
$c = New-Object -ComObject 'V85.COMConnector'
$t = $c.Connect('File="C:\Бух42\mcp-local\crm";Usr="' + $CrmUser + '";')
$cat = P $t 'Справочники'
function StandBase($code) { M (P $cat 'Базы') 'НайтиПоНаименованию' @("Локальный стенд MCP $code", $true) }
function Q($text, $params = @{}) {
  $q = $t.NewObject('Query'); S $q 'Текст' $text
  foreach ($k in $params.Keys) { [void](M $q 'УстановитьПараметр' @($k, $params[$k])) }
  ,(M (M $q 'Выполнить') 'Выбрать')
}
$users = @{ bp = 'Администратор'; ut = 'Администратор'; unf = 'Администратор' }

# --- 1. 00071 ПолучитьОрганизацииБазДляРегистра
'=== 00071 ПолучитьОрганизацииБазДляРегистра'
$arr = $t.NewObject('Array')
foreach ($code in 'bp', 'ut', 'unf') {
  $b = StandBase $code; $s = $t.NewObject('Structure')
  [void](M $s 'Вставить' @('Наименование', (P $b 'Наименование'))); [void](M $s 'Вставить' @('ИмяБазы', (P $b 'ИмяБазы'))); [void](M $s 'Вставить' @('ОбластьДанных', (P $b 'ОбластьДанных')))
  [void](M $arr 'Добавить' @($s))
}
try { [void](M (P (P $t 'РегистрыСведений') 'БазыИОрганизации') 'ПолучениеОрганизацийИзБаз' @($arr)) } catch { 'исключение: ' + (Err $_) }
foreach ($code in 'bp', 'ut', 'unf') {
  $b = StandBase $code
  $sel = Q 'ВЫБРАТЬ Р.ИНН КАК ИНН, Р.КПП КАК КПП, Р.СистемаНалогообложения КАК СНО ИЗ РегистрСведений.БазыИОрганизации КАК Р ГДЕ Р.ИмяБазы = &И' @{ И = (P $b 'ИмяБазы') }
  $crm = @(); while (M $sel 'Следующий') { $crm += "$(P $sel 'ИНН')/$(P $sel 'КПП')" }
  $d = $c.Connect("File=""C:\Бух42\mcp-local\$code"";Usr=""$($users[$code])"";")
  $dq = $d.NewObject('Query'); $kpp = if ($code -eq 'ut') { '""""' } else { 'О.КПП' }
  S $dq 'Текст' "ВЫБРАТЬ О.ИНН КАК ИНН, $kpp КАК КПП ИЗ Справочник.Организации КАК О ГДЕ НЕ О.ПометкаУдаления И О.ИНН <> """""
  $ds = M (M $dq 'Выполнить') 'Выбрать'; $src = @(); while (M $ds 'Следующий') { $src += "$(P $ds 'ИНН')/$(P $ds 'КПП')" }
  $innCrm = $crm | ForEach-Object { ($_ -split '/')[0] } | Sort-Object -Unique; $innSrc = $src | ForEach-Object { ($_ -split '/')[0] } | Sort-Object -Unique
  $diff = Compare-Object @($innCrm) @($innSrc)
  "${code}: в регистре БазыИОрганизации $($crm.Count) записей, ИНН $(@($innCrm).Count); в базе организаций с ИНН $($src.Count), ИНН $(@($innSrc).Count) -> " + $(if (-not $diff) { 'ИНН совпадают' } else { 'РАСХОЖДЕНИЕ: ' + ($diff | ForEach-Object { "$($_.SideIndicator)$($_.InputObject)" }) -join ', ' })
  $d = $null; [GC]::Collect()
}

# --- общие таблицы
function BasesTable($rows) {
  $tz = $t.NewObject('ValueTable'); $cols = P $tz 'Колонки'
  foreach ($n in 'База', 'ИмяБазы', 'ОбластьДанных', 'Организация', 'ЭтоВнешняяБаза', 'НачалоПериода', 'КонецПериода') { [void](M $cols 'Добавить' @($n)) }
  foreach ($r in $rows) {
    $row = M $tz 'Добавить'; $b = StandBase $r.Code
    S $row 'База' $b; S $row 'ИмяБазы' $r.Code; S $row 'ОбластьДанных' '1'; S $row 'ЭтоВнешняяБаза' $false
    S $row 'Организация' $r.Org; S $row 'НачалоПериода' $r.From; S $row 'КонецПериода' $r.To
  }
  ,$tz
}
function RunOp($opName, $tz, $orgs) {
  $op = M (P $cat 'Шаблоны') 'НайтиПоНаименованию' @($opName, $true)
  $dp = $t.NewObject('Structure'); [void](M $dp 'Вставить' @('ВыполнятьВФоновом', $false)); [void](M $dp 'Вставить' @('ФормироватьУведомления', $false))
  $send = $t.NewObject('Array'); $decl = $t.NewObject('ValueTable'); $dc = P $decl 'Колонки'
  foreach ($n in 'Организация', 'ДекларацияНДС', 'ДекларацияПрибыль', 'ДекларацияУСН') { [void](M $dc 'Добавить' @($n)) }
  foreach ($o in $orgs) { [void](M $send 'Добавить' @($o)); $dr = M $decl 'Добавить'; S $dr 'Организация' $o; S $dr 'ДекларацияНДС' $true; S $dr 'ДекларацияПрибыль' $true; S $dr 'ДекларацияУСН' $true }
  [void](M $dp 'Вставить' @('ОрганизацииОтправка', $send)); [void](M $dp 'Вставить' @('ОрганизацииДекларации', $decl))
  [void](M (P $t 'ВыполнениеРегламентныхЗаданий') 'ВыполнитьОперацииВБазах' @($op, $tz, $dp))
}
$from = Get-Date -Year 2025 -Month 7 -Day 1 -Hour 0 -Minute 0 -Second 0; $to = $from.AddMonths(3).AddSeconds(-1)
function StandOrg($code) {
  $sel = Q 'ВЫБРАТЬ ПЕРВЫЕ 1 О.Ссылка КАК С ИЗ Справочник.ОрганизацииБаз КАК О ГДЕ О.База.Наименование = &Н И НЕ О.ПометкаУдаления И О.СистемаНалогообложения <> ЗНАЧЕНИЕ(Перечисление.СистемаНалогообложения.ПустаяСсылка) УПОРЯДОЧИТЬ ПО О.Наименование' @{ Н = "Локальный стенд MCP $code" }
  if (M $sel 'Следующий') { P $sel 'С' }
}

# --- 2. По дням, БП
'=== ДанныеНалоговойНагрузкиПоДням bp'
$selB = Q 'ВЫБРАТЬ РАЗЛИЧНЫЕ Р.Организация КАК О ИЗ РегистрСведений.СведенияОНалоговойНагрузке КАК Р ГДЕ Р.Организация.База.Наименование = "Локальный стенд MCP bp"'
[void](M $selB 'Следующий'); $bpOrg = P $selB 'О'
try { RunOp 'ДанныеНалоговойНагрузкиПоДням' (BasesTable @(@{ Code = 'bp'; Org = $bpOrg; From = $from; To = $to })) @($bpOrg); 'выполнено' } catch { 'исключение: ' + (Err $_) }
$fields = 'Выручка,НДС,Прибыль,ПрибыльНарастающийИтог,Имущество,УСН,НДФЛ,РСВ,ФСС,НалоговаяНагрузка'
$txt = "ВЫБРАТЬ Д.ПериодКвартал КАК К, Д.ПериодМесяц КАК М, Д.ОписаниеОшибки КАК Ош, $((($fields -split ',') | ForEach-Object { "Д.$_ КАК Д_$_, ЕСТЬNULL(Р.$_, -1) КАК Р_$_" }) -join ', ') " +
  'ИЗ РегистрСведений.СведенияОНалоговойНагрузкеПоДням КАК Д ЛЕВОЕ СОЕДИНЕНИЕ РегистрСведений.СведенияОНалоговойНагрузке КАК Р ПО Р.Организация = Д.Организация И Р.ПериодКвартал = Д.ПериодКвартал И Р.ПериодМесяц = Д.ПериодМесяц ' +
  'ГДЕ Д.Организация = &О И Д.Период = &П УПОРЯДОЧИТЬ ПО К, М'
$sel = Q $txt @{ О = $bpOrg; П = (Get-Date).Date }
$n = 0
while (M $sel 'Следующий') {
  $n++; $k = P $sel 'К'; $mo = P $sel 'М'
  $per = $(if ($mo -is [datetime] -and $mo.Year -gt 1900) { 'мес ' + $mo.ToString('MM.yy') } else { 'кв ' + $k.ToString('MM.yy') })
  $diffs = @(); $missing = $false
  foreach ($f in $fields -split ',') { $dv = [decimal](P $sel "Д_$f"); $rv = [decimal](P $sel "Р_$f"); if ($rv -eq -1) { $missing = $true } elseif ($dv -ne $rv) { $diffs += "$f $dv<>$rv" } }
  "  $per выручка $(P $sel 'Д_Выручка') -> " + $(if ($missing) { 'нет строки в квартальном регистре для сравнения' } elseif ($diffs) { 'РАСХОЖДЕНИЕ: ' + ($diffs -join '; ') } else { 'все 10 показателей совпадают с регистром СведенияОНалоговойНагрузке' }) + $(if (P $sel 'Ош') { ' | ОШИБКА: ' + (P $sel 'Ош') } else { '' })
}
"записей по дням за сегодня: $n"

# --- 3. Отказы ut/unf
'=== отказы налоговой нагрузки ut/unf'
foreach ($code in 'ut', 'unf') {
  $o = StandOrg $code
  foreach ($op in 'ДанныеНалоговойНагрузки', 'ДанныеНалоговойНагрузкиПоДням') {
    try { RunOp $op (BasesTable @(@{ Code = $code; Org = $o; From = $from; To = $to })) @($o); "${code} ${op}: вызов завершен без исключения" } catch { "${code} ${op}: исключение: " + (Err $_) }
  }
}
