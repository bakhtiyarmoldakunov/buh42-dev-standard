param([string]$CrmUser = '')
# Только чтение: шаблоны копии CRM, похожие на нужные.
function P($o, $n) { ,[System.__ComObject].InvokeMember($n, [Reflection.BindingFlags]::GetProperty, $null, $o, $null) }
function M($o, $n, $a = @()) { ,[System.__ComObject].InvokeMember($n, [Reflection.BindingFlags]::InvokeMethod, $null, $o, $a) }
function S($o, $n, $v) { [void][System.__ComObject].InvokeMember($n, [Reflection.BindingFlags]::SetProperty, $null, $o, @($v)) }
$c = New-Object -ComObject 'V85.COMConnector'
$t = $c.Connect('File="C:\Бух42\mcp-local\crm";Usr="' + $CrmUser + '";')
$q = $t.NewObject('Query')
S $q 'Текст' 'ВЫБРАТЬ Ш.Код КАК Код, Ш.Наименование КАК Н, ПРЕДСТАВЛЕНИЕ(Ш.ВидОперации) КАК Вид, Ш.ПометкаУдаления КАК П, Ш.Агент.Наименование КАК А ИЗ Справочник.Шаблоны КАК Ш ГДЕ Ш.Наименование ПОДОБНО "%Организац%" ИЛИ Ш.Наименование ПОДОБНО "%Нагрузк%" ИЛИ Ш.ВидОперации = ЗНАЧЕНИЕ(Перечисление.ВидыСервисныхОпераций.ДанныеНалоговойНагрузкиПоДням)'
$s = M (M $q 'Выполнить') 'Выбрать'
while (M $s 'Следующий') { "$(P $s 'Код') | $(P $s 'Н') | вид: $(P $s 'Вид') | пометка: $(P $s 'П') | агент: $(P $s 'А')" }
$q2 = $t.NewObject('Query'); S $q2 'Текст' 'ВЫБРАТЬ КОЛИЧЕСТВО(*) КАК Н ИЗ Справочник.Шаблоны'
$s2 = M (M $q2 'Выполнить') 'Выбрать'; [void](M $s2 'Следующий'); "всего шаблонов: $(P $s2 'Н')"
