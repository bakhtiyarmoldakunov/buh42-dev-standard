param([string]$Step = 'orgs', [string]$CrmUser = '')
# Штатная проверка через ЛОКАЛЬНУЮ CRM: ВыполнитьОперацииВБазах -> ВыполнитьОперацию<Имя> -> перехват расширения ->
# фабрика -> рабочий транспорт bca_MCPТранспорт (HTTPS 127.0.0.1:443). Прод не затрагивается. Учетные данные не выводятся.
function P($o, $n) { ,[System.__ComObject].InvokeMember($n, [Reflection.BindingFlags]::GetProperty, $null, $o, $null) }
function M($o, $n, $a = @()) { ,[System.__ComObject].InvokeMember($n, [Reflection.BindingFlags]::InvokeMethod, $null, $o, $a) }
function S($o, $n, $v) { [void][System.__ComObject].InvokeMember($n, [Reflection.BindingFlags]::SetProperty, $null, $o, @($v)) }
function Err($e) { (($e.Exception.InnerException, $e.Exception | Where-Object { $_ } | Select-Object -First 1).Message -replace '\s+', ' ') }
$c = New-Object -ComObject 'V85.COMConnector'
$t = $c.Connect('File="C:\Бух42\mcp-local\crm";Usr="' + $CrmUser + '";')
$cat = P $t 'Справочники'
$start = Get-Date

function StandBase($code) { M (P $cat 'Базы') 'НайтиПоНаименованию' @("Локальный стенд MCP $code", $true) }

function BasesTable($rows) {
  # rows: массив @{ Code=...; Org=<ОрганизацииБаз или $null>; Extra=@{колонка=значение} }
  $tz = $t.NewObject('ValueTable'); $cols = P $tz 'Колонки'
  foreach ($n in 'База', 'ИмяБазы', 'ОбластьДанных', 'Организация', 'ЭтоВнешняяБаза', 'НачалоПериода', 'КонецПериода') { [void](M $cols 'Добавить' @($n)) }
  foreach ($r in $rows) {
    $row = M $tz 'Добавить'; $b = StandBase $r.Code
    S $row 'База' $b; S $row 'ИмяБазы' $r.Code; S $row 'ОбластьДанных' '1'; S $row 'ЭтоВнешняяБаза' $false
    S $row 'Организация' $(if ($r.Org) { $r.Org } else { M (P $cat 'ОрганизацииБаз') 'ПустаяСсылка' })
    if ($r.Extra) { foreach ($k in $r.Extra.Keys) { S $row $k $r.Extra[$k] } }
  }
  return ,$tz
}

function RunOp($opName, $tz, $extra = @{}) {
  $op = M (P $cat 'Шаблоны') 'НайтиПоНаименованию' @($opName, $true)
  $dp = $t.NewObject('Structure'); [void](M $dp 'Вставить' @('ВыполнятьВФоновом', $false)); [void](M $dp 'Вставить' @('ФормироватьУведомления', $false))
  foreach ($k in $extra.Keys) { [void](M $dp 'Вставить' @($k, $extra[$k])) }
  [void](M (P $t 'ВыполнениеРегламентныхЗаданий') 'ВыполнитьОперацииВБазах' @($op, $tz, $dp))
}

function McpLog() {
  $tz = $t.NewObject('ValueTable'); $f = $t.NewObject('Structure')
  [void](M $f 'Вставить' @('ДатаНачала', $start)); [void](M $f 'Вставить' @('Событие', 'Clouds42 MCP.Вызов инструмента'))
  [void](M $t 'ВыгрузитьЖурналРегистрации' @($tz, $f))
  $n = M $tz 'Количество'; "журнал «Clouds42 MCP.Вызов инструмента» за прогон: $n записей"
  for ($i = 0; $i -lt $n; $i++) { $r = M $tz 'Получить' @($i); '  [' + (P $r 'Уровень') + '] ' + (([string](P $r 'Комментарий')) -replace '\s+', ' ' -replace 'область 1', '') }
}

