param([string]$CrmUser = '')
# Только чтение: копия CRM стенда - константа РабочаяБаза и журнал регистрации на внешние адреса.
function P($o, $n) { ,[System.__ComObject].InvokeMember($n, [Reflection.BindingFlags]::GetProperty, $null, $o, $null) }
function M($o, $n, $a = @()) { ,[System.__ComObject].InvokeMember($n, [Reflection.BindingFlags]::InvokeMethod, $null, $o, $a) }
$c = New-Object -ComObject 'V85.COMConnector'
$t = $c.Connect('File="C:\Бух42\mcp-local\crm";Usr="' + $CrmUser + '";')
'РабочаяБаза = ' + (M (P (P $t 'Константы') 'РабочаяБаза') 'Получить')
$tz = $t.NewObject('ValueTable'); $f = $t.NewObject('Structure')
[void](M $f 'Вставить' @('ДатаНачала', ((Get-Date).Date)))
[void](M $f 'Вставить' @('ДатаОкончания', (Get-Date))); try { [void](M $t 'ВыгрузитьЖурналРегистрации' @($tz, $f)) } catch { 'ошибка выгрузки: ' + $_.Exception.InnerException.Message }
$n = M $tz 'Количество'; "записей журнала с 25.11: $n"
$ev = @{}; $apps = @{}; $hits = @()
for ($i = 0; $i -lt $n; $i++) {
  $r = M $tz 'Получить' @($i)
  $e = [string](P $r 'Событие'); $ev[$e]++
  $apps[[string](P $r 'ИмяПриложения')]++
  $txt = ([string](P $r 'Комментарий')) + ' ' + ([string](P $r 'ПредставлениеДанных'))
  $hosts = [regex]::Matches($txt, '(?i)(https?://[^\s/"''<>]+|\b[a-z0-9-]+(\.[a-z0-9-]+)+\.(ru|com|net|org|io|kz|by|рф)\b|\b\d{1,3}(\.\d{1,3}){3}\b)') | ForEach-Object { $_.Value } |
    Where-Object { $_ -notmatch '127\.0\.0\.1|localhost' }
  if ($hosts) { $hits += ((P $r 'Дата').ToString('dd.MM HH:mm') + " [$e] " + (($hosts | Select-Object -Unique) -join ', ')) }
}
'--- приложения:'; $apps.GetEnumerator() | ForEach-Object { "  $($_.Key): $($_.Value)" }
'--- события:'; $ev.GetEnumerator() | Sort-Object Value -Descending | ForEach-Object { "  $($_.Key): $($_.Value)" }
"--- упоминания адресов кроме 127.0.0.1: $($hits.Count)"; $hits | Select-Object -First 40