# Статус «Основная» у баз стенда (получение организаций работает только для основных и дополнительных).
foreach ($code in 'bp', 'ut', 'unf', 'zup') {
  # ОбменДанными.Загрузка - без обработчиков записи (они тянут модуль тестового расширения, недоступный во внешнем соединении).
  $o = M (StandBase $code) 'ПолучитьОбъект'; S $o 'Статус' (P (P (P $t 'Перечисления') 'СтатусБазы') 'Основная')
  S (P $o 'ОбменДанными') 'Загрузка' $true; [void](M $o 'Записать')
}

if ($Step -eq 'orgs') {
  try { RunOp 'ПолучитьОрганизацииБаз' (BasesTable @(@{Code='bp'}, @{Code='ut'}, @{Code='unf'}, @{Code='zup'})) } catch { 'ВыполнитьОперацииВБазах исключение: ' + (Err $_) }
  $q = $t.NewObject('Query')
  S $q 'Текст' ('ВЫБРАТЬ О.База.ИмяБазы КАК Код, КОЛИЧЕСТВО(*) КАК Н, СУММА(ВЫБОР КОГДА О.СистемаНалогообложения <> ЗНАЧЕНИЕ(Перечисление.СистемаНалогообложения.ПустаяСсылка) ТОГДА 1 ИНАЧЕ 0 КОНЕЦ) КАК СНО ' +
    'ИЗ Справочник.ОрганизацииБаз КАК О ГДЕ О.База.Наименование ПОДОБНО "Локальный стенд MCP%" И НЕ О.ПометкаУдаления СГРУППИРОВАТЬ ПО О.База.ИмяБазы')
  $sel = M (M $q 'Выполнить') 'Выбрать'
  while (M $sel 'Следующий') { "ОрганизацииБаз в CRM по базе $(P $sel 'Код'): $(P $sel 'Н'), с системой налогообложения $(P $sel 'СНО')" }
  McpLog
}

if ($Step -eq 'rest') {
  $copyUsers = @{ bp = 'Администратор'; ut = 'Администратор'; unf = 'Администратор' }
  $saleDoc = @{ bp = 'РеализацияТоваровУслуг'; ut = 'РеализацияТоваровУслуг'; unf = 'РасходнаяНакладная' }
  $bankCat = @{ bp = 'БанковскиеСчета'; ut = 'БанковскиеСчетаОрганизаций'; unf = 'БанковскиеСчета' }
  $q = $t.NewObject('Query')
  S $q 'Текст' 'ВЫБРАТЬ О.Ссылка КАК Ссылка, О.ИНН КАК ИНН, О.База.ИмяБазы КАК Код ИЗ Справочник.ОрганизацииБаз КАК О ГДЕ О.База.Наименование ПОДОБНО "Локальный стенд MCP%" И НЕ О.ПометкаУдаления'
  $sel = M (M $q 'Выполнить') 'Выбрать'; $orgs = @()
  while (M $sel 'Следующий') { $orgs += @{ Ref = (P $sel 'Ссылка'); Inn = [string](P $sel 'ИНН'); Code = [string](P $sel 'Код') } }
  $costRows = @(); $taxRows = @()
  foreach ($o in $orgs) {
    $d = $c.Connect("File=""C:\Бух42\mcp-local\$($o.Code)"";Usr=""$($copyUsers[$o.Code])"";")
    $dq = $d.NewObject('Query')
    # Расчетный счет организации в копии -> штатная проверка CRM через MCP.
    S $dq 'Текст' "ВЫБРАТЬ ПЕРВЫЕ 1 С.НомерСчета КАК Н ИЗ Справочник.$($bankCat[$o.Code]) КАК С ГДЕ С.Владелец ССЫЛКА Справочник.Организации И С.Владелец.ИНН = &ИНН И НЕ С.ПометкаУдаления И С.НомерСчета <> """""
    [void](M $dq 'УстановитьПараметр' @('ИНН', $o.Inn)); $ds = M (M $dq 'Выполнить') 'Выбрать'
    if (M $ds 'Следующий') {
      try { $r = M (P $t 'ВыполнениеРегламентныхЗаданий') 'ПроверкаНаличияРасчетногоСчетаВБазе' @($o.Ref, [string](P $ds 'Н'))
        "00082 $($o.Code): счет организации найден через штатную проверку = $r" } catch { "00082 $($o.Code) исключение: " + (Err $_) }
      try { $r = M (P $t 'ВыполнениеРегламентныхЗаданий') 'ПроверкаНаличияРасчетногоСчетаВБазе' @($o.Ref, '00000000000000000000')
        "00082 $($o.Code): чужой номер = $r (ожидается False)" } catch { "00082 $($o.Code) исключение: " + (Err $_) }
    } else { "00082 $($o.Code): у организации нет счета в копии" }
    # Квартал последней проведенной реализации организации - период проверки стоимости и налоговой нагрузки.
    S $dq 'Текст' "ВЫБРАТЬ МАКСИМУМ(Д.Дата) КАК Д ИЗ Документ.$($saleDoc[$o.Code]) КАК Д ГДЕ Д.Проведен И Д.Организация.ИНН = &ИНН"
    $ds = M (M $dq 'Выполнить') 'Выбрать'; [void](M $ds 'Следующий'); $last = P $ds 'Д'
    if ($last -is [datetime] -and $last.Year -gt 2000) {
      $qs = Get-Date -Year $last.Year -Month ([math]::Floor(($last.Month - 1) / 3) * 3 + 1) -Day 1 -Hour 0 -Minute 0 -Second 0
      $qe = $qs.AddMonths(3).AddSeconds(-1)
      $costRows += @{ Code = $o.Code; Org = $o.Ref; From = $qs; To = $qe }
      if ($o.Code -eq 'bp') { $taxRows += @{ Code = 'bp'; Org = $o.Ref; Extra = @{ НачалоПериода = $qs; КонецПериода = $qe } } }
    } else { "00060 $($o.Code): у организации нет проведенных реализаций" }
    $d = $null; [GC]::Collect()
  }
  # 00060 - по одной организации на вызов (период - стандартный период дополнительных параметров, как из отчета).
  foreach ($cr in $costRows) {
    try {
      $per = $t.NewObject('StandardPeriod', $cr.From, $cr.To)
      RunOp 'ПроверкаСтоимостиОбслуживания' (BasesTable @(@{ Code = $cr.Code; Org = $cr.Org })) @{ Период = $per; ЭтоВызовИзОтчета = $true }
      "00060 $($cr.Code): выполнено за $($cr.From.ToString('dd.MM.yyyy'))-$($cr.To.ToString('dd.MM.yyyy'))"
    } catch { "00060 $($cr.Code) исключение: " + (Err $_) }
  }
  # 00031 - налоговая нагрузка БП.
  if ($taxRows.Count) {
    try { RunOp 'ДанныеНалоговойНагрузки' (BasesTable $taxRows); "00031 bp: выполнено" } catch { "00031 bp исключение: " + (Err $_) }
    $tq = $t.NewObject('Query')
    S $tq 'Текст' 'ВЫБРАТЬ КОЛИЧЕСТВО(*) КАК Н ИЗ РегистрСведений.СведенияОНалоговойНагрузке КАК Р ГДЕ Р.Организация = &О'
    [void](M $tq 'УстановитьПараметр' @('О', $taxRows[0].Org)); $ts = M (M $tq 'Выполнить') 'Выбрать'; [void](M $ts 'Следующий')
    "00031 bp: записей СведенияОНалоговойНагрузке по организации в CRM: $(P $ts 'Н')"
  }
  McpLog
}
